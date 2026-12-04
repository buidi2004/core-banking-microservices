import React, { useState, useEffect } from 'react';
import { LoggedInStaff, LedgerAuditLog, AuditLogFilter } from '../types';
import { ApiService } from '../api';
import { formatDateVi } from '../utils';
import { ScrollText, RefreshCw, Filter, ShieldAlert } from 'lucide-react';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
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
import { SectionCard } from '@/components/shared/SectionCard';
import { PkiVerifyPanel } from '@/components/shared/PkiVerifyPanel';
import { EmptyState, Field, SearchInput } from '@/components/shared/form';

interface LedgerAuditLogManagementProps {
  currentStaff: LoggedInStaff;
}

export function LedgerAuditLogManagement({ currentStaff }: LedgerAuditLogManagementProps) {
  const [logs, setLogs] = useState<LedgerAuditLog[]>([]);
  const [loading, setLoading] = useState(false);
  const [searchTerm, setSearchTerm] = useState('');
  const [filters, setFilters] = useState<AuditLogFilter>({
    actorId: '',
    entityType: '',
    entityId: '',
    correlationId: '',
  });

  const isManager = currentStaff.role === 'MANAGER';

  const loadData = async () => {
    if (!isManager) return;
    setLoading(true);
    try {
      const data = await ApiService.fetchLedgerAuditLogs(currentStaff, filters);
      setLogs(data);
    } catch (e) {
      console.error(e);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    void loadData();
  }, []);

  const filteredLogs = logs.filter((item) => {
    const q = searchTerm.toLowerCase();
    if (q === '') return true;
    return (
      item.eventType.toLowerCase().includes(q) ||
      item.entityType.toLowerCase().includes(q) ||
      item.entityId.toLowerCase().includes(q) ||
      (item.performedBy || '').toLowerCase().includes(q) ||
      (item.correlationId || '').toLowerCase().includes(q) ||
      (item.description || '').toLowerCase().includes(q)
    );
  });

  const handleReset = () => {
    setFilters({ actorId: '', entityType: '', entityId: '', correlationId: '' });
  };

  if (!isManager) {
    return (
      <SectionCard title="Nhật ký kiểm toán sổ cái" icon={<ScrollText />}>
        <EmptyState
          icon={<ShieldAlert />}
          message="Chức năng dành cho Kiểm soát viên"
          hint="Nhật ký kiểm toán sổ cái chỉ dành cho vai trò Quản lý (ROLE_MANAGER) theo quy định kiểm soát nội bộ."
        />
      </SectionCard>
    );
  }

  return (
    <SectionCard
      title="Nhật ký kiểm toán sổ cái (Ledger Audit Trail)"
      description="Truy vết mọi thao tác ghi sổ, điều chỉnh bút toán và hành động của cán bộ — tối đa 500 bản ghi gần nhất"
      icon={<ScrollText />}
      actions={
        <Button type="button" variant="outline" size="sm" onClick={loadData} disabled={loading}>
          <RefreshCw className={loading ? 'animate-spin' : ''} />
          Làm mới
        </Button>
      }
    >
      {/* Bộ lọc truy vết */}
      <div className="rounded-lg border bg-muted/40 p-4">
        <div className="mb-3 flex items-center gap-1.5 font-semibold text-muted-foreground text-xs uppercase">
          <Filter className="size-3.5" />
          Truy vết chuyên sâu (ưu tiên: Correlation ID &rarr; Actor &rarr; Entity)
        </div>
        <div className="grid grid-cols-1 items-end gap-3 md:grid-cols-2 xl:grid-cols-[1.2fr_1.2fr_1fr_1fr_auto_auto]">
          <Field label="Correlation ID">
            <Input
              value={filters.correlationId}
              onChange={(e) => setFilters((f) => ({ ...f, correlationId: e.target.value }))}
              placeholder="Trace ID liên kết"
              className="font-mono text-xs"
            />
          </Field>
          <Field label="Actor ID (Cán bộ thực hiện)">
            <Input
              value={filters.actorId}
              onChange={(e) => setFilters((f) => ({ ...f, actorId: e.target.value }))}
              placeholder="userId / staffId"
              className="font-mono text-xs"
            />
          </Field>
          <Field label="Entity Type">
            <Input
              value={filters.entityType}
              onChange={(e) => setFilters((f) => ({ ...f, entityType: e.target.value }))}
              placeholder="VD: JOURNAL_ENTRY"
              className="font-mono text-xs"
            />
          </Field>
          <Field label="Entity ID">
            <Input
              value={filters.entityId}
              onChange={(e) => setFilters((f) => ({ ...f, entityId: e.target.value }))}
              placeholder="ID của đối tượng"
              className="font-mono text-xs"
            />
          </Field>
          <Button type="button" onClick={loadData} disabled={loading}>
            Truy vấn
          </Button>
          <Button type="button" variant="outline" onClick={handleReset}>
            Xóa lọc
          </Button>
        </div>
      </div>

      <SearchInput
        value={searchTerm}
        onChange={setSearchTerm}
        placeholder="Tìm nhanh trong kết quả: eventType, entityId, cán bộ, mô tả..."
      />

      {loading && logs.length === 0 ? (
        <div className="flex flex-col gap-2">
          {Array.from({ length: 4 }).map((_, i) => (
            <Skeleton key={i} className="h-10 w-full" />
          ))}
        </div>
      ) : filteredLogs.length === 0 ? (
        <EmptyState icon={<ScrollText />} message="Không có bản ghi kiểm toán nào khớp" />
      ) : (
        <Table className="text-xs">
          <TableHeader>
            <TableRow>
              <TableHead>Thời điểm</TableHead>
              <TableHead>Event Type</TableHead>
              <TableHead>Đối tượng</TableHead>
              <TableHead>Cán bộ</TableHead>
              <TableHead>Dịch vụ</TableHead>
              <TableHead>Correlation</TableHead>
              <TableHead>Mô tả</TableHead>
            </TableRow>
          </TableHeader>
          <TableBody>
            {filteredLogs.map((item) => (
              <TableRow key={item.id}>
                <TableCell className="whitespace-nowrap text-muted-foreground">
                  {item.performedAt ? formatDateVi(item.performedAt) : '—'}
                </TableCell>
                <TableCell className="whitespace-nowrap">
                  <Badge variant="secondary" className="font-mono text-[11px]">
                    {item.eventType}
                  </Badge>
                </TableCell>
                <TableCell>
                  <div className="font-mono font-semibold">{item.entityType}</div>
                  <div className="max-w-[120px] truncate font-mono text-muted-foreground" title={item.entityId}>
                    {item.entityId}
                  </div>
                </TableCell>
                <TableCell>
                  <div className="max-w-[110px] truncate font-mono" title={item.performedBy || 'hệ thống'}>
                    {item.performedBy || 'hệ thống'}
                  </div>
                  {item.actorRole ? (
                    <div className="text-muted-foreground text-[11px]">{item.actorRole}</div>
                  ) : null}
                </TableCell>
                <TableCell className="whitespace-nowrap text-muted-foreground">
                  <div>{item.serviceName}</div>
                  {item.branchId ? <div className="text-[11px]">{item.branchId}</div> : null}
                </TableCell>
                <TableCell>
                  <div className="max-w-[100px] truncate font-mono text-muted-foreground" title={item.correlationId || ''}>
                    {item.correlationId || '—'}
                  </div>
                </TableCell>
                <TableCell className="min-w-[180px] max-w-[260px] break-words">
                  {item.description || '—'}
                </TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
      )}

      <p className="text-muted-foreground text-xs">
        Hiển thị {filteredLogs.length} / {logs.length} bản ghi (giới hạn 500 bản ghi gần nhất mỗi truy vấn từ ledger-service).
      </p>

      <PkiVerifyPanel currentStaff={currentStaff} />
    </SectionCard>
  );
}
