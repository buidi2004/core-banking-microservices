import React, { useState } from 'react';
import { LoanApplication, LoggedInStaff, CustomerAccount, CicDebtReport, LoanScheduleDetail } from '../types';
import { ApiService } from '../api';
import { formatCurrency } from '../utils';
import { CheckCircle2, XCircle, RefreshCw, FileText, ShieldCheck, Download, Layers, Banknote, Clock, Eye, Search } from 'lucide-react';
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
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from '@/components/ui/table';
import { ConfirmDialog } from '@/components/shared/ConfirmDialog';
import { SectionCard } from '@/components/shared/SectionCard';
import { StatCard, StatCardTone } from '@/components/shared/StatCard';
import { StatusBadge } from '@/components/shared/StatusBadge';
import { EmptyState, ErrorAlert, Spinner } from '@/components/shared/form';

interface LoanManagementProps {
  currentStaff: LoggedInStaff;
  loans: LoanApplication[];
  accounts?: CustomerAccount[];
  onRefresh: () => void;
  onLoanApproved?: (loanId: string) => void;
}

export function LoanManagement({ currentStaff, loans, accounts, onRefresh, onLoanApproved }: LoanManagementProps) {
  const [loadingId, setLoadingId] = useState<string | null>(null);
  const [actionMessage, setActionMessage] = useState<{ type: 'success' | 'error'; text: string } | null>(null);
  const [cicReport, setCicReport] = useState<CicDebtReport | null>(null);
  const [cicLoading, setCicLoading] = useState(false);
  const [approveTarget, setApproveTarget] = useState<LoanApplication | null>(null);
  const [rejectTarget, setRejectTarget] = useState<LoanApplication | null>(null);
  const [contractLookup, setContractLookup] = useState('');
  const [inspectedLoan, setInspectedLoan] = useState<{ detail?: LoanApplication; schedule?: LoanScheduleDetail } | null>(null);
  const [inspectLoading, setInspectLoading] = useState(false);

  const handleLoadCicReport = async () => {
    setCicLoading(true);
    const res = await ApiService.fetchCicReport(currentStaff);
    setCicLoading(false);
    if (res.success && res.data) {
      setCicReport(res.data);
      setActionMessage({ type: 'success', text: 'Đã tải báo cáo phân loại nợ 5 nhóm CIC (GET /admin/cic-report).' });
    } else {
      setActionMessage({ type: 'error', text: res.message || 'Không tải được báo cáo CIC' });
    }
  };

  const handleInspectContract = async (loanIdOrContract: string) => {
    const clean = loanIdOrContract.trim();
    if (!clean) return;
    setInspectLoading(true);
    setActionMessage(null);
    try {
      const [detailRes, schedRes] = await Promise.all([
        ApiService.fetchLoanDetail(currentStaff, clean),
        ApiService.fetchLoanSchedule(currentStaff, clean),
      ]);
      if (detailRes.success || schedRes.success) {
        setInspectedLoan({ detail: detailRes.data, schedule: schedRes.data });
      } else {
        setActionMessage({ type: 'error', text: detailRes.message || schedRes.message || 'Không tìm thấy hợp đồng vay' });
      }
    } finally {
      setInspectLoading(false);
    }
  };

  const handleClassifyCic = async () => {
    setCicLoading(true);
    const res = await ApiService.classifyCicDebt(currentStaff);
    setCicLoading(false);
    if (res.success && res.data) {
      setCicReport(res.data);
      setActionMessage({
        type: 'success',
        text: 'Đã cập nhật phân loại nợ 5 nhóm CIC & trích lập dự phòng từ lending-service.',
      });
    } else {
      setActionMessage({ type: 'error', text: res.message || 'Không thể chạy phân loại nợ CIC' });
    }
  };

  const pendingLoans = loans.filter((l) => l.status === 'PENDING_APPROVAL');
  const totalPendingAmount = pendingLoans.reduce((sum, l) => sum + (l.amount || 0), 0);

  const confirmApprove = async () => {
    if (!approveTarget) return;
    const loan = approveTarget;
    setLoadingId(loan.id);
    setActionMessage(null);

    const result = await ApiService.approveLoan(currentStaff, loan.id);
    setLoadingId(null);

    if (result.success) {
      setActionMessage({
        type: 'success',
        text: `Phê duyệt thành công hồ sơ ${loan.id}! Tiền đã giải ngân tức thì.`,
      });
      if (onLoanApproved) onLoanApproved(loan.id);
      onRefresh();
    } else {
      setActionMessage({ type: 'error', text: `${result.message}` });
    }
  };

  const confirmReject = async (reason?: string) => {
    if (!rejectTarget || !reason) return;
    const loan = rejectTarget;

    setLoadingId(loan.id);
    setActionMessage(null);

    const result = await ApiService.rejectLoan(currentStaff, loan.id, reason);
    setLoadingId(null);

    if (result.success) {
      setActionMessage({ type: 'success', text: `Đã từ chối hồ sơ vay ${loan.id}.` });
      onRefresh();
    } else {
      setActionMessage({ type: 'error', text: `${result.message}` });
    }
  };

  const resolveCustomer = (loan: LoanApplication) => {
    if (accounts && accounts.length > 0) {
      const found = accounts.find(
        (a) =>
          a.userId === loan.userId ||
          a.citizenId === loan.userId ||
          a.accountNumber === loan.userId ||
          a.phoneNumber === loan.userId
      );
      if (found) {
        return {
          name: (found.customerName || 'KHÁCH HÀNG').toUpperCase(),
          phone: found.phoneNumber || '0901234567',
        };
      }
    }

    const knownMap: Record<string, { name: string; phone: string }> = {
      'a11ce000-0000-0000-0000-000000000001': { name: 'ALICE NGUYEN', phone: '0901234567' },
      '574317da-37d4-4a29-aff9-e97454947c98': { name: 'BÙI VĂN DĨ', phone: '0987654322' },
      '2db12d83-d354-4e9c-8538-eab4e0307370': { name: 'BÙI VĂN DĨ', phone: '0987654321' },
      '497260ee-3b16-4199-9675-fb8a5f8e15d1': { name: 'ALICE NGUYEN', phone: '0901234567' },
    };

    if (knownMap[loan.userId]) {
      return knownMap[loan.userId];
    }

    if (loan.customerName && !loan.customerName.includes('-') && loan.customerName !== loan.userId) {
      return {
        name: loan.customerName.toUpperCase(),
        phone: loan.phoneNumber || '0901234567',
      };
    }

    return {
      name: `KHÁCH HÀNG ${loan.userId.substring(0, 8).toUpperCase()}`,
      phone: loan.phoneNumber || '0901234567',
    };
  };

  const handleExportLoanReport = () => {
    const now = new Date().toISOString().split('T')[0];
    const headers =
      '\ufeffMã Hồ Sơ Vay,Khách Hàng,SĐT/STK,Sản Phẩm Vay,Số Tiền Vay (VND),Kỳ Hạn (Tháng),Trạng Thái,Mục Đích Vay,Thời Gian Đăng Ký\n';
    const rows = loans
      .map((l) => {
        const cust = resolveCustomer(l);
        return `"${l.id}","${cust.name}","${cust.phone}","${l.productName || 'Vay Tiêu Dùng'}",${l.amount},${l.termMonths},"${l.status}","${(l.purpose || '').replace(/"/g, '""')}","${l.createdAt || ''}"`;
      })
      .join('\n');

    const blob = new Blob([headers + rows], { type: 'text/csv;charset=utf-8;' });
    const url = window.URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `danh-muc-tin-dung-vay-${now}.csv`;
    document.body.appendChild(a);
    a.click();
    window.URL.revokeObjectURL(url);
    document.body.removeChild(a);
  };

  return (
    <div className="flex flex-col gap-4">
      <SectionCard
        title="Phê duyệt hồ sơ tín dụng & vay tiêu dùng (Maker-Checker)"
        description="Quy chuẩn kiểm soát cấp tín dụng 2 cấp — Tự động giải ngân số dư ví sau khi duyệt"
        icon={<FileText />}
        actions={
          <>
            {typeof ApiService.fetchCicReport === 'function' ? (
              <Button type="button" variant="outline" size="sm" onClick={handleLoadCicReport} disabled={cicLoading}>
                <FileText />
                Xem báo cáo CIC
              </Button>
            ) : null}
            <Button type="button" variant="outline" size="sm" onClick={handleClassifyCic} disabled={cicLoading}>
              {cicLoading ? <Spinner /> : <Layers />}
              {cicLoading ? 'Đang quét CIC...' : 'Phân loại nợ CIC (TT11)'}
            </Button>
            <Button type="button" variant="outline" size="sm" onClick={handleExportLoanReport}>
              <Download />
              Xuất Danh Mục Vay (CSV)
            </Button>
            <Button type="button" variant="outline" size="sm" onClick={onRefresh}>
              <RefreshCw />
              Làm mới danh sách
            </Button>
          </>
        }
      >
        <div className="flex flex-wrap items-center gap-2 rounded-lg border bg-muted/30 p-2.5">
          <Input
            value={contractLookup}
            onChange={(e) => setContractLookup(e.target.value)}
            placeholder="Tra cứu hợp đồng & lịch trả nợ (nhập UUID hoặc Contract Number)..."
            className="min-w-[260px] flex-1 bg-background font-mono text-xs"
          />
          <Button
            type="button"
            variant="outline"
            size="sm"
            onClick={() => void handleInspectContract(contractLookup)}
            disabled={inspectLoading || !contractLookup.trim()}
          >
            {inspectLoading ? <Spinner /> : <Search />}
            Xem chi tiết &amp; Lịch trả nợ
          </Button>
        </div>

        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
          <StatCardTone
            label="Hồ sơ chờ phê duyệt"
            value={`${pendingLoans.length} hồ sơ`}
            tone="warning"
            icon={<Clock />}
          />
          <StatCard
            label="Tổng khối lượng vốn chờ giải ngân"
            value={formatCurrency(totalPendingAmount)}
            icon={<Banknote />}
          />
        </div>

        {actionMessage ? (
          actionMessage.type === 'error' ? (
            <ErrorAlert>{actionMessage.text}</ErrorAlert>
          ) : (
            <Alert>
              <CheckCircle2 className="text-emerald-600 dark:text-emerald-400" />
              <AlertDescription>{actionMessage.text}</AlertDescription>
            </Alert>
          )
        ) : null}

        {pendingLoans.length === 0 ? (
          <EmptyState
            icon={<ShieldCheck />}
            message="Hiện không có hồ sơ vay nào đang chờ phê duyệt."
            hint="Mọi yêu cầu đăng ký vay vốn mới từ ứng dụng Mobile sẽ hiển thị tại đây."
          />
        ) : (
          <Table className="text-xs">
            <TableHeader>
              <TableRow>
                <TableHead>Mã hồ sơ</TableHead>
                <TableHead>Khách hàng</TableHead>
                <TableHead>Gói vay &amp; Mục đích</TableHead>
                <TableHead className="text-right">Số tiền vay</TableHead>
                <TableHead className="text-center">Kỳ hạn / Lãi</TableHead>
                <TableHead className="text-right">Ước tính kỳ</TableHead>
                <TableHead className="text-right">Hành động</TableHead>
              </TableRow>
            </TableHeader>
            <TableBody>
              {pendingLoans.map((loan) => {
                const cust = resolveCustomer(loan);
                return (
                  <TableRow key={loan.id}>
                    <TableCell className="whitespace-nowrap">
                      <div className="font-mono font-semibold">
                        {loan.contractNumber || (loan.id.length > 12 ? loan.id.substring(0, 12) + '...' : loan.id)}
                      </div>
                      <div className="font-mono text-muted-foreground text-[11px]">{loan.id.substring(0, 8)}...</div>
                    </TableCell>
                    <TableCell>
                      <div className="inline-flex max-w-[210px] items-center gap-2 rounded-lg border border-emerald-500/25 bg-emerald-500/5 px-2.5 py-1.5">
                        <span className="flex size-5 shrink-0 items-center justify-center rounded-md bg-emerald-600 text-white">
                          <CheckCircle2 className="size-3" />
                        </span>
                        <div className="min-w-0">
                          <div className="truncate text-xs font-semibold text-emerald-700 dark:text-emerald-300">
                            {cust.name}
                          </div>
                          <div className="truncate text-[11px] text-emerald-700/80 dark:text-emerald-300/80">
                            SĐT: <span className="font-mono font-semibold">{cust.phone}</span>
                          </div>
                        </div>
                      </div>
                      <div className="mt-1 text-muted-foreground text-[11px]">
                        {loan.createdAt ? new Date(loan.createdAt).toLocaleString('vi-VN') : 'Vừa gửi'}
                      </div>
                    </TableCell>
                    <TableCell className="max-w-[180px]">
                      <div className="font-medium">{loan.productName || 'Vay tiêu dùng Sen Hồng'}</div>
                      <div className="text-muted-foreground text-xs">{loan.purpose || 'Chi tiêu cá nhân'}</div>
                    </TableCell>
                    <TableCell className="whitespace-nowrap text-right font-mono font-semibold tabular-nums">
                      {formatCurrency(loan.amount)}
                    </TableCell>
                    <TableCell className="whitespace-nowrap text-center">
                      <Badge variant="secondary">{loan.termMonths} tháng</Badge>
                      <div className="mt-1 text-muted-foreground text-[11px]">
                        {loan.interestRateYear || 9.5}%/năm
                      </div>
                    </TableCell>
                    <TableCell className="whitespace-nowrap text-right font-mono font-semibold tabular-nums">
                      {loan.monthlyEstimate ? formatCurrency(loan.monthlyEstimate) : '—'}
                    </TableCell>
                    <TableCell className="whitespace-nowrap text-right">
                      <div className="inline-flex flex-wrap justify-end gap-1.5">
                        {typeof ApiService.fetchLoanDetail === 'function' ? (
                          <Button
                            type="button"
                            variant="outline"
                            size="xs"
                            onClick={() => void handleInspectContract(loan.contractNumber || loan.id)}
                          >
                            <Eye />
                            Chi tiết &amp; Lịch
                          </Button>
                        ) : null}
                        <Button
                          type="button"
                          size="xs"
                          onClick={() => setApproveTarget(loan)}
                          disabled={loadingId === loan.id}
                          title="Phê duyệt khoản vay và giải ngân số dư ví"
                        >
                          {loadingId === loan.id ? <Spinner /> : <CheckCircle2 />}
                          Duyệt &amp; Giải ngân
                        </Button>
                        <Button
                          type="button"
                          variant="destructive"
                          size="xs"
                          onClick={() => setRejectTarget(loan)}
                          disabled={loadingId === loan.id}
                          title="Từ chối hồ sơ cấp tín dụng"
                        >
                          <XCircle />
                          Từ chối
                        </Button>
                      </div>
                    </TableCell>
                  </TableRow>
                );
              })}
            </TableBody>
          </Table>
        )}
      </SectionCard>

      {cicReport ? (
        <SectionCard
          title={`BÁO CÁO PHÂN LOẠI NỢ 5 NHÓM CIC (TT 11/2021/TT-NHNN) — TỔNG ${cicReport.totalLoans} HỢP ĐỒNG`}
          description="Kết quả tổng hợp phân nhóm nợ và trích lập dự phòng rủi ro từ lending-service"
          icon={<Layers />}
        >
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
            <StatCard
              label="Tổng dư nợ gốc"
              value={formatCurrency(cicReport.totalPrincipalOutstanding)}
            />
            <StatCardTone
              label="Tổng dự phòng rủi ro"
              value={formatCurrency(cicReport.totalRiskProvision)}
              tone="warning"
            />
            <StatCard
              label="Nhóm 1 / 2 / 3 / 4 / 5"
              value={`${cicReport.group1Count} / ${cicReport.group2Count} / ${cicReport.group3Count} / ${cicReport.group4Count} / ${cicReport.group5Count}`}
              hint="Số lượng hợp đồng theo nhóm"
            />
          </div>
          <div className="grid grid-cols-2 gap-2 text-xs sm:grid-cols-5">
            {[
              { name: 'Nhóm 1 (Đủ TC)', count: cicReport.group1Count, amt: cicReport.group1Amount, tone: 'success' as const },
              { name: 'Nhóm 2 (Cần chú ý)', count: cicReport.group2Count, amt: cicReport.group2Amount, tone: 'warning' as const },
              { name: 'Nhóm 3 (Dưới TC)', count: cicReport.group3Count, amt: cicReport.group3Amount, tone: 'warning' as const },
              { name: 'Nhóm 4 (Nghi ngờ)', count: cicReport.group4Count, amt: cicReport.group4Amount, tone: 'negative' as const },
              { name: 'Nhóm 5 (Có KN mất vốn)', count: cicReport.group5Count, amt: cicReport.group5Amount, tone: 'negative' as const },
            ].map((g) => (
              <div key={g.name} className="rounded-lg border bg-muted/40 p-2.5">
                <div className="flex items-center justify-between gap-1">
                  <span className="font-medium text-muted-foreground">{g.name}</span>
                  <StatusBadge tone={g.tone} label={g.count} />
                </div>
                <div className="mt-1 font-mono font-semibold tabular-nums">{formatCurrency(g.amt)}</div>
              </div>
            ))}
          </div>

          {cicReport.contracts && cicReport.contracts.length > 0 ? (
            <Table className="mt-2 text-xs">
              <TableHeader>
                <TableRow>
                  <TableHead>Số hợp đồng</TableHead>
                  <TableHead>Nhóm nợ CIC</TableHead>
                  <TableHead className="text-right">Quá hạn</TableHead>
                  <TableHead className="text-right">Trích lập dự phòng</TableHead>
                  <TableHead>Trạng thái</TableHead>
                  <TableHead className="text-right">Tra cứu</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {cicReport.contracts.map((c, idx) => (
                  <TableRow key={c.id || c.contractNumber || idx}>
                    <TableCell className="font-mono font-semibold">{c.contractNumber || c.id}</TableCell>
                    <TableCell>Nhóm {c.cicGroup ?? 1} — {c.cicGroupName || 'Nợ đủ tiêu chuẩn'}</TableCell>
                    <TableCell className="text-right font-mono tabular-nums">{c.overdueDays ?? 0} ngày</TableCell>
                    <TableCell className="text-right font-mono tabular-nums">{formatCurrency(c.riskProvisionAmount || 0)}</TableCell>
                    <TableCell><StatusBadge status={c.status} /></TableCell>
                    <TableCell className="text-right">
                      <Button
                        type="button"
                        variant="outline"
                        size="xs"
                        onClick={() => void handleInspectContract(c.contractNumber || c.id)}
                      >
                        <Eye />
                        Lịch trả nợ
                      </Button>
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          ) : null}
        </SectionCard>
      ) : null}

      <Dialog open={Boolean(inspectedLoan)} onOpenChange={(open) => { if (!open) setInspectedLoan(null); }}>
        <DialogContent className="max-h-[85vh] max-w-2xl overflow-y-auto">
          <DialogHeader>
            <DialogTitle>
              Hợp đồng vay {inspectedLoan?.detail?.contractNumber || inspectedLoan?.schedule?.contractNumber}
            </DialogTitle>
            <DialogDescription>
              Chi tiết hợp đồng tín dụng và lịch trả nợ kỳ hạn từ lending-service
            </DialogDescription>
          </DialogHeader>
          {inspectedLoan ? (
            <div className="flex flex-col gap-3 text-xs">
              {inspectedLoan.detail ? (
                <div className="grid grid-cols-1 gap-2 rounded-lg border bg-muted/30 p-3 sm:grid-cols-2">
                  <div>Khách hàng: <span className="font-mono">{inspectedLoan.detail.userId}</span></div>
                  <div>Gói vay: <b>{inspectedLoan.detail.productName || inspectedLoan.detail.productType}</b></div>
                  <div>Số tiền vay: <b className="font-mono">{formatCurrency(inspectedLoan.detail.principalAmount ?? inspectedLoan.detail.amount ?? 0)}</b></div>
                  <div>Trạng thái: <StatusBadge status={inspectedLoan.detail.status} /></div>
                </div>
              ) : null}
              {inspectedLoan.schedule?.schedule && inspectedLoan.schedule.schedule.length > 0 ? (
                <Table className="text-xs">
                  <TableHeader>
                    <TableRow>
                      <TableHead>Kỳ</TableHead>
                      <TableHead>Ngày đến hạn</TableHead>
                      <TableHead className="text-right">Gốc</TableHead>
                      <TableHead className="text-right">Lãi</TableHead>
                      <TableHead className="text-right">Tổng trả</TableHead>
                      <TableHead>Trạng thái</TableHead>
                    </TableRow>
                  </TableHeader>
                  <TableBody>
                    {inspectedLoan.schedule.schedule.map((row) => (
                      <TableRow key={row.termNumber}>
                        <TableCell className="font-mono">Kỳ {row.termNumber}</TableCell>
                        <TableCell className="font-mono">{row.dueDate}</TableCell>
                        <TableCell className="text-right font-mono tabular-nums">{formatCurrency(row.principalAmount)}</TableCell>
                        <TableCell className="text-right font-mono tabular-nums">{formatCurrency(row.interestAmount)}</TableCell>
                        <TableCell className="text-right font-mono font-semibold tabular-nums">{formatCurrency(row.totalAmount)}</TableCell>
                        <TableCell><StatusBadge status={row.status} /></TableCell>
                      </TableRow>
                    ))}
                  </TableBody>
                </Table>
              ) : null}
            </div>
          ) : null}
          <DialogFooter>
            <Button type="button" variant="outline" onClick={() => setInspectedLoan(null)}>Đóng</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <ConfirmDialog
        open={Boolean(approveTarget)}
        onOpenChange={(open) => { if (!open) setApproveTarget(null); }}
        onConfirm={confirmApprove}
        title="Phê duyệt & giải ngân khoản vay"
        description={
          approveTarget
            ? `Xác nhận phê duyệt hồ sơ vay ${approveTarget.id} và giải ngân ${formatCurrency(approveTarget.amount)} vào ví khách hàng?`
            : ''
        }
        confirmLabel="Duyệt & Giải ngân"
      />

      <ConfirmDialog
        open={Boolean(rejectTarget)}
        onOpenChange={(open) => { if (!open) setRejectTarget(null); }}
        onConfirm={confirmReject}
        title="Từ chối hồ sơ vay vốn"
        description={
          rejectTarget
            ? `Nhập lý do từ chối hồ sơ vay ${rejectTarget.id} (Tuân thủ chính sách tín dụng Core Banking).`
            : ''
        }
        confirmLabel="Từ chối hồ sơ"
        destructive
        prompt={{
          label: 'Lý do từ chối',
          defaultValue: 'Điểm tín nhiệm CIC chưa đạt chuẩn cấp tín dụng',
          placeholder: 'Nhập lý do từ chối hồ sơ vay...',
        }}
      />
    </div>
  );
}
