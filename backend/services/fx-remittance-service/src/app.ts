import Fastify, { FastifyInstance, FastifyReply, FastifyRequest } from 'fastify';
import { z } from 'zod';
import {
  buildMt103Reference,
  calculateFxConversion,
  isValidBeneficiaryAccount,
  isValidSwiftBic,
  normalizeSwiftBic,
  QUOTE_TTL_SECONDS,
  SUPPORTED_PURPOSES,
  SWIFT_FEE_VND,
} from './domain/swiftValidators';
import {
  AmlScreeningPort,
  PaymentBridgePort,
  RemittanceQueuePort,
  RemittanceRepositoryPort,
} from './ports/remittancePorts';

export interface RemittanceAppDeps {
  repo: RemittanceRepositoryPort;
  paymentBridge: PaymentBridgePort;
  amlScreening: AmlScreeningPort;
  queue: RemittanceQueuePort;
}

const quoteSchema = z.object({
  currency: z.string().trim().min(3).max(3),
  foreignAmount: z.union([z.number().positive(), z.string().trim().min(1)]),
});

const swiftTransferSchema = z.object({
  quoteId: z.string().uuid().optional(),
  currency: z.string().trim().min(3).max(3),
  foreignAmount: z.union([z.number().positive(), z.string().trim().min(1)]),
  beneficiaryName: z.string().trim().min(2).max(140),
  beneficiaryAccount: z.string().trim().min(6).max(34),
  swiftCode: z.string().trim().min(8).max(11),
  bankName: z.string().trim().min(2).max(140),
  countryCode: z.string().trim().min(2).max(32),
  purpose: z.string().trim().min(2).max(64).default('FAMILY_SUPPORT'),
  idempotencyKey: z.string().trim().min(4).max(128).optional(),
});

const adminActionSchema = z.object({
  reason: z.string().trim().max(500).optional(),
});

function headerString(req: FastifyRequest, name: string): string {
  const val = req.headers[name.toLowerCase()];
  if (Array.isArray(val)) return (val[0] ?? '').trim();
  return (val ?? '').trim();
}

function isAdminOrCompliance(req: FastifyRequest): boolean {
  const role = `${headerString(req, 'x-user-role')},${headerString(req, 'x-user-roles')}`.toUpperCase();
  return ['MANAGER', 'ADMIN', 'COMPLIANCE', 'AUDITOR'].some((r) => role.includes(r));
}

function ok<T>(message: string, data: T) {
  return { success: true, message, data, errorCode: null };
}

function fail(reply: FastifyReply, status: number, errorCode: string, message: string) {
  return reply.code(status).send({ success: false, message, data: null, errorCode });
}

