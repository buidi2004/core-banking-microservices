import React, { useState } from 'react';
import { LoanApplication, LoggedInStaff, CustomerAccount, CicDebtReport } from '../types';
import { ApiService } from '../api';
import { formatCurrency } from '../utils';
import { CheckCircle2, XCircle, RefreshCw, FileText, ShieldCheck, Download, Layers, Banknote, Clock } from 'lucide-react';
import { Alert, AlertDescription } from '@/components/ui/alert';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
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
        </SectionCard>
      ) : null}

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
