import { describe, expect, it } from 'vitest';
import {
  calculateFxConversion,
  isValidBeneficiaryAccount,
  isValidSwiftBic,
  verifyIbanChecksum,
} from '../src/domain/swiftValidators';
import { buildApp } from '../src/app';
import {
  AmlScreeningPort,
  FxQuoteRow,
  FxRateRow,
  PaymentBridgePort,
  RemittanceQueuePort,
  RemittanceRepositoryPort,
  SwiftTransferRow,
} from '../src/ports/remittancePorts';

describe('SWIFT / IBAN / FX Domain Validators', () => {
  it('validates ISO 9362 SWIFT/BIC codes accurately', () => {
    expect(isValidSwiftBic('CHASUS33')).toBe(true);
    expect(isValidSwiftBic('CHAS US 33 XXX')).toBe(true);
    expect(isValidSwiftBic('BNPAFRPP')).toBe(true);
    expect(isValidSwiftBic('1234US33')).toBe(false);
    expect(isValidSwiftBic('SHORT')).toBe(false);
  });

  it('validates ISO 13616 IBAN checksum using MOD-97-10', () => {
    expect(verifyIbanChecksum('DE89370400440532013000')).toBe(true);
    expect(verifyIbanChecksum('FR1420041010050500013M02606')).toBe(true);
    expect(verifyIbanChecksum('DE89370400440532013001')).toBe(false);
    expect(isValidBeneficiaryAccount('US98234819230182', 'US')).toBe(true);
    expect(isValidBeneficiaryAccount('FR1420041010050500013M02606', 'EUR')).toBe(true);
    expect(isValidBeneficiaryAccount('FR9920041010050500013M02606', 'FR')).toBe(false);
  });

  it('computes exact Decimal VND conversion without float drift', () => {
    const res = calculateFxConversion('1000.25', '25450.0000', 120000);
    expect(res.foreignAmount).toBe('1000.25');
    expect(res.vndAmount).toBe(25456363);
    expect(res.feeVnd).toBe(120000);
    expect(res.totalVnd).toBe(25576363);
  });
});

function makeInMemoryDeps(amlDecision: 'CLEAR' | 'REVIEW' | 'BLOCK' = 'CLEAR') {
  const rates: FxRateRow[] = [
    {
      currency: 'USD',
      countryName: 'Hoa Kỳ (Mỹ)',
      buyRateVnd: '25150.0000',
      sellRateVnd: '25450.0000',
      defaultSwift: 'CHASUS33',
      defaultBankName: 'JPMorgan Chase Bank, N.A.',
      source: 'SBV_INTERBANK',
      updatedAt: new Date().toISOString(),
    },
  ];
  const quotes = new Map<string, FxQuoteRow>();
  const transfers = new Map<string, SwiftTransferRow>();
  const debits: number[] = [];
  const refunds: number[] = [];
  const queuedIds: string[] = [];

  const repo: RemittanceRepositoryPort = {
    async listRates() {
      return rates;
    },
    async findRateByCurrency(currency) {
      return rates.find((r) => r.currency === currency.toUpperCase()) ?? null;
    },
    async createQuote(input) {
      const q: FxQuoteRow = {
        id: '11111111-1111-4111-8111-111111111111',
        userId: input.userId,
        currency: input.currency,
        foreignAmount: input.foreignAmount,
        appliedRateVnd: input.appliedRateVnd,
        vndAmount: input.vndAmount,
        feeVnd: input.feeVnd,
        totalVnd: input.totalVnd,
        status: 'ACTIVE',
        expiresAt: input.expiresAt.toISOString(),
        createdAt: new Date().toISOString(),
      };
      quotes.set(q.id, q);
      return q;
    },
    async findTransferByIdempotencyKey(key) {
      return [...transfers.values()].find((t) => t.idempotencyKey === key) ?? null;
    },
    async reserveQuoteAndCreateTransfer(input) {
      if (input.quoteId) {
        const q = quotes.get(input.quoteId);
        if (!q || q.status !== 'ACTIVE') throw new Error('QUOTE_ALREADY_USED');
        q.status = 'CONSUMED';
      }
      const row: SwiftTransferRow = {
        id: '22222222-2222-4222-8222-222222222222',
        uetr: '33333333-3333-4333-8333-333333333333',
        mt103Ref: input.mt103Ref,
        quoteId: input.quoteId ?? null,
        userId: input.userId,
        walletTransactionId: input.walletTransactionId,
        currency: input.currency,
        foreignAmount: input.foreignAmount,
        appliedRateVnd: input.appliedRateVnd,
        vndAmount: input.vndAmount,
        feeVnd: input.feeVnd,
        totalVnd: input.totalVnd,
        beneficiaryName: input.beneficiaryName,
        beneficiaryAccount: input.beneficiaryAccount,
        swiftCode: input.swiftCode,
        bankName: input.bankName,
        countryCode: input.countryCode,
        purpose: input.purpose,
        amlScreeningStatus: input.amlScreeningStatus,
        status: input.initialStatus,
        failureReason: null,
        idempotencyKey: input.idempotencyKey,
        createdAt: new Date().toISOString(),
        updatedAt: new Date().toISOString(),
      };
      transfers.set(row.id, row);
      return row;
    },
    async findTransferById(id) {
      return transfers.get(id) ?? null;
    },
    async listTransfersByUser(userId) {
      return [...transfers.values()].filter((t) => t.userId === userId);
    },
    async listAllTransfers() {
      return [...transfers.values()];
    },
    async transitionTransferStatus(input) {
      const row = transfers.get(input.id);
      if (!row) return null;
      if (!input.expectedFromStatuses.includes(row.status)) {
        throw new Error(`INVALID_STATE:${row.status}->${input.toStatus}`);
      }
      row.status = input.toStatus;
      if (input.failureReason) row.failureReason = input.failureReason;
      return row;
    },
  };

  const paymentBridge: PaymentBridgePort = {
    async debitVnd(input) {
      debits.push(input.amountVnd);
      return { transactionId: 'wallet-tx-1', transactionCode: 'EXTD_1', balanceAfter: 10_000_000 };
    },
    async refundVnd(input) {
      refunds.push(input.amountVnd);
      return { transactionId: 'wallet-tx-refund-1', transactionCode: 'EXTC_1', balanceAfter: 35_570_000 };
    },
  };

  const amlScreening: AmlScreeningPort = {
    async screenSwiftTransfer() {
      return {
        decision: amlDecision,
        reason: amlDecision === 'BLOCK' ? 'Sanction hit' : undefined,
      };
    },
  };

  const queue: RemittanceQueuePort = {
    async enqueueTransmission(id) {
      queuedIds.push(id);
    },
  };

  return { app: buildApp({ repo, paymentBridge, amlScreening, queue }), debits, refunds, queuedIds };
}

