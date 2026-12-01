import type { ReactNode } from 'react';
import { cn } from 'cn';
import { Delta, DeltaIcon, DeltaValue } from '@/components/shared/delta';
import {
  Card,
  CardContent,
  CardFooter,
  CardHeader,
  CardTitle,
} from '@/components/ui/card';

type StatCardProps = {
  label: string;
  value: ReactNode;
  /** % thay đổi so kỳ trước — ẩn khi không truyền */
  delta?: number;
  deltaHint?: ReactNode;
  /** Dòng chú thích dưới giá trị (dùng thay cho delta) */
  hint?: ReactNode;
  icon?: ReactNode;
  className?: string;
};

/** Thẻ chỉ số theo mẫu stats.tsx của dashboard template */
export function StatCard({ label, value, delta, deltaHint, hint, icon, className }: StatCardProps) {
  return (
    <Card size="sm" className={className}>
      <CardHeader>
        <CardTitle className="flex items-center justify-between gap-2 font-normal text-muted-foreground text-xs">
          <span>{label}</span>
          {icon && <span className="[&_svg]:size-4 [&_svg]:text-muted-foreground">{icon}</span>}
        </CardTitle>
      </CardHeader>
      <CardContent>
        <p className="font-semibold text-2xl tracking-tight tabular-nums">{value}</p>
      </CardContent>
      {typeof delta === 'number' || hint ? (
        <CardFooter className="gap-1.5 text-xs">
          {typeof delta === 'number' ? (
            <Delta value={delta} variant="default">
              <DeltaIcon />
              <DeltaValue />
            </Delta>
          ) : null}
          {deltaHint ? <span className="text-muted-foreground">{deltaHint}</span> : null}
          {hint ? <span className="text-muted-foreground">{hint}</span> : null}
        </CardFooter>
      ) : null}
    </Card>
  );
}

type StatCardToneProps = StatCardProps & {
  /** Tông nhấn cho giá trị (thay cho delta khi không có số so sánh) */
  tone?: 'positive' | 'negative' | 'warning' | 'default';
};

export function StatCardTone({ tone = 'default', value, className, ...rest }: StatCardToneProps) {
  return (
    <StatCard
      {...rest}
      className={className}
      value={
        <span
          className={cn(
            tone === 'positive' && 'text-emerald-600 dark:text-emerald-400',
            tone === 'negative' && 'text-rose-600 dark:text-rose-400',
            tone === 'warning' && 'text-amber-600 dark:text-amber-400'
          )}
        >
          {value}
        </span>
      }
    />
  );
}
