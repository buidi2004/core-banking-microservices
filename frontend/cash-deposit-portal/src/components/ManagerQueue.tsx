import React from 'react';
import { CashDeposit } from '../types';
import { formatCurrency } from '../utils';
import { ShieldAlert, Check, X, Inbox } from 'lucide-react';
import { Button } from '@/components/ui/button';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from '@/components/ui/table';
import { SectionCard } from '@/components/shared/SectionCard';
import { StatusBadge } from '@/components/shared/StatusBadge';
import { EmptyState } from '@/components/shared/form';

interface ManagerQueueProps {
  deposits: CashDeposit[];
  currentUserId: string;
  onApprove: (id: string) => void;
  onReject: (id: string) => void;
}

export function ManagerQueue({ deposits, currentUserId, onApprove, onReject }: ManagerQueueProps) {
  return (
    <SectionCard
      title="Hàng đợi phê duyệt của Kiểm soát viên"
      description="Quy chuẩn Maker-Checker — lệnh vượt hạn mức tự duyệt chờ Checker xử lý"
      icon={<ShieldAlert />}
      actions={
        <StatusBadge
          tone={deposits.length > 0 ? 'warning' : 'neutral'}
          label={`${deposits.length} đang chờ duyệt`}
        />
      }
    >
      <Table>
        <TableHeader>
          <TableRow>
            <TableHead>Mã lệnh</TableHead>
            <TableHead>Khách hàng</TableHead>
            <TableHead className="text-right">Số tiền nạp</TableHead>
            <TableHead>Giao dịch viên</TableHead>
            <TableHead className="text-right">Quyết định</TableHead>
          </TableRow>
        </TableHeader>
        <TableBody>
          {deposits.length === 0 ? (
            <TableRow>
              <TableCell colSpan={5}>
                <EmptyState
                  icon={<Check />}
                  message="Không có lệnh nào chờ phê duyệt"
                  hint="Hiện tại không có lệnh nạp tiền nào vượt hạn mức cần duyệt"
                />
              </TableCell>
            </TableRow>
          ) : (
            deposits.map(d => {
              const isOwn = d.makerId === currentUserId;
              return (
                <TableRow key={d.id}>
                  <TableCell className="font-mono font-medium">{d.code}</TableCell>
                  <TableCell>
                    <div className="font-medium">{d.customerName}</div>
                    <div className="font-mono text-muted-foreground text-xs">
                      {d.citizenId ? `CCCD: ${d.citizenId}` : d.accountNumber}
                    </div>
                  </TableCell>
                  <TableCell className="text-right font-mono font-semibold tabular-nums">
                    {formatCurrency(d.amount)}
                  </TableCell>
                  <TableCell>
                    <div>{d.makerName}</div>
                    {isOwn && (
                      <div className="text-muted-foreground text-xs">(Lệnh do bạn lập)</div>
                    )}
                  </TableCell>
                  <TableCell>
                    <div className="flex justify-end gap-1.5">
                      {isOwn ? (
                        <StatusBadge
                          tone="warning"
                          label="Chờ Checker khác"
                          className="h-6"
                          title="Theo quy chuẩn Maker-Checker, bạn không được tự duyệt lệnh của chính mình"
                        />
                      ) : (
                        <Button size="sm" onClick={() => onApprove(d.id)}>
                          <Check />
                          Phê duyệt
                        </Button>
                      )}
                      <Button size="sm" variant="destructive" onClick={() => onReject(d.id)}>
                        <X />
                        Từ chối
                      </Button>
                    </div>
                  </TableCell>
                </TableRow>
              );
            })
          )}
        </TableBody>
      </Table>
    </SectionCard>
  );
}