describe('fx-remittance-service HTTP API', () => {
  it('creates quote, executes SWIFT transfer, debits VND, and rejects with auto-refund', async () => {
    const { app, debits, refunds, queuedIds } = makeInMemoryDeps('CLEAR');

    const qRes = await app.inject({
      method: 'POST',
      url: '/api/v1/fx/quotes',
      headers: { 'x-user-id': 'user-1' },
      payload: { currency: 'USD', foreignAmount: 1000 },
    });
    expect(qRes.statusCode).toBe(201);
    const quoteId = qRes.json().data.id;
    expect(qRes.json().data.totalVnd).toBe(25570000);

    const tRes = await app.inject({
      method: 'POST',
      url: '/api/v1/remittance/swift',
      headers: { 'x-user-id': 'user-1', 'x-idempotency-key': 'idem-swift-1' },
      payload: {
        quoteId,
        currency: 'USD',
        foreignAmount: 1000,
        beneficiaryName: 'Johnathan Doe',
        beneficiaryAccount: 'US98234819230182',
        swiftCode: 'CHASUS33',
        bankName: 'JPMorgan Chase Bank, N.A.',
        countryCode: 'US',
        purpose: 'STUDY',
      },
    });
    expect(tRes.statusCode).toBe(201);
    expect(debits).toEqual([25570000]);
    expect(queuedIds.length).toBe(1);
    const transferId = tRes.json().data.id;

    const rejRes = await app.inject({
      method: 'POST',
      url: `/api/v1/remittance/admin/swift/${transferId}/reject`,
      headers: { 'x-user-id': 'mgr-1', 'x-user-role': 'ROLE_MANAGER' },
      payload: { reason: 'Incorrect beneficiary details' },
    });
    expect(rejRes.statusCode).toBe(200);
    expect(rejRes.json().data.status).toBe('REVERSED');
    expect(refunds).toEqual([25570000]);
  });

  it('blocks transfer BEFORE debiting VND when AML sanction check returns BLOCK', async () => {
    const { app, debits } = makeInMemoryDeps('BLOCK');
    const res = await app.inject({
      method: 'POST',
      url: '/api/v1/remittance/swift',
      headers: { 'x-user-id': 'user-1' },
      payload: {
        currency: 'USD',
        foreignAmount: 500,
        beneficiaryName: 'VIKTOR PETROV',
        beneficiaryAccount: 'US98234819230182',
        swiftCode: 'VTBRRUMM',
        bankName: 'Sanctioned Bank',
        countryCode: 'RU',
      },
    });
    expect(res.statusCode).toBe(422);
    expect(res.json().errorCode).toBe('AML_SANCTION_BLOCKED');
    expect(debits).toEqual([]);
  });
});
