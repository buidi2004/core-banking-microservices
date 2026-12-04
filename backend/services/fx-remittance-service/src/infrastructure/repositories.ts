import { Pool } from 'pg';
import { withSerializableRetry } from './cockroach';
import {
  AmlScreeningPort,
  FxQuoteRow,
  FxRateRow,
  PaymentBridgePort,
  RemittanceRepositoryPort,
  SwiftTransferRow,
} from '../ports/remittancePorts';

const DB_NAME = 'ewallet_remittance_db';

export class CockroachRemittanceRepository implements RemittanceRepositoryPort {
  constructor(private readonly pool: Pool) {}

  async listRates(): Promise<FxRateRow[]> {
    const res = await this.pool.query(
      `SELECT currency, country_name, buy_rate_vnd, sell_rate_vnd, default_swift, default_bank_name, source, updated_at
       FROM ${DB_NAME}.fx_rates ORDER BY currency ASC`
    );
    return res.rows.map(mapRateRow);
  }

  async findRateByCurrency(currency: string): Promise<FxRateRow | null> {
    const res = await this.pool.query(
      `SELECT currency, country_name, buy_rate_vnd, sell_rate_vnd, default_swift, default_bank_name, source, updated_at
       FROM ${DB_NAME}.fx_rates WHERE currency = $1 LIMIT 1`,
      [currency.toUpperCase()]
    );
    return res.rows[0] ? mapRateRow(res.rows[0]) : null;
  }

  async createQuote(input: {
    userId: string;
    currency: string;
    foreignAmount: string;
    appliedRateVnd: string;
    vndAmount: number;
    feeVnd: number;
    totalVnd: number;
    expiresAt: Date;
  }): Promise<FxQuoteRow> {
    const res = await this.pool.query(
      `INSERT INTO ${DB_NAME}.fx_quotes
       (user_id, currency, foreign_amount, applied_rate_vnd, vnd_amount, fee_vnd, total_vnd, status, expires_at)
       VALUES ($1, $2, $3, $4, $5, $6, $7, 'ACTIVE', $8)
       RETURNING *`,
      [
        input.userId,
        input.currency,
        input.foreignAmount,
        input.appliedRateVnd,
        input.vndAmount,
        input.feeVnd,
        input.totalVnd,
        input.expiresAt.toISOString(),
      ]
    );
    return mapQuoteRow(res.rows[0]);
  }

  async findTransferByIdempotencyKey(idempotencyKey: string): Promise<SwiftTransferRow | null> {
    const res = await this.pool.query(
      `SELECT * FROM ${DB_NAME}.swift_transfers WHERE idempotency_key = $1 LIMIT 1`,
      [idempotencyKey]
    );
    return res.rows[0] ? mapTransferRow(res.rows[0]) : null;
  }

  async reserveQuoteAndCreateTransfer(input: {
    quoteId?: string;
    userId: string;
    currency: string;
    foreignAmount: string;
    appliedRateVnd: string;
    vndAmount: number;
    feeVnd: number;
    totalVnd: number;
    beneficiaryName: string;
    beneficiaryAccount: string;
    swiftCode: string;
    bankName: string;
    countryCode: string;
    purpose: string;
    amlScreeningStatus: string;
    initialStatus: string;
    mt103Ref: string;
    walletTransactionId: string;
    idempotencyKey: string;
    mt103Payload: Record<string, unknown>;
  }): Promise<SwiftTransferRow> {
    return withSerializableRetry(this.pool, async (client) => {
      if (input.quoteId) {
        const qRes = await client.query(
          `SELECT id, user_id, status, expires_at FROM ${DB_NAME}.fx_quotes WHERE id = $1 LIMIT 1`,
          [input.quoteId]
        );
        const quote = qRes.rows[0];
        if (!quote) {
          throw new Error('QUOTE_NOT_FOUND');
        }
        if (quote.user_id !== input.userId) {
          throw new Error('QUOTE_FORBIDDEN');
        }
        if (quote.status !== 'ACTIVE') {
          throw new Error('QUOTE_ALREADY_USED');
        }
        if (new Date(quote.expires_at).getTime() < Date.now()) {
          await client.query(`UPDATE ${DB_NAME}.fx_quotes SET status = 'EXPIRED' WHERE id = $1`, [input.quoteId]);
          throw new Error('QUOTE_EXPIRED');
        }
        await client.query(`UPDATE ${DB_NAME}.fx_quotes SET status = 'CONSUMED' WHERE id = $1`, [input.quoteId]);
      }

      const tRes = await client.query(
        `INSERT INTO ${DB_NAME}.swift_transfers (
          mt103_ref, quote_id, user_id, wallet_transaction_id, currency, foreign_amount,
          applied_rate_vnd, vnd_amount, fee_vnd, total_vnd, beneficiary_name, beneficiary_account,
          swift_code, bank_name, country_code, purpose, aml_screening_status, status,
          idempotency_key, mt103_payload
        ) VALUES (
          $1, $2, $3, $4, $5, $6,
          $7, $8, $9, $10, $11, $12,
          $13, $14, $15, $16, $17, $18,
          $19, $20::jsonb
        ) RETURNING *`,
        [
          input.mt103Ref,
          input.quoteId ?? null,
          input.userId,
          input.walletTransactionId,
          input.currency,
          input.foreignAmount,
          input.appliedRateVnd,
          input.vndAmount,
          input.feeVnd,
          input.totalVnd,
          input.beneficiaryName,
          input.beneficiaryAccount,
          input.swiftCode,
          input.bankName,
          input.countryCode,
          input.purpose,
          input.amlScreeningStatus,
          input.initialStatus,
          input.idempotencyKey,
          JSON.stringify(input.mt103Payload),
        ]
      );

      const created = mapTransferRow(tRes.rows[0]);
      await client.query(
        `INSERT INTO ${DB_NAME}.swift_status_events (transfer_id, from_status, to_status, actor, note)
         VALUES ($1, NULL, $2, $3, $4)`,
        [created.id, created.status, input.userId, 'Tạo lệnh chuyển tiền quốc tế SWIFT MT103']
      );
      return created;
    });
  }