export function buildApp(deps: RemittanceAppDeps): FastifyInstance {
  const app = Fastify({ logger: false });

  app.get('/healthz', async () =>
    ok('UP', {
      status: 'UP',
      service: 'fx-remittance-service',
      language: 'typescript',
      database: 'cockroachdb',
    })
  );

  app.get('/api/v1/fx/rates', async () => {
    const rates = await deps.repo.listRates();
    return ok('Lấy bảng tỷ giá ngoại tệ thành công', rates);
  });

  app.post('/api/v1/fx/quotes', async (req, reply) => {
    const userId = headerString(req, 'x-user-id');
    if (!userId) return fail(reply, 401, 'UNAUTHORIZED', 'Thiếu thông tin người dùng X-User-Id');

    const parsed = quoteSchema.safeParse(req.body);
    if (!parsed.success) {
      return fail(reply, 400, 'VALIDATION_ERROR', parsed.error.issues.map((i) => i.message).join('; '));
    }

    const currency = parsed.data.currency.toUpperCase();
    const rate = await deps.repo.findRateByCurrency(currency);
    if (!rate) {
      return fail(reply, 404, 'UNSUPPORTED_CURRENCY', `Chưa hỗ trợ ngoại tệ ${currency}`);
    }

    let calc;
    try {
      calc = calculateFxConversion(parsed.data.foreignAmount, rate.sellRateVnd, SWIFT_FEE_VND);
    } catch (e) {
      return fail(reply, 400, 'INVALID_AMOUNT', (e as Error).message);
    }

    const expiresAt = new Date(Date.now() + QUOTE_TTL_SECONDS * 1000);
    const quote = await deps.repo.createQuote({
      userId,
      currency,
      foreignAmount: calc.foreignAmount,
      appliedRateVnd: calc.appliedRateVnd,
      vndAmount: calc.vndAmount,
      feeVnd: calc.feeVnd,
      totalVnd: calc.totalVnd,
      expiresAt,
    });
    return reply.code(201).send(ok('Khóa báo giá ngoại tệ thành công (hiệu lực 60s)', quote));
  });

  app.post('/api/v1/remittance/swift', async (req, reply) => {
    const userId = headerString(req, 'x-user-id');
    if (!userId) return fail(reply, 401, 'UNAUTHORIZED', 'Thiếu thông tin người dùng X-User-Id');

    const parsed = swiftTransferSchema.safeParse(req.body);
    if (!parsed.success) {
      return fail(reply, 400, 'VALIDATION_ERROR', parsed.error.issues.map((i) => i.message).join('; '));
    }
    const body = parsed.data;
    const swiftCode = normalizeSwiftBic(body.swiftCode);
    if (!isValidSwiftBic(swiftCode)) {
      return fail(reply, 400, 'INVALID_SWIFT_BIC', 'Mã SWIFT/BIC không đúng chuẩn ISO 9362 (8 hoặc 11 ký tự)');
    }
    if (!isValidBeneficiaryAccount(body.beneficiaryAccount, body.countryCode)) {
      return fail(reply, 400, 'INVALID_BENEFICIARY_ACCOUNT', 'Số tài khoản hoặc mã IBAN thụ hưởng không hợp lệ');
    }

    const headerIdem = headerString(req, 'x-idempotency-key');
    const idemKey = headerIdem || body.idempotencyKey || `SWIFT-${userId}-${Date.now()}`;
    const existing = await deps.repo.findTransferByIdempotencyKey(idemKey);
    if (existing) {
      return ok('Giao dịch chuyển tiền quốc tế đã tồn tại (idempotent)', existing);
    }

    const currency = body.currency.toUpperCase();
    const rate = await deps.repo.findRateByCurrency(currency);
    if (!rate) {
      return fail(reply, 404, 'UNSUPPORTED_CURRENCY', `Chưa hỗ trợ ngoại tệ ${currency}`);
    }

    let calc;
    try {
      calc = calculateFxConversion(body.foreignAmount, rate.sellRateVnd, SWIFT_FEE_VND);
    } catch (e) {
      return fail(reply, 400, 'INVALID_AMOUNT', (e as Error).message);
    }

    const purposeUpper = SUPPORTED_PURPOSES.includes(body.purpose.toUpperCase() as (typeof SUPPORTED_PURPOSES)[number])
      ? body.purpose.toUpperCase()
      : body.purpose;
    const mt103Ref = buildMt103Reference();

    const amlResult = await deps.amlScreening.screenSwiftTransfer({
      referenceId: mt103Ref,
      userId,
      beneficiaryName: body.beneficiaryName.toUpperCase(),
      beneficiaryAccount: body.beneficiaryAccount.trim().toUpperCase(),
      swiftCode,
      countryCode: body.countryCode.toUpperCase(),
      amountVnd: calc.totalVnd,
    });

    if (amlResult.decision === 'BLOCK') {
      return fail(
        reply,
        422,
        'AML_SANCTION_BLOCKED',
        amlResult.reason || 'Giao dịch bị từ chối do đối tượng thụ hưởng/SWIFT nằm trong danh sách kiểm soát trừng phạt'
      );
    }

    let debitRes;
    try {
      debitRes = await deps.paymentBridge.debitVnd({
        referenceCode: mt103Ref,
        userId,
        amountVnd: calc.totalVnd,
        feeVnd: calc.feeVnd,
        txType: 'SWIFT_TRANSFER',
        idempotencyKey: `debit:${idemKey}`,
        note: `SWIFT ${calc.foreignAmount} ${currency} toi ${body.beneficiaryName.toUpperCase()} (${swiftCode})`,
      });
    } catch (e) {
      return fail(reply, 400, 'DEBIT_FAILED', (e as Error).message);
    }

    const initialStatus = amlResult.decision === 'REVIEW' ? 'COMPLIANCE_HOLD' : 'DEBITED';
    try {
      const created = await deps.repo.reserveQuoteAndCreateTransfer({
        quoteId: body.quoteId,
        userId,
        currency,
        foreignAmount: calc.foreignAmount,
        appliedRateVnd: calc.appliedRateVnd,
        vndAmount: calc.vndAmount,
        feeVnd: calc.feeVnd,
        totalVnd: calc.totalVnd,
        beneficiaryName: body.beneficiaryName.toUpperCase(),
        beneficiaryAccount: body.beneficiaryAccount.trim().toUpperCase(),
        swiftCode,
        bankName: body.bankName.trim(),
        countryCode: body.countryCode.toUpperCase(),
        purpose: purposeUpper,
        amlScreeningStatus: amlResult.decision,
        initialStatus,
        mt103Ref,
        walletTransactionId: debitRes.transactionId,
        idempotencyKey: idemKey,
        mt103Payload: {
          field20: mt103Ref,
          field32A: `${currency}${calc.foreignAmount}`,
          field50K: userId,
          field57A: swiftCode,
          field59: `${body.beneficiaryAccount.trim().toUpperCase()} / ${body.beneficiaryName.toUpperCase()}`,
          field70: purposeUpper,
          field71A: 'OUR',
        },
      });

      if (initialStatus === 'DEBITED') {
        await deps.queue.enqueueTransmission(created.id).catch(() => undefined);
      }

      return reply.code(201).send(ok('Khởi tạo điện chuyển tiền quốc tế SWIFT thành công', created));
    } catch (e) {
      await deps.paymentBridge
        .refundVnd({
          referenceCode: mt103Ref,
          userId,
          amountVnd: calc.totalVnd,
          txType: 'SWIFT_COMPENSATION_REFUND',
          idempotencyKey: `comp-refund:${idemKey}`,
          note: `Hoàn tiền tự động lệnh SWIFT ${mt103Ref} lỗi lưu CockroachDB`,
        })
        .catch(() => undefined);
      const msg = (e as Error).message;
      const code = msg.startsWith('QUOTE_') ? msg : 'SWIFT_CREATE_FAILED';
      return fail(reply, msg.startsWith('QUOTE_') ? 409 : 500, code, msg);
    }
  });

  app.get('/api/v1/remittance/swift', async (req, reply) => {
    const userId = headerString(req, 'x-user-id');
    if (!userId) return fail(reply, 401, 'UNAUTHORIZED', 'Thiếu thông tin người dùng X-User-Id');
    const query = req.query as { all?: string; status?: string };
    if (query.all === 'true' && isAdminOrCompliance(req)) {
      const items = await deps.repo.listAllTransfers(query.status);
      return ok('Danh sách lệnh chuyển tiền quốc tế toàn hệ thống', items);
    }
    const items = await deps.repo.listTransfersByUser(userId);
    return ok('Danh sách lệnh chuyển tiền quốc tế của bạn', items);
  });

  app.get('/api/v1/remittance/swift/:id', async (req, reply) => {
    const userId = headerString(req, 'x-user-id');
    if (!userId) return fail(reply, 401, 'UNAUTHORIZED', 'Thiếu thông tin người dùng X-User-Id');
    const { id } = req.params as { id: string };
    const transfer = await deps.repo.findTransferById(id);
    if (!transfer) return fail(reply, 404, 'NOT_FOUND', 'Không tìm thấy lệnh chuyển tiền quốc tế');
    if (transfer.userId !== userId && !isAdminOrCompliance(req)) {
      return fail(reply, 403, 'FORBIDDEN', 'Không có quyền truy cập giao dịch này');
    }
    return ok('Chi tiết điện chuyển tiền SWIFT', transfer);
  });

  app.post('/api/v1/remittance/admin/swift/:id/settle', async (req, reply) => {
    const actor = headerString(req, 'x-user-id') || 'admin';
    if (!isAdminOrCompliance(req)) {
      return fail(reply, 403, 'FORBIDDEN', 'Chỉ Manager/Admin/Compliance mới được tất toán SWIFT');
    }
    const { id } = req.params as { id: string };
    const body = adminActionSchema.safeParse(req.body ?? {});
    try {
      const updated = await deps.repo.transitionTransferStatus({
        id,
        expectedFromStatuses: ['DEBITED', 'COMPLIANCE_HOLD', 'TRANSMITTED'],
        toStatus: 'SETTLED',
        actor,
        note: body.success && body.data.reason ? body.data.reason : 'Ngân hàng đối tác xác nhận đã ghi có MT103',
      });
      if (!updated) return fail(reply, 404, 'NOT_FOUND', 'Không tìm thấy lệnh chuyển tiền SWIFT');
      return ok('Đã xác nhận tất toán điện SWIFT', updated);
    } catch (e) {
      return fail(reply, 409, 'INVALID_TRANSITION', (e as Error).message);
    }
  });

  app.post('/api/v1/remittance/admin/swift/:id/reject', async (req, reply) => {
    const actor = headerString(req, 'x-user-id') || 'admin';
    if (!isAdminOrCompliance(req)) {
      return fail(reply, 403, 'FORBIDDEN', 'Chỉ Manager/Admin/Compliance mới được từ chối/hoàn tiền SWIFT');
    }
    const { id } = req.params as { id: string };
    const body = adminActionSchema.safeParse(req.body ?? {});
    const reason = body.success && body.data.reason ? body.data.reason : 'Từ chối điện SWIFT và hoàn tiền về ví VND';
    try {
      const updated = await deps.repo.transitionTransferStatus({
        id,
        expectedFromStatuses: ['DEBITED', 'COMPLIANCE_HOLD', 'TRANSMITTED'],
        toStatus: 'REVERSED',
        actor,
        note: reason,
        failureReason: reason,
      });
      if (!updated) return fail(reply, 404, 'NOT_FOUND', 'Không tìm thấy lệnh chuyển tiền SWIFT');

      await deps.paymentBridge.refundVnd({
        referenceCode: updated.mt103Ref,
        userId: updated.userId,
        amountVnd: updated.totalVnd,
        txType: 'SWIFT_REFUND',
        idempotencyKey: `swift-refund:${updated.id}`,
        note: `Hoàn tiền lệnh SWIFT ${updated.mt103Ref}: ${reason}`,
      });

      return ok('Đã từ chối điện SWIFT và hoàn tiền về ví khách hàng', updated);
    } catch (e) {
      return fail(reply, 409, 'INVALID_TRANSITION', (e as Error).message);
    }
  });

  return app;
}
