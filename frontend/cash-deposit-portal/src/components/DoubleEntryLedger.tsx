import React from 'react';
import { LedgerBalance } from '../types';
import { formatCurrency } from '../utils';
import { Scale, CheckCircle2, AlertTriangle } from 'lucide-react';
import { SectionCard } from '@/components/shared/SectionCard';
import { StatusBadge } from '@/components/shared/StatusBadge';

interface DoubleEntryLedgerProps {
  ledger: LedgerBalance;
}

export function DoubleEntryLedger({ ledger }: DoubleEntryLedgerProps) {
  const isBalanced = ledger.delta === 0;

  return (
    <SectionCard
      title="Hạch toán sổ cái kép"
      description="Double-entry balance — định lý bảo toàn tiền tệ"
      icon={<Scale />}
      actions={
        <StatusBadge
          tone={isBalanced ? 'success' : 'negative'}
          icon={isBalanced ? <CheckCircle2 /> : <AlertTriangle />}
          label={`Delta = ${formatCurrency(ledger.delta)}`}
        />
      }
    >
      <dl className="text-sm">
        <div className="flex items-center justify-between border-b py-2.5">
          <dt className="font-medium text-emerald-600 dark:text-emerald-400">Nợ (Debit) TK 1011 — Quỹ tiền mặt quầy BR_Q1</dt>
          <dd className="font-mono font-semibold tabular-nums">+{formatCurrency(ledger.debit1011)}</dd>
        </div>
        <div className="flex items-center justify-between border-b py-2.5">
          <dt className="font-medium">Có (Credit) TK 4211 — Tiền gửi ví khách hàng</dt>
          <dd className="font-mono font-semibold tabular-nums">+{formatCurrency(ledger.credit4211)}</dd>
        </div>
        <div className="flex items-center justify-between pt-3 font-semibold">
          <dt>Δ Balance</dt>
          <dd className={isBalanced ? 'font-mono text-emerald-600 tabular-nums dark:text-emerald-400' : 'font-mono text-red-600 tabular-nums dark:text-red-400'}>
            {formatCurrency(ledger.delta)} {isBalanced ? '(cân bằng 100%)' : '(mất cân bằng!)'}
          </dd>
        </div>
      </dl>
    </SectionCard>
  );
}
