import React, { useCallback, useEffect, useMemo, useState } from 'react';
import { CreditCard, Lock, RefreshCw, ShieldAlert, Unlock, CheckCircle2, ShieldCheck } from 'lucide-react';
import { AdminCardRecord, LoggedInStaff } from '../types';
import { ApiService } from '../api';
import { formatCurrency } from '../utils';
import { Alert, AlertDescription } from '@/components/ui/alert';
import { Button } from '@/components/ui/button';
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from '@/components/ui/select';
import { Skeleton } from '@/components/ui/skeleton';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from '@/components/ui/table';
import { SectionCard } from '@/components/shared/SectionCard';
import { StatCard, StatCardTone } from '@/components/shared/StatCard';
import { StatusBadge } from '@/components/shared/StatusBadge';
import { EmptyState, ErrorAlert, SearchInput, Spinner } from '@/components/shared/form';

interface CardManagementProps {
  currentStaff: LoggedInStaff;
}

export function CardManagement({ currentStaff }: CardManagementProps) {
  const [cards, setCards] = useState<AdminCardRecord[]>([]);
  const [loading, setLoading] = useState(false);
  const [query, setQuery] = useState('');
  const [statusFilter, setStatusFilter] = useState('ALL');
  const [busyId, setBusyId] = useState<string | null>(null);
  const [notice, setNotice] = useState<{ type: 'success' | 'error'; text: string } | null>(null);

  const loadCards = useCallback(async () => {
    setLoading(true);
    const res = await ApiService.fetchAdminCards(currentStaff);
    setLoading(false);
    if (res.success) {
      setCards(res.data);
    } else {
      setNotice({ type: 'error', text: res.message || 'Không tải được danh sách thẻ từ card-service' });
    }
  }, [currentStaff]);

  useEffect(() => {
    loadCards();
  }, [loadCards]);

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase();
    return cards.filter((c) => {
      if (statusFilter !== 'ALL' && c.status !== statusFilter) return false;
      if (!q) return true;
      return (
        c.maskedNumber.toLowerCase().includes(q) ||
        c.holder.toLowerCase().includes(q) ||
        (c.userId || '').toLowerCase().includes(q) ||
        c.scheme.toLowerCase().includes(q) ||
        c.title.toLowerCase().includes(q)
      );
    });
  }, [cards, query, statusFilter]);

  const handleStatusChange = async (card: AdminCardRecord, status: 'ACTIVE' | 'LOCKED' | 'BLOCKED') => {
    setBusyId(card.id);
    setNotice(null);
    const res = await ApiService.updateAdminCardStatus(currentStaff, card.id, status);
    setBusyId(null);
    if (res.success && res.data) {
      setCards((prev) => prev.map((c) => (c.id === card.id ? res.data! : c)));
      setNotice({ type: 'success', text: `Đã cập nhật trạng thái thẻ ${card.maskedNumber} sang ${res.data.status}.` });
    } else {
      setNotice({ type: 'error', text: res.message || 'Lỗi cập nhật trạng thái thẻ' });
    }
  };

  return (
    <SectionCard
      title="Quản lý thẻ & Switch ISO 8583 (card-service Go :8087)"
      description="Giám sát toàn bộ thẻ VISA / NAPAS / Virtual của khách hàng và khóa khẩn cấp theo chuẩn vận hành"
      icon={<CreditCard />}
      actions={
        <Button type="button" variant="outline" size="sm" onClick={loadCards} disabled={loading}>
          <RefreshCw className={loading ? 'animate-spin' : ''} />
          Làm mới
        </Button>
      }
    >
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
        <StatCard label="Tổng số thẻ" value={cards.length} icon={<CreditCard />} />
        <StatCardTone
          label="Đang hoạt động (ACTIVE)"
          value={cards.filter((c) => c.status === 'ACTIVE').length}
          tone="positive"
          icon={<ShieldCheck />}
        />
        <StatCardTone
          label="Đang khóa / Chặn"
          value={cards.filter((c) => c.status !== 'ACTIVE').length}
          tone="warning"
          icon={<Lock />}
        />
      </div>

      <div className="flex flex-col gap-3 sm:flex-row">
        <SearchInput
          value={query}
          onChange={setQuery}
          placeholder="Tìm theo tên chủ thẻ, 4 số cuối, userId, VISA/NAPAS..."
          className="flex-1"
        />
        <Select value={statusFilter} onValueChange={setStatusFilter}>
          <SelectTrigger className="w-full sm:w-48">
            <SelectValue />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="ALL">Tất cả trạng thái</SelectItem>
            <SelectItem value="ACTIVE">ACTIVE</SelectItem>
            <SelectItem value="LOCKED">LOCKED</SelectItem>
            <SelectItem value="BLOCKED">BLOCKED</SelectItem>
          </SelectContent>
        </Select>
      </div>

      {notice ? (
        notice.type === 'error' ? (
          <ErrorAlert>{notice.text}</ErrorAlert>
        ) : (
          <Alert>
            <CheckCircle2 className="text-emerald-600 dark:text-emerald-400" />
            <AlertDescription>{notice.text}</AlertDescription>
          </Alert>
        )
      ) : null}

      <Table>
        <TableHeader>
          <TableRow>
            <TableHead>Số thẻ / Loại</TableHead>
            <TableHead>Chủ thẻ / User ID</TableHead>
            <TableHead className="text-right">Hạn mức / Khả dụng</TableHead>
            <TableHead>Kênh thanh toán</TableHead>
            <TableHead>Trạng thái</TableHead>
            <TableHead className="text-right">Thao tác</TableHead>
          </TableRow>
        </TableHeader>
        <TableBody>
          {loading && cards.length === 0 ? (
            Array.from({ length: 4 }).map((_, i) => (
              <TableRow key={i}>
                <TableCell colSpan={6}>
                  <Skeleton className="h-8 w-full" />
                </TableCell>
              </TableRow>
            ))
          ) : filtered.length === 0 ? (
            <TableRow>
              <TableCell colSpan={6}>
                <EmptyState icon={<CreditCard />} message="Không có thẻ nào khớp bộ lọc." />
              </TableCell>
            </TableRow>
          ) : (
            filtered.map((c) => (
              <TableRow key={c.id}>
                <TableCell>
                  <div className="font-mono font-semibold">{c.maskedNumber}</div>
                  <div className="text-muted-foreground text-xs">
                    {c.scheme} • {c.type.toUpperCase()} • {c.expiry}
                  </div>
                </TableCell>
                <TableCell>
                  <div className="font-medium">{c.holder}</div>
                  <div className="font-mono text-muted-foreground text-xs">{c.userId || c.id.slice(0, 12)}</div>
                </TableCell>
                <TableCell className="text-right">
                  <div className="font-mono font-semibold tabular-nums">{formatCurrency(c.available)}</div>
                  <div className="font-mono text-muted-foreground text-xs tabular-nums">
                    / {formatCurrency(c.limit)}
                  </div>
                </TableCell>
                <TableCell>
                  <span className="font-mono text-muted-foreground text-xs">
                    {c.onlinePayment ? 'ECOM' : '—'} • {c.intlPayment ? 'INTL' : 'DOM'} •{' '}
                    {c.atmWithdraw ? 'ATM' : '—'} • {c.contactless ? 'NFC' : '—'}
                  </span>
                </TableCell>
                <TableCell>
                  <StatusBadge status={c.status} />
                </TableCell>
                <TableCell className="text-right">
                  <div className="inline-flex flex-wrap justify-end gap-1.5">
                    {c.status !== 'ACTIVE' ? (
                      <Button
                        type="button"
                        variant="outline"
                        size="xs"
                        disabled={busyId === c.id}
                        onClick={() => handleStatusChange(c, 'ACTIVE')}
                      >
                        {busyId === c.id ? <Spinner /> : <Unlock />}
                        Mở khóa
                      </Button>
                    ) : (
                      <Button
                        type="button"
                        variant="outline"
                        size="xs"
                        disabled={busyId === c.id}
                        onClick={() => handleStatusChange(c, 'LOCKED')}
                      >
                        {busyId === c.id ? <Spinner /> : <Lock />}
                        Khóa tạm
                      </Button>
                    )}
                    {c.status !== 'BLOCKED' ? (
                      <Button
                        type="button"
                        variant="destructive"
                        size="xs"
                        disabled={busyId === c.id}
                        onClick={() => handleStatusChange(c, 'BLOCKED')}
                      >
                        <ShieldAlert />
                        Chặn vĩnh viễn
                      </Button>
                    ) : null}
                  </div>
                </TableCell>
              </TableRow>
            ))
          )}
        </TableBody>
      </Table>
    </SectionCard>
  );
}