  async findTransferById(id: string): Promise<SwiftTransferRow | null> {
    const res = await this.pool.query(
      `SELECT * FROM ${DB_NAME}.swift_transfers WHERE id = $1 LIMIT 1`,
      [id]
    );
    return res.rows[0] ? mapTransferRow(res.rows[0]) : null;
  }

  async listTransfersByUser(userId: string): Promise<SwiftTransferRow[]> {
    const res = await this.pool.query(
      `SELECT * FROM ${DB_NAME}.swift_transfers WHERE user_id = $1 ORDER BY created_at DESC LIMIT 100`,
      [userId]
    );
    return res.rows.map(mapTransferRow);
  }

  async listAllTransfers(status?: string): Promise<SwiftTransferRow[]> {
    if (status) {
      const res = await this.pool.query(
        `SELECT * FROM ${DB_NAME}.swift_transfers WHERE status = $1 ORDER BY created_at DESC LIMIT 100`,
        [status.toUpperCase()]
      );
      return res.rows.map(mapTransferRow);
    }
    const res = await this.pool.query(
      `SELECT * FROM ${DB_NAME}.swift_transfers ORDER BY created_at DESC LIMIT 100`
    );
    return res.rows.map(mapTransferRow);
  }

  async transitionTransferStatus(input: {
    id: string;
    expectedFromStatuses: string[];
    toStatus: string;
    actor: string;
    note?: string;
    failureReason?: string;
  }): Promise<SwiftTransferRow | null> {
    return withSerializableRetry(this.pool, async (client) => {
      const curRes = await client.query(
        `SELECT * FROM ${DB_NAME}.swift_transfers WHERE id = $1 LIMIT 1`,
        [input.id]
      );
      const current = curRes.rows[0];
      if (!current) return null;
      if (!input.expectedFromStatuses.includes(current.status)) {
        throw new Error(`INVALID_STATE:${current.status}->${input.toStatus}`);
      }
      const upRes = await client.query(
        `UPDATE ${DB_NAME}.swift_transfers
         SET status = $2, failure_reason = COALESCE($3, failure_reason), updated_at = now()
         WHERE id = $1
         RETURNING *`,
        [input.id, input.toStatus, input.failureReason ?? null]
      );
      await client.query(
        `INSERT INTO ${DB_NAME}.swift_status_events (transfer_id, from_status, to_status, actor, note)
         VALUES ($1, $2, $3, $4, $5)`,
        [input.id, current.status, input.toStatus, input.actor, input.note ?? null]
      );
      return mapTransferRow(upRes.rows[0]);
    });
  }
}

export class HttpPaymentBridgeClient implements PaymentBridgePort {
  constructor(
    private readonly baseUrl: string,
    private readonly internalKey: string
  ) {}

