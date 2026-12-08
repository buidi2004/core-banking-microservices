import type { ReactNode } from 'react';
import { cn } from 'cn';
import { Badge } from '@/components/ui/badge';

export type StatusTone = 'success' | 'warning' | 'negative' | 'info' | 'neutral';

const TONE_CLASSES: Record<StatusTone, string> = {
  success: 'bg-emerald-500/10 text-emerald-600 dark:text-emerald-400',
  warning: 'bg-amber-500/10 text-amber-600 dark:text-amber-400',
  negative: 'bg-red-500/10 text-red-600 dark:text-red-400',
  info: 'bg-sky-500/10 text-sky-600 dark:text-sky-400',
  neutral: 'bg-muted text-muted-foreground',
};

/** Quy đổi trạng thái nghiệp vụ (chuỗi API) → tông màu badge. Không nhận diện → neutral. */
export function statusTone(status?: string | null): StatusTone {
  const s = (status || '').toUpperCase();
  if (!s) return 'neutral';
  if (
    /SUCCESS|COMPLETED|APPROVED|ACTIVE|VERIFIED|POSTED|RECONCILED|RESOLVED|MATCHED|HEALTHY|UP|PASS|DONE|CLOSED|PAID|SETTLED|DISBURSED|RESOLVED|OK|LIVE|ENABLED|UNLOCKED|PASS/.test(
      s
    ) &&
    !/UNSUCCESS|NOT_/.test(s)
  ) {
    return 'success';
  }
  if (/FAIL|REJECT|BLOCK|BAN|LOCK|ERROR|FRAUD|HIGH_RISK|BREACH|UNBALANCED|OVERDUE|DOWN|CRITICAL|CANCEL|EXPIRED|DECLINED|BREAK/.test(s)) {
    return 'negative';
  }
  if (/PENDING|WAIT|REVIEW|HOLD|WARN|WARNING|MEDIUM|LATE|IN_PROGRESS|PROCESSING|QUEUED|DUE|WATCH|CHIP_CAPTURED/.test(s)) {
    return 'warning';
  }
  if (/NEW|OPEN|INFO|LOW|DRAFT|INFO/.test(s)) {
    return 'info';
  }
  return 'neutral';
}

type StatusBadgeProps = {
  status?: string | null;
  /** Nhãn hiển thị — mặc định dùng nguyên văn trạng thái */
  label?: ReactNode;
  tone?: StatusTone;
  className?: string;
  icon?: ReactNode;
  title?: string;
};

export function StatusBadge({ status, label, tone, className, icon, title }: StatusBadgeProps) {
  const resolved = tone ?? statusTone(status);
  return (
    <Badge variant="secondary" title={title} className={cn('border-none', TONE_CLASSES[resolved], className)}>
      {icon}
      {label ?? status}
    </Badge>
  );
}
