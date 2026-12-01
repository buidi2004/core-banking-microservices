import type { ReactNode } from 'react';
import { AlertCircleIcon, InboxIcon, Loader2Icon, SearchIcon } from 'lucide-react';
import { cn } from 'cn';
import { Alert, AlertDescription } from '@/components/ui/alert';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';

/** Cặp nhãn + ô nhập liệu, kèm gợi ý/lỗi bên dưới */
export function Field({
  label,
  htmlFor,
  hint,
  error,
  children,
  className,
}: {
  label: ReactNode;
  htmlFor?: string;
  hint?: ReactNode;
  error?: ReactNode;
  children: ReactNode;
  className?: string;
}) {
  return (
    <div className={cn('flex flex-col gap-2', className)}>
      <Label htmlFor={htmlFor}>{label}</Label>
      {children}
      {error ? (
        <p className="text-destructive text-xs" role="alert">
          {error}
        </p>
      ) : hint ? (
        <p className="text-muted-foreground text-xs">{hint}</p>
      ) : null}
    </div>
  );
}

/** Ô tìm kiếm có kính lúp, dùng chung cho các bảng dữ liệu */
export function SearchInput({
  value,
  onChange,
  placeholder = 'Tìm kiếm...',
  className,
}: {
  value: string;
  onChange: (value: string) => void;
  placeholder?: string;
  className?: string;
}) {
  return (
    <div className={cn('relative', className)}>
      <SearchIcon className="pointer-events-none absolute top-1/2 left-2.5 size-4 -translate-y-1/2 text-muted-foreground" />
      <Input
        type="search"
        className="pl-8"
        value={value}
        onChange={(e) => onChange(e.target.value)}
        placeholder={placeholder}
      />
    </div>
  );
}

/** Dòng trạng thái trống cho bảng / danh sách */
export function EmptyState({
  message = 'Không có dữ liệu',
  hint,
  className,
  icon,
}: {
  message?: ReactNode;
  hint?: ReactNode;
  className?: string;
  icon?: ReactNode;
}) {
  return (
    <div className={cn('flex flex-col items-center justify-center gap-1.5 py-10 text-center', className)}>
      <span className="text-muted-foreground [&_svg]:size-8 [&_svg]:stroke-[1.5]">
        {icon || <InboxIcon />}
      </span>
      <p className="text-sm font-medium">{message}</p>
      {hint ? <p className="text-muted-foreground text-xs">{hint}</p> : null}
    </div>
  );
}

/** Thông báo lỗi nghiệp vụ (thay cho alert() native) */
export function ErrorAlert({ children, className }: { children: ReactNode; className?: string }) {
  return (
    <Alert variant="destructive" className={className}>
      <AlertCircleIcon />
      <AlertDescription>{children}</AlertDescription>
    </Alert>
  );
}

/** Spinner nhỏ, dùng trong nút đang xử lý */
export function Spinner({ className }: { className?: string }) {
  return <Loader2Icon className={cn('animate-spin', className)} />;
}