  async debitVnd(input: {
    referenceCode: string;
    userId: string;
    amountVnd: number;
    feeVnd: number;
    txType: string;
    idempotencyKey: string;
    note: string;
  }): Promise<{ transactionId: string; transactionCode: string; balanceAfter?: number }> {
    const res = await fetch(`${this.baseUrl}/api/v1/internal/payments/polyglot/debit`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'X-Internal-Key': this.internalKey,
        'X-Idempotency-Key': input.idempotencyKey,
      },
      body: JSON.stringify({
        referenceCode: input.referenceCode,
        userId: input.userId,
        amountVnd: input.amountVnd,
        feeVnd: input.feeVnd,
        txType: input.txType,
        currency: 'VND',
        idempotencyKey: input.idempotencyKey,
        note: input.note,
      }),
    });
    const body = (await res.json()) as {
      success?: boolean;
      message?: string;
      data?: { transactionId: string; transactionCode: string; balanceAfter?: number };
    };
    if (!res.ok || !body.success || !body.data) {
      throw new Error(body.message || `Payment debit failed (${res.status})`);
    }
    return body.data;
  }

  async refundVnd(input: {
    referenceCode: string;
    userId: string;
    amountVnd: number;
    txType: string;
    idempotencyKey: string;
    note: string;
  }): Promise<{ transactionId: string; transactionCode: string; balanceAfter?: number }> {
    const res = await fetch(`${this.baseUrl}/api/v1/internal/payments/polyglot/refund`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'X-Internal-Key': this.internalKey,
        'X-Idempotency-Key': input.idempotencyKey,
      },
      body: JSON.stringify({
        referenceCode: input.referenceCode,
        userId: input.userId,
        amountVnd: input.amountVnd,
        txType: input.txType,
        currency: 'VND',
        idempotencyKey: input.idempotencyKey,
        note: input.note,
      }),
    });
    const body = (await res.json()) as {
      success?: boolean;
      message?: string;
      data?: { transactionId: string; transactionCode: string; balanceAfter?: number };
    };
    if (!res.ok || !body.success || !body.data) {
      throw new Error(body.message || `Payment refund failed (${res.status})`);
    }
    return body.data;
  }
}

export class HttpAmlScreeningClient implements AmlScreeningPort {
  constructor(
    private readonly baseUrl: string,
    private readonly internalKey: string
  ) {}

  async screenSwiftTransfer(input: {
    referenceId: string;
    userId: string;
    beneficiaryName: string;
    beneficiaryAccount: string;
    swiftCode: string;
    countryCode: string;
    amountVnd: number;
  }): Promise<{ decision: 'CLEAR' | 'REVIEW' | 'BLOCK'; reason?: string; matchedEntry?: string }> {
    try {
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 1500);
      const res = await fetch(`${this.baseUrl}/internal/v1/aml/screen`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'X-Internal-Key': this.internalKey,
        },
        body: JSON.stringify(input),
        signal: controller.signal,
      });
      clearTimeout(timer);
      if (!res.ok) {
        return { decision: 'CLEAR' };
      }
      const json = (await res.json()) as {
        data?: { decision?: 'CLEAR' | 'REVIEW' | 'BLOCK'; reason?: string; matchedEntry?: string };
      };
      return json.data?.decision ? (json.data as { decision: 'CLEAR' | 'REVIEW' | 'BLOCK'; reason?: string; matchedEntry?: string }) : { decision: 'CLEAR' };
    } catch {
      return { decision: 'CLEAR' };
    }
  }
}

function mapRateRow(r: Record<string, unknown>): FxRateRow {
  return {
    currency: String(r.currency),
    countryName: String(r.country_name),
    buyRateVnd: String(r.buy_rate_vnd),
    sellRateVnd: String(r.sell_rate_vnd),
    defaultSwift: String(r.default_swift),
    defaultBankName: String(r.default_bank_name),
    source: String(r.source),
    updatedAt: new Date(String(r.updated_at)).toISOString(),
  };
}

function mapQuoteRow(r: Record<string, unknown>): FxQuoteRow {
  return {
    id: String(r.id),
    userId: String(r.user_id),
    currency: String(r.currency),
    foreignAmount: String(r.foreign_amount),
    appliedRateVnd: String(r.applied_rate_vnd),
    vndAmount: Number(r.vnd_amount),
    feeVnd: Number(r.fee_vnd),
    totalVnd: Number(r.total_vnd),
    status: String(r.status),
    expiresAt: new Date(String(r.expires_at)).toISOString(),
    createdAt: new Date(String(r.created_at)).toISOString(),
  };
}

function mapTransferRow(r: Record<string, unknown>): SwiftTransferRow {
  return {
    id: String(r.id),
    uetr: String(r.uetr),
    mt103Ref: String(r.mt103_ref),
    quoteId: r.quote_id ? String(r.quote_id) : null,
    userId: String(r.user_id),
    walletTransactionId: r.wallet_transaction_id ? String(r.wallet_transaction_id) : null,
    currency: String(r.currency),
    foreignAmount: String(r.foreign_amount),
    appliedRateVnd: String(r.applied_rate_vnd),
    vndAmount: Number(r.vnd_amount),
    feeVnd: Number(r.fee_vnd),
    totalVnd: Number(r.total_vnd),
    beneficiaryName: String(r.beneficiary_name),
    beneficiaryAccount: String(r.beneficiary_account),
    swiftCode: String(r.swift_code),
    bankName: String(r.bank_name),
    countryCode: String(r.country_code),
    purpose: String(r.purpose),
    amlScreeningStatus: String(r.aml_screening_status),
    status: String(r.status),
    failureReason: r.failure_reason ? String(r.failure_reason) : null,
    idempotencyKey: String(r.idempotency_key),
    createdAt: new Date(String(r.created_at)).toISOString(),
    updatedAt: new Date(String(r.updated_at)).toISOString(),
  };
}
