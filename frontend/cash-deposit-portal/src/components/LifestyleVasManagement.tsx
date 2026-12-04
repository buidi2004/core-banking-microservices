import React, { useCallback, useEffect, useState } from 'react';
import {
  CheckCircle2,
  Coins,
  Eye,
  Package,
  Plane,
  RefreshCw,
  RotateCcw,
} from 'lucide-react';
import {
  LoggedInStaff,
  VasOrder,
  VasOrderStatus,
  VasProduct,
  VasProvider,
} from '../types';
import { ApiService } from '../api';
import { formatCurrency, formatDateVi } from '../utils';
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
import { EmptyState, ErrorAlert, SearchInput } from '@/components/shared/form';

interface LifestyleVasManagementProps {
  currentStaff: LoggedInStaff;
}

const ORDER_STATUS_META: Record<VasOrderStatus, { label: string; tone: StatusTone }> = {
  PENDING: { label: 'CHỜ XỬ LÝ', tone: 'warning' },
  PROCESSING: { label: 'ĐANG GẠCH NỢ', tone: 'info' },
  FULFILLED: { label: 'HOÀN TẤT', tone: 'success' },
  FAILED: { label: 'THẤT BẠI', tone: 'negative' },
  REFUNDED: { label: 'ĐÃ HOÀN TIỀN', tone: 'negative' },
};

