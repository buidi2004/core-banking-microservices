import React, { useState, useEffect } from 'react';
import { LoggedInStaff, AmlCase, AmlCaseStatus, AmlCaseEvent, CreateAmlCasePayload } from '../types';
import { ApiService } from '../api';
import { formatDateVi } from '../utils';
import {
  ShieldAlert,
  RefreshCw,
  Plus,
  History,
  Lock,
  Unlock,
  UserCheck,
  PlayCircle,
  FolderMinus,
  CheckCircle2,
  Clock,
  FolderOpen,
} from 'lucide-react';
import { Alert, AlertDescription } from '@/components/ui/alert';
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

interface AmlCaseManagementProps {
  currentStaff: LoggedInStaff;
  onRefresh?: () => void;
}

const STATUS_META: Record<AmlCaseStatus, { label: string; tone: StatusTone }> = {
  OPEN: { label: 'MỚI PHÁT HIỆN', tone: 'info' },
  ASSIGNED: { label: 'ĐÃ PHÂN CÔNG', tone: 'info' },
  INVESTIGATING: { label: 'ĐANG ĐIỀU TRA', tone: 'warning' },
  FROZEN: { label: 'VÍ BỊ ĐÓNG BĂNG', tone: 'negative' },
  RELEASED: { label: 'ĐÃ GỠ PHONG TỎA', tone: 'success' },
  CLOSED: { label: 'ĐÃ ĐÓNG', tone: 'neutral' },
};

// Bản đồ chuyển trạng thái khớp với AmlCaseService.allowedTransitions() phía backend
const ALLOWED_TRANSITIONS: Record<AmlCaseStatus, AmlCaseStatus[]> = {
  OPEN: ['INVESTIGATING', 'FROZEN'],
  ASSIGNED: ['INVESTIGATING', 'FROZEN'],
  INVESTIGATING: ['FROZEN', 'RELEASED', 'CLOSED'],
  FROZEN: ['RELEASED', 'CLOSED'],
  RELEASED: ['CLOSED'],
  CLOSED: [],
};

const ACTION_META: Partial<Record<AmlCaseStatus, { label: string; icon: React.ReactNode; danger?: boolean }>> = {
  INVESTIGATING: { label: 'Bắt đầu điều tra', icon: <PlayCircle /> },
  FROZEN: { label: 'Đóng băng ví', icon: <Lock />, danger: true },
  RELEASED: { label: 'Gỡ phong tỏa ví', icon: <Unlock /> },
  CLOSED: { label: 'Đóng hồ sơ', icon: <FolderMinus /> },
};

type ModalAction =
  | { kind: 'assign' }
  | { kind: 'status'; next: AmlCaseStatus }
  | { kind: 'events'; events: AmlCaseEvent[]; caseId: string };

