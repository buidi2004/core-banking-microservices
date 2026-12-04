import type { LucideIcon } from 'lucide-react';

export type TabId =
  | 'DEPOSIT'
  | 'SWIFT_FX'
  | 'LOANS'
  | 'LEDGER'
  | 'ACCOUNTS'
  | 'CARDS'
  | 'KYC'
  | 'SAVINGS'
  | 'SUPPORT'
  | 'LIFESTYLE_VAS'
  | 'OPERATIONS'
  | 'AML'
  | 'RISK_LIMIT'
  | 'RECONCILIATION'
  | 'AUDIT'
  | 'CRYPTO'
  | 'CHATBOT'
  | 'BANNERS';

export type NavCategory = 'OPERATIONS' | 'LENDING' | 'CUSTOMERS' | 'LEDGER_GOVERNANCE';

export type NavTab = {
  id: TabId;
  category: NavCategory;
  label: string;
  icon: LucideIcon;
  badge?: number;
};

/** Nhãn nhóm sidebar — giữ nguyên phân loại nghiệp vụ đã có của portal */
export const CATEGORY_GROUP_LABELS: Record<NavCategory, string> = {
  OPERATIONS: 'Giao dịch quầy',
  LENDING: 'Tín dụng & Tiết kiệm',
  CUSTOMERS: 'Khách hàng',
  LEDGER_GOVERNANCE: 'Sổ cái & Kiểm soát',
};
