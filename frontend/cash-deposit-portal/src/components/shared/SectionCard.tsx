import type { ReactNode } from 'react';
import { cn } from 'cn';
import {
  Card,
  CardAction,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from '@/components/ui/card';

type SectionCardProps = {
  title: ReactNode;
  description?: ReactNode;
  icon?: ReactNode;
  /** Cụm nút/badge ở góc phải header */
  actions?: ReactNode;
  children?: ReactNode;
  className?: string;
  contentClassName?: string;
  size?: 'default' | 'sm';
};

/** Khối nội dung chuẩn của một trang: Card + header (icon, tiêu đề, hành động) */
export function SectionCard({
  title,
  description,
  icon,
  actions,
  children,
  className,
  contentClassName,
  size = 'default',
}: SectionCardProps) {
  return (
    <Card size={size} className={className}>
      <CardHeader>
        <CardTitle className="flex items-center gap-2 [&_svg]:size-4 [&_svg]:shrink-0 [&_svg]:text-muted-foreground">
          {icon}
          {title}
        </CardTitle>
        {description ? <CardDescription>{description}</CardDescription> : null}
        {actions ? <CardAction className="flex flex-wrap items-center justify-end gap-2">{actions}</CardAction> : null}
      </CardHeader>
      <CardContent className={cn('flex flex-col gap-4', contentClassName)}>{children}</CardContent>
    </Card>
  );
}
