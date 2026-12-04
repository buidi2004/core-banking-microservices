import Decimal from 'decimal.js';

export const SWIFT_FEE_VND = 120000;
export const QUOTE_TTL_SECONDS = 60;

export const SUPPORTED_PURPOSES = [
  'STUDY',
  'FAMILY_SUPPORT',
  'MEDICAL',
  'BUSINESS_TRAVEL',
  'TRANSFER',
] as const;

export type SwiftTransferStatus =
  | 'DEBITED'
  | 'COMPLIANCE_HOLD'
  | 'TRANSMITTED'
  | 'SETTLED'
  | 'REVERSED';

const ALLOWED_TRANSITIONS: Record<SwiftTransferStatus, SwiftTransferStatus[]> = {
  DEBITED: ['COMPLIANCE_HOLD', 'TRANSMITTED', 'REVERSED'],
  COMPLIANCE_HOLD: ['TRANSMITTED', 'REVERSED'],
  TRANSMITTED: ['SETTLED', 'REVERSED'],
  SETTLED: [],
  REVERSED: [],
};

const IBAN_COUNTRY_PREFIXES = new Set([
  'DE', 'FR', 'GB', 'ES', 'IT', 'NL', 'BE', 'AT', 'IE', 'PT', 'FI', 'SE', 'DK', 'PL', 'CZ', 'LU',
]);

export function normalizeSwiftBic(raw: string): string {
  return raw.trim().toUpperCase().replace(/\s+/g, '');
}

/** ISO 9362 SWIFT/BIC format check (8 or 11 alphanumeric characters). */
export function isValidSwiftBic(raw: string): boolean {
  const code = normalizeSwiftBic(raw);
  return /^[A-Z]{4}[A-Z]{2}[A-Z0-9]{2}([A-Z0-9]{3})?$/.test(code);
}

/**
 * Validates ISO 13616 IBAN using MOD-97-10 checksum.
 * Non-IBAN corridor countries (US, JP, KR, SG, AU) validate length and alphanumeric format.
 */
export function isValidBeneficiaryAccount(rawAccount: string, countryCode: string): boolean {
  const clean = rawAccount.trim().toUpperCase().replace(/[\s-]+/g, '');
  if (!/^[A-Z0-9]{6,34}$/.test(clean)) {
    return false;
  }
  const upperCountry = countryCode.trim().toUpperCase();
  const prefix = clean.slice(0, 2);
  if (IBAN_COUNTRY_PREFIXES.has(upperCountry) || (IBAN_COUNTRY_PREFIXES.has(prefix) && /^\d{2}/.test(clean.slice(2, 4)))) {
    return verifyIbanChecksum(clean);
  }
  return clean.length >= 6 && clean.length <= 34;
}

export function verifyIbanChecksum(ibanRaw: string): boolean {
  const iban = ibanRaw.trim().toUpperCase().replace(/\s+/g, '');
  if (!/^[A-Z]{2}\d{2}[A-Z0-9]{11,30}$/.test(iban)) {
    return false;
  }
  const rearranged = iban.slice(4) + iban.slice(0, 4);
  let remainder = 0;
  for (const ch of rearranged) {
    const code = ch.charCodeAt(0);
    const expanded = code >= 65 && code <= 90 ? String(code - 55) : ch;
    for (const digitChar of expanded) {
      remainder = (remainder * 10 + (digitChar.charCodeAt(0) - 48)) % 97;
    }
  }
  return remainder === 1;
}

export interface FxCalculationResult {
  foreignAmount: string;
  appliedRateVnd: string;
  vndAmount: number;
  feeVnd: number;
  totalVnd: number;
}

/** Exact decimal currency conversion (no IEEE-754 floating-point drift). */
export function calculateFxConversion(
  foreignAmountInput: string | number,
  rateVndInput: string | number,
  feeVnd: number = SWIFT_FEE_VND
): FxCalculationResult {
  const foreign = new Decimal(foreignAmountInput);
  const rate = new Decimal(rateVndInput);
  if (!foreign.isFinite() || foreign.lte(0)) {
    throw new Error('Số tiền ngoại tệ phải lớn hơn 0');
  }
  if (!rate.isFinite() || rate.lte(0)) {
    throw new Error('Tỷ giá quy đổi không hợp lệ');
  }
  const vndDecimal = foreign.mul(rate).toDecimalPlaces(0, Decimal.ROUND_HALF_UP);
  const vndAmount = vndDecimal.toNumber();
  const safeFee = Math.max(0, Math.round(feeVnd));
  return {
    foreignAmount: foreign.toDecimalPlaces(2, Decimal.ROUND_HALF_UP).toFixed(2),
    appliedRateVnd: rate.toDecimalPlaces(4, Decimal.ROUND_HALF_UP).toFixed(4),
    vndAmount,
    feeVnd: safeFee,
    totalVnd: vndAmount + safeFee,
  };
}

export function canTransitionStatus(from: SwiftTransferStatus, to: SwiftTransferStatus): boolean {
  return ALLOWED_TRANSITIONS[from]?.includes(to) ?? false;
}

export function buildMt103Reference(): string {
  const ts = Date.now().toString(36).toUpperCase();
  const rnd = Math.random().toString(36).slice(2, 7).toUpperCase();
  return `MT103-${ts}-${rnd}`;
}