export function AmlCaseManagement({ currentStaff, onRefresh }: AmlCaseManagementProps) {
  const [cases, setCases] = useState<AmlCase[]>([]);
  const [loading, setLoading] = useState(false);
  const [statusFilter, setStatusFilter] = useState<'ALL' | 'OVERDUE' | AmlCaseStatus>('ALL');
  const [searchTerm, setSearchTerm] = useState('');
  const [showCreate, setShowCreate] = useState(false);
  const [modal, setModal] = useState<ModalAction | null>(null);
  const [modalCase, setModalCase] = useState<AmlCase | null>(null);
  const [reason, setReason] = useState('');
  const [assigneeId, setAssigneeId] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [notice, setNotice] = useState<{ ok: boolean; text: string } | null>(null);
  const [createPayload, setCreatePayload] = useState<CreateAmlCasePayload>({
    transactionId: '',
    customerId: '',
    reason: '',
    slaHours: 24,
  });

  const isManager = currentStaff.role === 'MANAGER';

  const loadData = async () => {
    setLoading(true);
    try {
      const data =
        statusFilter === 'OVERDUE'
          ? await ApiService.fetchOverdueAmlCases(currentStaff)
          : await ApiService.fetchAmlCases(currentStaff, statusFilter === 'ALL' ? undefined : statusFilter);
      setCases(data);
    } catch (e) {
      console.error(e);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    if (isManager) void loadData();
  }, [statusFilter]);

  const openAction = (item: AmlCase, action: ModalAction) => {
    setModalCase(item);
    setModal(action);
    setReason('');
    setAssigneeId(item.assignedTo || '');
    setNotice(null);
  };

  const handleSubmit = async () => {
    if (!modalCase || !modal || modal.kind === 'events') return;
    if (!reason.trim()) {
      setNotice({ ok: false, text: 'Vui lòng nhập lý do (bắt buộc theo quy trình PCRT).' });
      return;
    }
    setSubmitting(true);
    try {
      const res =
        modal.kind === 'assign'
          ? await ApiService.assignAmlCase(currentStaff, modalCase.id, assigneeId.trim(), reason.trim())
          : await ApiService.updateAmlCaseStatus(currentStaff, modalCase.id, modal.next, reason.trim());
      if (res.success) {
        setNotice({
          ok: true,
          text:
            modal.kind === 'assign'
              ? 'Đã phân công điều tra viên.'
              : `Đã chuyển hồ sơ sang ${STATUS_META[modal.next as AmlCaseStatus]?.label || modal.next}.`,
        });
        setModal(null);
        await loadData();
        onRefresh?.();
      } else {
        setNotice({ ok: false, text: res.message || 'Thao tác không thành công.' });
      }
    } finally {
      setSubmitting(false);
    }
  };

  const handleViewEvents = async (item: AmlCase) => {
    const events = await ApiService.fetchAmlCaseEvents(currentStaff, item.id);
    openAction(item, { kind: 'events', events, caseId: item.id });
  };

  const handleCreate = async () => {
    if (!createPayload.transactionId.trim() || !createPayload.reason.trim()) {
      setNotice({ ok: false, text: 'Mã giao dịch và lý do mở hồ sơ là bắt buộc.' });
      return;
    }
    setSubmitting(true);
    try {
      const res = await ApiService.createAmlCase(currentStaff, {
        ...createPayload,
        transactionId: createPayload.transactionId.trim(),
        customerId: (createPayload.customerId || '').trim() || undefined,
        reason: createPayload.reason.trim(),
      });
      if (res.success) {
        setNotice({ ok: true, text: 'Đã mở hồ sơ AML mới.' });
        setShowCreate(false);
        setCreatePayload({ transactionId: '', customerId: '', reason: '', slaHours: 24 });
        await loadData();
      } else {
        setNotice({ ok: false, text: res.message || 'Không thể tạo hồ sơ AML.' });
      }
    } finally {
      setSubmitting(false);
    }
  };

  const filteredCases = cases.filter((item) => {
    const matchStatus =
      statusFilter === 'ALL' || statusFilter === 'OVERDUE' || item.status === statusFilter;
    const q = searchTerm.toLowerCase();
    const matchSearch =
      q === '' ||
      item.transactionId.toLowerCase().includes(q) ||
      (item.customerId || '').toLowerCase().includes(q) ||
      (item.assignedTo || '').toLowerCase().includes(q);
    return matchStatus && matchSearch;
  });

  const handleExportCsv = () => {
    const now = new Date().toISOString().split('T')[0];
    const headers =
      '\ufeffMã Hồ Sơ,Mã Giao Dịch,Mã Khách Hàng,Trạng Thái,Điều Tra Viên,Lý Do,Hạn SLA,Tạo Lúc,Cập Nhật\n';
    const rows = filteredCases
      .map(
        (c) =>
          `"${c.id}","${c.transactionId}","${c.customerId || ''}","${c.status}","${c.assignedTo || ''}","${(c.reason || '').replace(/"/g, '""')}","${c.slaDueAt || ''}","${c.createdAt || ''}","${c.updatedAt || ''}"`
      )
      .join('\n');
    const blob = new Blob([headers + rows], { type: 'text/csv;charset=utf-8;' });
    const url = window.URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `ho-so-aml-pcrt-${now}.csv`;
    document.body.appendChild(a);
    a.click();
    window.URL.revokeObjectURL(url);
    document.body.removeChild(a);
  };

  const openCount = cases.filter((c) => c.status !== 'CLOSED').length;
  const frozenCount = cases.filter((c) => c.status === 'FROZEN').length;
  const nowIso = Date.now();
  const overdueCount = cases.filter(
    (c) => c.status !== 'CLOSED' && c.slaDueAt && new Date(c.slaDueAt).getTime() < nowIso
  ).length;

  if (!isManager) {
    return (
      <SectionCard title="Quản lý hồ sơ AML — Phòng chống rửa tiền" icon={<ShieldAlert />}>
        <EmptyState
          icon={<ShieldAlert />}
          message="Chức năng dành cho Quản lý / Tuân thủ"
          hint="Quản lý hồ sơ AML (Luật PCRT 2022) chỉ dành cho Kiểm soát viên, Quản trị viên hoặc Cán bộ tuân thủ."
        />
      </SectionCard>
    );
  }

  return (
    <SectionCard
      title="Quản lý hồ sơ AML — Phòng chống rửa tiền (PCRT 2022)"
      description="Theo dõi hồ sơ nghi vấn, phân công điều tra, đóng băng/gỡ phong tỏa ví và kiểm soát hạn SLA xử lý"
      icon={<ShieldAlert />}
      actions={
        <>
          <Button type="button" variant="outline" size="sm" onClick={handleExportCsv}>
            <History />
            Xuất CSV
          </Button>
          <Button type="button" size="sm" onClick={() => setShowCreate((v) => !v)}>
            <Plus />
            Mở Hồ Sơ AML
          </Button>
          <Button type="button" variant="outline" size="sm" onClick={loadData} disabled={loading}>
            <RefreshCw className={loading ? 'animate-spin' : ''} />
            Làm mới
          </Button>
        </>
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

      {showCreate ? (
        <div className="rounded-lg border bg-muted/40 p-4">
          <div className="grid grid-cols-1 items-end gap-3 lg:grid-cols-[2fr_2fr_3fr_1fr_auto]">
            <Field label="Mã giao dịch nghi vấn *">
              <Input
                value={createPayload.transactionId}
                onChange={(e) => setCreatePayload((p) => ({ ...p, transactionId: e.target.value }))}
                placeholder="transactionId (UUID)"
                className="font-mono text-xs"
              />
            </Field>
            <Field label="Mã khách hàng">
              <Input
                value={createPayload.customerId}
                onChange={(e) => setCreatePayload((p) => ({ ...p, customerId: e.target.value }))}
                placeholder="userId (tùy chọn)"
                className="font-mono text-xs"
              />
            </Field>
            <Field label="Lý do nghi vấn *">
              <Input
                value={createPayload.reason}
                onChange={(e) => setCreatePayload((p) => ({ ...p, reason: e.target.value }))}
                placeholder="Ví dụ: Giao dịch bất thường vượt ngưỡng báo cáo"
              />
            </Field>
            <Field label="SLA (Giờ)">
              <Input
                type="number"
                min={1}
                max={720}
                value={createPayload.slaHours}
                onChange={(e) => setCreatePayload((p) => ({ ...p, slaHours: Number(e.target.value) || 24 }))}
                className="font-mono"
              />
            </Field>
            <Button type="button" onClick={handleCreate} disabled={submitting}>
              {submitting ? <Spinner /> : null}
              {submitting ? 'Đang lưu...' : 'Tạo hồ sơ'}
            </Button>
          </div>
        </div>
      ) : null}

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
        <StatCard label="Tổng hồ sơ" value={cases.length} hint="Toàn hệ thống" icon={<FolderOpen />} />
        <StatCardTone label="Đang xử lý" value={openCount} tone="warning" hint="Chưa đóng hồ sơ" icon={<Clock />} />
        <StatCardTone
          label="Ví bị đóng băng"
          value={frozenCount}
          tone="negative"
          hint="Phong tỏa chờ kết luận"
          icon={<Lock />}
        />
        <StatCardTone
          label="Quá hạn SLA"
          value={overdueCount}
          tone={overdueCount > 0 ? 'negative' : 'positive'}
          hint="Vượt hạn xử lý quy định"
          icon={<ShieldAlert />}
        />
      </div>

      <div className="flex flex-col gap-3 lg:flex-row lg:items-center">
        <SearchInput
          value={searchTerm}
          onChange={setSearchTerm}
          placeholder="Tìm theo mã giao dịch, mã khách hàng hoặc điều tra viên..."
          className="flex-1"
        />
        <Tabs value={statusFilter} onValueChange={(v) => setStatusFilter(v as typeof statusFilter)}>
          <TabsList className="flex-wrap">
            {(['ALL', 'OVERDUE', 'OPEN', 'INVESTIGATING', 'FROZEN', 'CLOSED'] as const).map((tab) => (
              <TabsTrigger key={tab} value={tab}>
                {tab === 'ALL' ? 'Tất cả' : tab === 'OVERDUE' ? 'Quá hạn SLA' : STATUS_META[tab].label}
              </TabsTrigger>
            ))}
          </TabsList>
        </Tabs>
      </div>

      {loading && cases.length === 0 ? (
        <div className="flex flex-col gap-2">
          {Array.from({ length: 4 }).map((_, i) => (
            <Skeleton key={i} className="h-12 w-full" />
          ))}
        </div>
      ) : filteredCases.length === 0 ? (
        <EmptyState icon={<ShieldAlert />} message="Không có hồ sơ AML nào" />
      ) : (
        <Table>
          <TableHeader>
            <TableRow>
              <TableHead>Mã giao dịch</TableHead>
              <TableHead>Khách hàng</TableHead>
              <TableHead>Lý do nghi vấn</TableHead>
              <TableHead>Điều tra viên</TableHead>
              <TableHead>Hạn SLA</TableHead>
              <TableHead className="text-center">Trạng thái</TableHead>
              <TableHead className="text-right">Thao tác</TableHead>
            </TableRow>
          </TableHeader>
          <TableBody>
            {filteredCases.map((item) => {
              const meta = STATUS_META[item.status] || STATUS_META.CLOSED;
              const overdue =
                item.status !== 'CLOSED' && item.slaDueAt && new Date(item.slaDueAt).getTime() < Date.now();
              const transitions = ALLOWED_TRANSITIONS[item.status] || [];
              return (
                <TableRow key={item.id}>
                  <TableCell className="font-mono font-semibold text-xs">
                    {item.transactionId.length > 18 ? `${item.transactionId.slice(0, 18)}…` : item.transactionId}
                  </TableCell>
                  <TableCell className="font-mono text-muted-foreground text-xs">
                    {item.customerId || '—'}
                  </TableCell>
                  <TableCell className="max-w-[260px] text-xs">
                    <div>{item.reason || '—'}</div>
                    {(item.sourceChannel || item.riskScore !== undefined) ? (
                      <div className="mt-1 flex flex-wrap gap-1 font-mono text-[10px] text-muted-foreground">
                        {item.sourceChannel ? <span className="rounded border px-1">{item.sourceChannel}</span> : null}
                        {item.riskScore !== undefined ? <span className="rounded border px-1">Risk: {item.riskScore}</span> : null}
                      </div>
                    ) : null}
                  </TableCell>
                  <TableCell className="text-xs">{item.assignedTo || '—'}</TableCell>
                  <TableCell className="text-xs">
                    {item.slaDueAt ? (
                      <span className={overdue ? 'font-semibold text-destructive' : 'text-muted-foreground'}>
                        {formatDateVi(item.slaDueAt)}
                        {overdue ? ' Quá hạn' : ''}
                      </span>
                    ) : (
                      '—'
                    )}
                  </TableCell>
                  <TableCell className="text-center">
                    <StatusBadge tone={meta.tone} label={meta.label} />
                  </TableCell>
                  <TableCell className="text-right">
                    <div className="inline-flex flex-wrap justify-end gap-1.5">
                      {(item.status === 'OPEN' || item.status === 'ASSIGNED') ? (
                        <Button
                          type="button"
                          variant="outline"
                          size="xs"
                          onClick={() => openAction(item, { kind: 'assign' })}
                        >
                          <UserCheck />
                          Phân công
                        </Button>
                      ) : null}
                      {transitions.map((next) => {
                        const actionMeta = ACTION_META[next];
                        if (!actionMeta) return null;
                        return (
                          <Button
                            key={next}
                            type="button"
                            variant={actionMeta.danger ? 'destructive' : 'outline'}
                            size="xs"
                            onClick={() => openAction(item, { kind: 'status', next })}
                          >
                            {actionMeta.icon}
                            {actionMeta.label}
                          </Button>
                        );
                      })}
                      <Button
                        type="button"
                        variant="outline"
                        size="xs"
                        onClick={() => void handleViewEvents(item)}
                      >
                        <History />
                        Lịch sử
                      </Button>
                    </div>
                  </TableCell>
                </TableRow>
              );
            })}
          </TableBody>
        </Table>
      )}

      {/* Modal thao tác */}
      <Dialog
        open={Boolean(modal && modal.kind !== 'events' && modalCase)}
        onOpenChange={(open) => { if (!open) setModal(null); }}
      >
        <DialogContent className="sm:max-w-md">
          <DialogHeader>
            <DialogTitle>
              {modal?.kind === 'assign'
                ? 'Phân công điều tra viên'
                : modal?.kind === 'status'
                  ? `Chuyển trạng thái: ${ACTION_META[modal.next]?.label || modal.next}`
                  : ''}
            </DialogTitle>
            <DialogDescription>
              {modalCase ? (
                <>
                  Hồ sơ giao dịch <b className="font-mono">{modalCase.transactionId}</b> — hiện tại:{' '}
                  <b>{STATUS_META[modalCase.status]?.label}</b>
                </>
              ) : null}
            </DialogDescription>
          </DialogHeader>

          <div className="flex flex-col gap-4">
            {modal?.kind === 'assign' ? (
              <Field label="Mã điều tra viên (Assignee ID) *">
                <Input
                  value={assigneeId}
                  onChange={(e) => setAssigneeId(e.target.value)}
                  placeholder="userId của cán bộ tiếp nhận"
                  className="font-mono"
                />
              </Field>
            ) : null}

            <Field label="Lý do (Bắt buộc, ghi nhận sổ kiểm toán) *">
              <textarea
                className="flex min-h-20 w-full rounded-lg border border-input bg-transparent px-2.5 py-2 text-sm shadow-xs outline-none placeholder:text-muted-foreground focus-visible:border-ring focus-visible:ring-[3px] focus-visible:ring-ring/50"
                value={reason}
                onChange={(e) => setReason(e.target.value)}
                placeholder="Nhập lý do / căn cứ pháp lý..."
              />
            </Field>

            {modal?.kind === 'status' && modal.next === 'FROZEN' ? (
              <ErrorAlert>
                Cảnh báo: Ví của khách hàng sẽ bị phong tỏa giao dịch ngay sau khi xác nhận.
              </ErrorAlert>
            ) : null}

            {modal?.kind === 'status' && modal.next === 'RELEASED' ? (
              <Alert>
                <CheckCircle2 className="text-emerald-600 dark:text-emerald-400" />
                <AlertDescription>
                  Ví của khách hàng sẽ được gỡ phong tỏa và hoạt động bình thường trở lại.
                </AlertDescription>
              </Alert>
            ) : null}
          </div>

          <DialogFooter>
            <Button type="button" variant="outline" onClick={() => setModal(null)} disabled={submitting}>
              Hủy
            </Button>
            <Button type="button" onClick={handleSubmit} disabled={submitting}>
              {submitting ? <Spinner /> : null}
              {submitting ? 'Đang xử lý...' : 'Xác nhận'}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      {/* Modal lịch sử */}
      <Dialog
        open={modal?.kind === 'events'}
        onOpenChange={(open) => { if (!open) setModal(null); }}
      >
        <DialogContent className="max-h-[80vh] max-w-lg overflow-y-auto">
          <DialogHeader>
            <DialogTitle>Lịch sử xử lý hồ sơ AML</DialogTitle>
            <DialogDescription>
              Nhật ký thay đổi trạng thái và phân công xử lý hồ sơ theo quy chuẩn PCRT
            </DialogDescription>
          </DialogHeader>
          {modal?.kind === 'events' ? (
            modal.events.length === 0 ? (
              <EmptyState icon={<History />} message="Chưa có sự kiện nào được ghi nhận." />
            ) : (
              <div className="flex flex-col gap-3">
                {modal.events.map((ev) => (
                  <div key={ev.id} className="border-l-2 border-primary pl-3">
                    <div className="text-sm font-semibold">{ev.action}</div>
                    <div className="text-muted-foreground text-xs">{ev.reason || '—'}</div>
                    <div className="mt-0.5 text-muted-foreground text-[11px]">
                      Bởi {ev.actorId || 'hệ thống'} • {ev.createdAt ? formatDateVi(ev.createdAt) : ''}
                    </div>
                  </div>
                ))}
              </div>
            )
          ) : null}
          <DialogFooter>
            <Button type="button" variant="outline" onClick={() => setModal(null)}>
              Đóng
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </SectionCard>
  );
}
