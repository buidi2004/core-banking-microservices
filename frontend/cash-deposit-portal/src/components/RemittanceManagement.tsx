import React, { useCallback, useEffect, useState } from 'react';
import {
  CheckCircle2,
  Clock,
  Coins,
  Eye,
  Globe,
  RefreshCw,
  RotateCcw,
  Send,
  ShieldAlert,
} from 'lucide-react';
import {
  FxQuoteResult,
  FxRate,
  LoggedInStaff,
  SwiftTransfer,
  SwiftTransferStatus,
} from '../types';
import { ApiService } from '../api';
import { formatCurrency, formatDateVi } from '../utils';
import { Alert, AlertDescription } from '@/components/ui/alert';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from '@/components/ui/dialog';
import { Input } from '@/components/ui/input';
import { Skeleton } from '@/components/ui/skeleton';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from '@/components/ui/table';
import { Tabs, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { SectionCard } from '@/components/shared/SectionCard';
import { StatCard, StatCardTone } from '@/components/shared/StatCard';
import { StatusBadge, StatusTone } from '@/components/shared/StatusBadge';
import { EmptyState, ErrorAlert, Field, SearchInput, Spinner } from '@/components/shared/form';

interface RemittanceManagementProps {
  currentStaff: LoggedInStaff;
}

const STATUS_META: Record<SwiftTransferStatus, { label: string; tone: StatusTone }> = {
  DEBITED: { label: 'ĐÃ TRỪ TIỀN VND', tone: 'info' },
  COMPLIANCE_HOLD: { label: 'CHỜ DUYỆT AML', tone: 'warning' },
  TRANSMITTED: { label: 'ĐÃ PHÁT ĐIỆN MT103', tone: 'info' },
  SETTLED: { label: 'ĐÃ TẤT TOÁN', tone: 'success' },
  REVERSED: { label: 'ĐÃ HOÀN TIỀN', tone: 'negative' },
};

const ACTIONABLE_STATUSES: SwiftTransferStatus[] = [
  'DEBITED',
  'COMPLIANCE_HOLD',
  'TRANSMITTED',
];

export function RemittanceManagement({ currentStaff }: RemittanceManagementProps) {
  const [rates, setRates] = useState<FxRate[]>([]);
  const [transfers, setTransfers] = useState<SwiftTransfer[]>([]);
  const [loading, setLoading] = useState(false);
  const [statusFilter, setStatusFilter] = useState<'ALL' | SwiftTransferStatus>('ALL');
  const [searchTerm, setSearchTerm] = useState('');
  const [notice, setNotice] = useState<{ ok: boolean; text: string } | null>(null);
  const [actionTarget, setActionTarget] = useState<{
    transfer: SwiftTransfer;
    kind: 'settle' | 'reject';
  } | null>(null);
  const [reason, setReason] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [quoteCurrency, setQuoteCurrency] = useState('USD');
  const [quoteForeignAmt, setQuoteForeignAmt] = useState('1000');
  const [quoteResult, setQuoteResult] = useState<FxQuoteResult | null>(null);
  const [quoteLoading, setQuoteLoading] = useState(false);
  const [swiftDetail, setSwiftDetail] = useState<SwiftTransfer | null>(null);

  const isManager = currentStaff.role === 'MANAGER';

  const loadData = useCallback(async () => {
    setLoading(true);
    try {
      const [fxRows, txRes] = await Promise.all([
        ApiService.fetchFxRates(),
        ApiService.fetchAdminSwiftTransfers(
          currentStaff,
          statusFilter === 'ALL' ? undefined : statusFilter
        ),
      ]);
      setRates(fxRows);
      if (txRes.success) {
        setTransfers(txRes.data);
      } else if (txRes.message) {
        setNotice({ ok: false, text: txRes.message });
      }
    } finally {
      setLoading(false);
    }
  }, [currentStaff, statusFilter]);

  useEffect(() => {
    void loadData();
  }, [loadData]);

  const handleActionSubmit = async () => {
    if (!actionTarget) return;
    setSubmitting(true);
    try {
      const note =
        reason.trim() ||
        (actionTarget.kind === 'settle'
          ? 'Xác nhận tất toán điện SWIFT MT103'
          : 'Từ chối điện SWIFT và hoàn tiền về ví khách hàng');
      const res =
        actionTarget.kind === 'settle'
          ? await ApiService.settleSwiftTransfer(currentStaff, actionTarget.transfer.id, note)
          : await ApiService.rejectSwiftTransfer(currentStaff, actionTarget.transfer.id, note);
      if (res.success) {
        setNotice({
          ok: true,
          text:
            actionTarget.kind === 'settle'
              ? `Đã tất toán điện ${actionTarget.transfer.mt103Ref}.`
              : `Đã từ chối điện ${actionTarget.transfer.mt103Ref} và hoàn tiền VND về ví khách hàng.`,
        });
        setActionTarget(null);
        setReason('');
        await loadData();
      } else {
        setNotice({ ok: false, text: res.message || 'Thao tác thất bại.' });
      }
    } finally {
      setSubmitting(false);
    }
  };

  const handleRequestQuote = async (e: React.FormEvent) => {
    e.preventDefault();
    if (typeof ApiService.createFxQuote !== 'function') return;
    const amt = Number(quoteForeignAmt);
    if (!Number.isFinite(amt) || amt <= 0) return;
    setQuoteLoading(true);
    try {
      const res = await ApiService.createFxQuote(currentStaff, quoteCurrency, amt);
      if (res.success && res.data) {
        setQuoteResult(res.data);
      } else {
        setNotice({ ok: false, text: res.message || 'Không tạo được báo giá FX' });
      }
    } finally {
      setQuoteLoading(false);
    }
  };

  const handleInspectSwift = async (id: string) => {
    if (typeof ApiService.fetchSwiftTransferDetail !== 'function') return;
    const res = await ApiService.fetchSwiftTransferDetail(currentStaff, id);
    if (res.success && res.data) {
      setSwiftDetail(res.data);
    } else {
      setNotice({ ok: false, text: res.message || 'Không tải được chi tiết điện SWIFT' });
    }
  };

  const holdCount = transfers.filter((t) => t.status === 'COMPLIANCE_HOLD').length;
  const transmittedCount = transfers.filter((t) => t.status === 'TRANSMITTED' || t.status === 'DEBITED').length;
  const settledCount = transfers.filter((t) => t.status === 'SETTLED').length;

  const filtered = transfers.filter((t) => {
    const q = searchTerm.toLowerCase().trim();
    if (!q) return true;
    return (
      t.mt103Ref.toLowerCase().includes(q) ||
      t.beneficiaryName.toLowerCase().includes(q) ||
      t.swiftCode.toLowerCase().includes(q) ||
      t.currency.toLowerCase().includes(q) ||
      t.userId.toLowerCase().includes(q)
    );
  });

  return (
    <SectionCard
      title="Chuyển tiền quốc tế SWIFT & Ngoại tệ (CockroachDB)"
      description="Theo dõi tỷ giá liên ngân hàng, điện MT103 (fx-remittance-service :8094), rà soát Compliance Hold và tất toán / hoàn tiền tự động"
      icon={<Globe />}
      actions={
        <Button type="button" variant="outline" size="sm" onClick={() => void loadData()} disabled={loading}>
          <RefreshCw className={loading ? 'animate-spin' : ''} />
          Làm mới
        </Button>
      }
    >
      {notice ? (
        notice.ok ? (
          <Alert>
            <CheckCircle2 className="text-emerald-600 dark:text-emerald-400" />
            <AlertDescription>{notice.text}</AlertDescription>
          </Alert>
        ) : (
          <ErrorAlert>{notice.text}</ErrorAlert>
        )
      ) : null}

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
        <StatCard label="Tổng lệnh SWIFT" value={transfers.length} hint="Lưu trữ CockroachDB" icon={<Send />} />
        <StatCardTone
          label="Chờ duyệt AML"
          value={holdCount}
          tone={holdCount > 0 ? 'warning' : 'positive'}
          hint="COMPLIANCE_HOLD"
          icon={<ShieldAlert />}
        />
        <StatCard label="Đang truyền MT103" value={transmittedCount} hint="DEBITED / TRANSMITTED" icon={<Clock />} />
        <StatCardTone label="Đã tất toán" value={settledCount} tone="positive" hint="Ghi có ngân hàng đích" icon={<CheckCircle2 />} />
      </div>

      {rates.length > 0 ? (
        <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-4 lg:grid-cols-7">
          {rates.map((r) => (
            <div key={r.currency} className="rounded-lg border bg-muted/30 p-2.5 text-xs">
              <div className="flex items-center justify-between font-semibold">
                <span>{r.currency}</span>
                <span className="font-mono text-[10px] text-muted-foreground">{r.defaultSwift}</span>
              </div>
              <div className="mt-1 font-mono text-sm font-bold text-foreground">
                {formatCurrency(Number(r.sellRateVnd || 0))}
              </div>
              <div className="truncate text-[11px] text-muted-foreground">{r.countryName}</div>
            </div>
          ))}
        </div>
      ) : null}

      {typeof ApiService.createFxQuote === 'function' ? (
        <form onSubmit={handleRequestQuote} className="flex flex-wrap items-center gap-2 rounded-lg border bg-muted/20 p-3 text-xs">
          <div className="flex items-center gap-1.5 font-semibold text-muted-foreground">
            <Coins className="size-4 text-primary" />
            Báo giá FX (60s lock):
          </div>
          <Input
            value={quoteCurrency}
            onChange={(e) => setQuoteCurrency(e.target.value.toUpperCase())}
            placeholder="USD"
            className="h-8 w-20 font-mono"
          />
          <Input
            type="number"
            value={quoteForeignAmt}
            onChange={(e) => setQuoteForeignAmt(e.target.value)}
            placeholder="Số ngoại tệ"
            className="h-8 w-32 font-mono"
          />
          <Button type="submit" variant="outline" size="xs" disabled={quoteLoading}>
            {quoteLoading ? 'Đang báo giá...' : 'Khóa tỷ giá FX'}
          </Button>
          {quoteResult ? (
            <span className="font-mono text-emerald-700 dark:text-emerald-300">
              {quoteResult.foreignAmount} {quoteResult.currency} = {formatCurrency(quoteResult.totalVnd)} (phí {formatCurrency(quoteResult.feeVnd)})
            </span>
          ) : null}
        </form>
      ) : null}

      <div className="flex flex-col gap-3 lg:flex-row lg:items-center">
        <SearchInput
          value={searchTerm}
          onChange={setSearchTerm}
          placeholder="Tìm theo mã MT103, người thụ hưởng, mã SWIFT/BIC hoặc ngoại tệ..."
          className="flex-1"
        />
        <Tabs value={statusFilter} onValueChange={(v) => setStatusFilter(v as typeof statusFilter)}>
          <TabsList className="flex-wrap">
            {(['ALL', 'COMPLIANCE_HOLD', 'DEBITED', 'TRANSMITTED', 'SETTLED', 'REVERSED'] as const).map((tab) => (
              <TabsTrigger key={tab} value={tab}>
                {tab === 'ALL' ? 'Tất cả' : STATUS_META[tab].label}
              </TabsTrigger>
            ))}
          </TabsList>
        </Tabs>
      </div>

      {loading && transfers.length === 0 ? (
        <div className="flex flex-col gap-2">
          {Array.from({ length: 4 }).map((_, i) => (
            <Skeleton key={i} className="h-12 w-full" />
          ))}
        </div>
      ) : filtered.length === 0 ? (
        <EmptyState icon={<Globe />} message="Chưa có lệnh chuyển tiền quốc tế SWIFT nào" />
      ) : (
        <Table>
          <TableHeader>
            <TableRow>
              <TableHead>Mã MT103 / Ngày</TableHead>
              <TableHead>Thụ hưởng / SWIFT</TableHead>
              <TableHead>Ngoại tệ</TableHead>
              <TableHead className="text-right">Tổng VND (gồm phí)</TableHead>
              <TableHead className="text-center">Sàng lọc AML</TableHead>
              <TableHead className="text-center">Trạng thái</TableHead>
              <TableHead className="text-right">Thao tác</TableHead>
            </TableRow>
          </TableHeader>
          <TableBody>
            {filtered.map((item) => {
              const meta = STATUS_META[item.status] || { label: item.status, tone: 'neutral' as StatusTone };
              const canManage = isManager && ACTIONABLE_STATUSES.includes(item.status);
              return (
                <TableRow key={item.id}>
                  <TableCell className="text-xs">
                    <div className="font-mono font-semibold">{item.mt103Ref}</div>
                    <div className="text-[11px] text-muted-foreground">{formatDateVi(item.createdAt)}</div>
                  </TableCell>
                  <TableCell className="text-xs">
                    <div className="font-semibold">{item.beneficiaryName}</div>
                    <div className="font-mono text-[11px] text-muted-foreground">
                      {item.swiftCode} • {item.countryCode} • {item.beneficiaryAccount}
                    </div>
                  </TableCell>
                  <TableCell className="font-mono text-xs font-semibold">
                    {item.foreignAmount} {item.currency}
                  </TableCell>
                  <TableCell className="text-right font-mono text-xs font-bold">
                    {formatCurrency(item.totalVnd)}
                  </TableCell>
                  <TableCell className="text-center">
                    <Badge
                      variant={item.amlScreeningStatus === 'CLEAR' ? 'outline' : 'secondary'}
                      className="font-mono text-[11px]"
                    >
                      {item.amlScreeningStatus}
                    </Badge>
                  </TableCell>
                  <TableCell className="text-center">
                    <StatusBadge tone={meta.tone} label={meta.label} />
                  </TableCell>
                  <TableCell className="text-right">
                    <div className="inline-flex flex-wrap justify-end gap-1.5">
                      {typeof ApiService.fetchSwiftTransferDetail === 'function' ? (
                        <Button
                          type="button"
                          variant="outline"
                          size="xs"
                          onClick={() => void handleInspectSwift(item.id)}
                        >
                          <Eye />
                          Chi tiết
                        </Button>
                      ) : null}
                      {canManage ? (
                        <>
                          <Button
                            type="button"
                            variant="outline"
                            size="xs"
                            onClick={() => {
                              setActionTarget({ transfer: item, kind: 'settle' });
                              setReason('');
                            }}
                          >
                            <CheckCircle2 />
                            Tất toán
                          </Button>
                          <Button
                            type="button"
                            variant="destructive"
                            size="xs"
                            onClick={() => {
                              setActionTarget({ transfer: item, kind: 'reject' });
                              setReason('');
                            }}
                          >
                            <RotateCcw />
                            Từ chối & Hoàn tiền
                          </Button>
                        </>
                      ) : null}
                    </div>
                  </TableCell>
                </TableRow>
              );
            })}
          </TableBody>
        </Table>
      )}

      <Dialog open={Boolean(actionTarget)} onOpenChange={(open) => { if (!open) setActionTarget(null); }}>
        <DialogContent className="sm:max-w-md">
          <DialogHeader>
            <DialogTitle>
              {actionTarget?.kind === 'settle'
                ? 'Xác nhận tất toán điện SWIFT MT103'
                : 'Từ chối điện SWIFT & Hoàn tiền VND'}
            </DialogTitle>
            <DialogDescription>
              {actionTarget ? (
                <>
                  Điện <b className="font-mono">{actionTarget.transfer.mt103Ref}</b> —{' '}
                  <b>
                    {actionTarget.transfer.foreignAmount} {actionTarget.transfer.currency}
                  </b>{' '}
                  ({formatCurrency(actionTarget.transfer.totalVnd)})
                </>
              ) : null}
            </DialogDescription>
          </DialogHeader>
          <div className="flex flex-col gap-3">
            <Field label="Ghi chú / Lý do">
              <Input
                value={reason}
                onChange={(e) => setReason(e.target.value)}
                placeholder={
                  actionTarget?.kind === 'settle'
                    ? 'Ngân hàng đối tác xác nhận đã ghi có MT103'
                    : 'Lý do từ chối và tự động hoàn tiền về ví VND'
                }
              />
            </Field>
          </div>
          <DialogFooter>
            <Button type="button" variant="outline" onClick={() => setActionTarget(null)}>
              Hủy
            </Button>
            <Button
              type="button"
              variant={actionTarget?.kind === 'reject' ? 'destructive' : 'default'}
              onClick={() => void handleActionSubmit()}
              disabled={submitting}
            >
              {submitting ? <Spinner /> : null}
              {actionTarget?.kind === 'settle' ? 'Xác nhận tất toán' : 'Từ chối & Hoàn tiền'}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
      <Dialog open={Boolean(swiftDetail)} onOpenChange={(open) => { if (!open) setSwiftDetail(null); }}>
        <DialogContent className="sm:max-w-lg">
          <DialogHeader>
            <DialogTitle>Chi tiết Điện SWIFT {swiftDetail?.mt103Ref}</DialogTitle>
            <DialogDescription>Thông tin đầy đủ giao dịch chuyển tiền quốc tế trên CockroachDB</DialogDescription>
          </DialogHeader>
          {swiftDetail ? (
            <div className="grid grid-cols-1 gap-2 rounded-lg border bg-muted/30 p-3 text-xs sm:grid-cols-2">
              <div>User ID: <span className="font-mono">{swiftDetail.userId}</span></div>
              <div>Ngân hàng: <b>{swiftDetail.bankName}</b></div>
              <div>Thụ hưởng: <b>{swiftDetail.beneficiaryName}</b></div>
              <div>TK/IBAN: <span className="font-mono">{swiftDetail.beneficiaryAccount}</span></div>
              <div>Mục đích: <b>{swiftDetail.purpose}</b></div>
              <div>AML Screening: <b>{swiftDetail.amlScreeningStatus}</b></div>
              <div>Tổng VND: <b className="font-mono">{formatCurrency(swiftDetail.totalVnd)}</b></div>
              <div>Trạng thái: <b>{swiftDetail.status}</b></div>
              {swiftDetail.failureReason ? <div className="col-span-2 text-destructive">Lý do: {swiftDetail.failureReason}</div> : null}
            </div>
          ) : null}
          <DialogFooter>
            <Button type="button" variant="outline" onClick={() => setSwiftDetail(null)}>Đóng</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </SectionCard>
  );
}