export function LifestyleVasManagement({ currentStaff }: LifestyleVasManagementProps) {
  const [providers, setProviders] = useState<VasProvider[]>([]);
  const [products, setProducts] = useState<VasProduct[]>([]);
  const [orders, setOrders] = useState<VasOrder[]>([]);
  const [loading, setLoading] = useState(false);
  const [categoryFilter, setCategoryFilter] = useState<'ALL' | 'FLIGHT' | 'INSURANCE' | 'TELCO_DATA' | 'TELCO_TOPUP'>('ALL');
  const [searchTerm, setSearchTerm] = useState('');
  const [errorMsg, setErrorMsg] = useState<string | null>(null);
  const [selectedOrder, setSelectedOrder] = useState<VasOrder | null>(null);

  const loadData = useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [provRows, prodRows, orderRes] = await Promise.all([
        ApiService.fetchVasProviders(),
        ApiService.fetchVasProducts(),
        ApiService.fetchAdminVasOrders(
          currentStaff,
          undefined,
          categoryFilter === 'ALL' ? undefined : categoryFilter
        ),
      ]);
      setProviders(provRows);
      setProducts(prodRows);
      if (orderRes.success) {
        setOrders(orderRes.data);
      } else if (orderRes.message) {
        setErrorMsg(orderRes.message);
      }
    } finally {
      setLoading(false);
    }
  }, [currentStaff, categoryFilter]);

  useEffect(() => {
    void loadData();
  }, [loadData]);

  const fulfilledCount = orders.filter((o) => o.status === 'FULFILLED').length;
  const refundedCount = orders.filter((o) => o.status === 'REFUNDED').length;
  const totalCommission = orders
    .filter((o) => o.status === 'FULFILLED')
    .reduce((sum, o) => sum + (o.commissionVnd || 0), 0);

  const filteredOrders = orders.filter((o) => {
    const q = searchTerm.toLowerCase().trim();
    if (!q) return true;
    return (
      o.orderCode.toLowerCase().includes(q) ||
      o.providerCode.toLowerCase().includes(q) ||
      o.productSku.toLowerCase().includes(q) ||
      o.userId.toLowerCase().includes(q)
    );
  });

  return (
    <SectionCard
      title="Dịch vụ đối tác VAS (PHP + MariaDB InnoDB :8096)"
      description="Giám sát đơn vé máy bay iMedia, BHXH/BHYT Quốc gia, gói Data/Topup, doanh thu hoa hồng và trạng thái hoàn tiền từ webhook đối tác"
      icon={<Plane />}
      actions={
        <Button type="button" variant="outline" size="sm" onClick={() => void loadData()} disabled={loading}>
          <RefreshCw className={loading ? 'animate-spin' : ''} />
          Làm mới
        </Button>
      }
    >
      {errorMsg ? <ErrorAlert>{errorMsg}</ErrorAlert> : null}

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
        <StatCard label="Tổng đơn VAS" value={orders.length} hint={`${products.length} SKU đang mở bán`} icon={<Package />} />
        <StatCardTone label="Đơn hoàn tất" value={fulfilledCount} tone="positive" hint="FULFILLED" icon={<CheckCircle2 />} />
        <StatCardTone
          label="Webhook hoàn tiền"
          value={refundedCount}
          tone={refundedCount > 0 ? 'warning' : 'positive'}
          hint="Tự động hoàn về ví VND"
          icon={<RotateCcw />}
        />
        <StatCard
          label="Hoa hồng đối tác"
          value={formatCurrency(totalCommission)}
          hint={`${providers.length} đối tác liên kết`}
          icon={<Coins />}
        />
      </div>

      {providers.length > 0 ? (
        <div className="grid grid-cols-1 gap-2.5 sm:grid-cols-2 lg:grid-cols-4">
          {providers.map((p) => (
            <div key={p.id} className="flex items-center justify-between rounded-lg border bg-muted/30 p-3 text-xs">
              <div className="min-w-0">
                <div className="truncate font-semibold">{p.name}</div>
                <div className="font-mono text-[11px] text-muted-foreground">{p.code} • {p.category}</div>
              </div>
              <Badge variant="outline" className="ml-2 shrink-0 font-mono text-[11px]">
                {(p.commissionBps / 100).toFixed(2)}%
              </Badge>
            </div>
          ))}
        </div>
      ) : null}

      <div className="flex flex-col gap-3 lg:flex-row lg:items-center">
        <SearchInput
          value={searchTerm}
          onChange={setSearchTerm}
          placeholder="Tìm theo mã đơn VAS, SKU, đối tác hoặc userId..."
          className="flex-1"
        />
        <Tabs value={categoryFilter} onValueChange={(v) => setCategoryFilter(v as typeof categoryFilter)}>
          <TabsList className="flex-wrap">
            <TabsTrigger value="ALL">Tất cả</TabsTrigger>
            <TabsTrigger value="FLIGHT">Vé máy bay</TabsTrigger>
            <TabsTrigger value="INSURANCE">BHXH / BHYT</TabsTrigger>
            <TabsTrigger value="TELCO_DATA">Data 4G/5G</TabsTrigger>
            <TabsTrigger value="TELCO_TOPUP">Nạp ĐT</TabsTrigger>
          </TabsList>
        </Tabs>
      </div>

      {loading && orders.length === 0 ? (
        <div className="flex flex-col gap-2">
          {Array.from({ length: 4 }).map((_, i) => (
            <Skeleton key={i} className="h-12 w-full" />
          ))}
        </div>
      ) : filteredOrders.length === 0 ? (
        <EmptyState icon={<Plane />} message="Chưa có đơn hàng dịch vụ tiện ích VAS nào" />
      ) : (
        <Table>
          <TableHeader>
            <TableRow>
              <TableHead>Mã đơn / Thời gian</TableHead>
              <TableHead>Đối tác & SKU</TableHead>
              <TableHead>Phân loại</TableHead>
              <TableHead className="text-right">Số tiền</TableHead>
              <TableHead className="text-right">Hoa hồng</TableHead>
              <TableHead className="text-center">Trạng thái</TableHead>
              <TableHead className="text-right">Chi tiết</TableHead>
            </TableRow>
          </TableHeader>
          <TableBody>
            {filteredOrders.map((o) => {
              const meta = ORDER_STATUS_META[o.status] || { label: o.status, tone: 'neutral' as StatusTone };
              return (
                <TableRow key={o.id}>
                  <TableCell className="text-xs">
                    <div className="font-mono font-semibold">{o.orderCode}</div>
                    <div className="text-[11px] text-muted-foreground">{formatDateVi(o.createdAt)}</div>
                  </TableCell>
                  <TableCell className="text-xs">
                    <div className="font-semibold">{o.productSku}</div>
                    <div className="font-mono text-[11px] text-muted-foreground">{o.providerCode}</div>
                  </TableCell>
                  <TableCell className="text-xs">
                    <Badge variant="outline" className="font-mono text-[11px]">
                      {o.category}
                    </Badge>
                  </TableCell>
                  <TableCell className="text-right font-mono text-xs font-bold">
                    {formatCurrency(o.amountVnd)}
                  </TableCell>
                  <TableCell className="text-right font-mono text-xs text-emerald-600 dark:text-emerald-400">
                    {formatCurrency(o.commissionVnd)}
                  </TableCell>
                  <TableCell className="text-center">
                    <StatusBadge tone={meta.tone} label={meta.label} />
                  </TableCell>
                  <TableCell className="text-right">
                    {typeof ApiService.fetchVasOrderDetail === 'function' ? (
                      <Button
                        type="button"
                        variant="outline"
                        size="xs"
                        onClick={async () => {
                          const res = await ApiService.fetchVasOrderDetail(currentStaff, o.id);
                          if (res.success && res.data) {
                            setSelectedOrder(res.data);
                          } else {
                            setErrorMsg(res.message || 'Không lấy được chi tiết đơn VAS');
                          }
                        }}
                      >
                        <Eye />
                        Chi tiết
                      </Button>
                    ) : '—'}
                  </TableCell>
                </TableRow>
              );
            })}
          </TableBody>
        </Table>
      )}

      <Dialog open={Boolean(selectedOrder)} onOpenChange={(open) => { if (!open) setSelectedOrder(null); }}>
        <DialogContent className="sm:max-w-lg">
          <DialogHeader>
            <DialogTitle>Chi tiết Đơn hàng VAS {selectedOrder?.orderCode}</DialogTitle>
            <DialogDescription>Dữ liệu đơn đối tác từ lifestyle-vas-service (MariaDB)</DialogDescription>
          </DialogHeader>
          {selectedOrder ? (
            <div className="grid grid-cols-1 gap-2 rounded-lg border bg-muted/30 p-3 text-xs sm:grid-cols-2">
              <div>User ID: <span className="font-mono">{selectedOrder.userId}</span></div>
              <div>Đối tác / SKU: <b className="font-mono">{selectedOrder.providerCode} / {selectedOrder.productSku}</b></div>
              <div>Số tiền: <b className="font-mono">{formatCurrency(selectedOrder.amountVnd)}</b></div>
              <div>Hoa hồng: <b className="font-mono">{formatCurrency(selectedOrder.commissionVnd)}</b></div>
              <div>Wallet TX: <span className="font-mono">{selectedOrder.walletTransactionId || '—'}</span></div>
              <div>Provider Ref: <span className="font-mono">{selectedOrder.providerRef || '—'}</span></div>
              {selectedOrder.refundTransactionId ? <div>Refund TX: <span className="font-mono">{selectedOrder.refundTransactionId}</span></div> : null}
              {selectedOrder.failureReason ? <div className="col-span-2 text-destructive">Lý do lỗi: {selectedOrder.failureReason}</div> : null}
            </div>
          ) : null}
          <DialogFooter>
            <Button type="button" variant="outline" onClick={() => setSelectedOrder(null)}>Đóng</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </SectionCard>
  );
}
