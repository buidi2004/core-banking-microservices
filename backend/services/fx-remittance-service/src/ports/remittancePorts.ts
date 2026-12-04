export interface FxRateRow {
  currency: string;
  countryName: string;
  buyRateVnd: string;
  sellRateVnd: string;
  defaultSwift: string;
  defaultBankName: string;
  source: string;
  updatedAt: string;
}

export interface FxQuoteRow {
  id: string;
  userId: string;
  currency: string;
  foreignAmount: string;
  appliedRateVnd: string;
  vndAmount: number;
  feeVnd: number;
  totalVnd: number;
  status: string;
  expiresAt: string;
  createdAt: string;
}

export interface SwiftTransferRow {
  id: string;
  uetr: string;
  mt103Ref: string;
  quoteId: string | null;
  userId: string;
  walletTransactionId: string | null;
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
  status: string;
  failureReason: string | null;
  idempotencyKey: string;
  createdAt: string;
  updatedAt: string;
}

export interface PaymentBridgePort {
  debitVnd(input: {
    referenceCode: string;
    userId: string;
    amountVnd: number;
    feeVnd: number;
    txType: string;
    idempotencyKey: string;
    note: string;
  }): Promise<{ transactionId: string; transactionCode: string; balanceAfter?: number }>;

  refundVnd(input: {
    referenceCode: string;
    userId: string;
    amountVnd: number;
    txType: string;
    idempotencyKey: string;
    note: string;
  }): Promise<{ transactionId: string; transactionCode: string; balanceAfter?: number }>;
}

export interface AmlScreeningPort {
  screenSwiftTransfer(input: {
    referenceId: string;
    userId: string;
    beneficiaryName: string;
    beneficiaryAccount: string;
    swiftCode: string;
    countryCode: string;
    amountVnd: number;
  }): Promise<{ decision: 'CLEAR' | 'REVIEW' | 'BLOCK'; reason?: string; matchedEntry?: string }>;
}

export interface RemittanceQueuePort {
  enqueueTransmission(transferId: string): Promise<void>;
}

export interface RemittanceRepositoryPort {
  listRates(): Promise<FxRateRow[]>;
  findRateByCurrency(currency: string): Promise<FxRateRow | null>;
  createQuote(input: {
    userId: string;
    currency: string;
    foreignAmount: string;
    appliedRateVnd: string;
    vndAmount: number;
    feeVnd: number;
    totalVnd: number;
    expiresAt: Date;
  }): Promise<FxQuoteRow>;
  findTransferByIdempotencyKey(idempotencyKey: string): Promise<SwiftTransferRow | null>;
  reserveQuoteAndCreateTransfer(input: {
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
  }): Promise<SwiftTransferRow>;
  findTransferById(id: string): Promise<SwiftTransferRow | null>;
  listTransfersByUser(userId: string): Promise<SwiftTransferRow[]>;
  listAllTransfers(status?: string): Promise<SwiftTransferRow[]>;
  transitionTransferStatus(input: {
    id: string;
    expectedFromStatuses: string[];
    toStatus: string;
    actor: string;
    note?: string;
    failureReason?: string;
  }): Promise<SwiftTransferRow | null>;
}
