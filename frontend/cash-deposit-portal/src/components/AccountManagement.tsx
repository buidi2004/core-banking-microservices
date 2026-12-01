import React, { useState, useEffect, useCallback } from 'react';
import { AdminAccount, LoggedInStaff } from '../types';
import { ApiService } from '../api';
import { formatCurrency } from '../utils';
import { CustomerDetailModal } from './CustomerDetailModal';
import { CreateCustomerModal } from './CreateCustomerModal';
import { realtimeNotificationManager, RealtimeNotification } from '../realtime';
import {
  Users,
  Lock,
  Unlock,
  RefreshCw,
  CheckCircle2,
  AlertCircle,
  Download,
  Landmark,
  Trash2,
  Eye,
  UserPlus,
  Filter,
  ShieldCheck,
  ShieldAlert,
  Wallet,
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
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from '@/components/ui/select';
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
import { EmptyState, ErrorAlert, Field, SearchInput, Spinner } from '@/components/shared/form';

interface AccountManagementProps {
  staff: LoggedInStaff;
}

export function AccountManagement({ staff }: AccountManagementProps) {
  const [accounts, setAccounts] = useState<AdminAccount[]>([]);
  const [loading, setLoading] = useState<boolean>(false);
  const [keyword, setKeyword] = useState<string>('');
  const [statusFilter, setStatusFilter] = useState<string>('ALL');
  const [minBalance, setMinBalance] = useState<string>('');
  const [maxBalance, setMaxBalance] = useState<string>('');
  const [actionMessage, setActionMessage] = useState<{ text: string; type: 'success' | 'error' } | null>(null);
  const [selectedCustomer, setSelectedCustomer] = useState<AdminAccount | null>(null);
  const [showDetailModal, setShowDetailModal] = useState<boolean>(false);
  const [showCreateModal, setShowCreateModal] = useState<boolean>(false);

  // Confirm / Overdraft dialogs (thay thế window.confirm / window.prompt / alert)
  const [toggleTarget, setToggleTarget] = useState<AdminAccount | null>(null);
  const [deleteTarget, setDeleteTarget] = useState<AdminAccount | null>(null);
  const [accrueOpen, setAccrueOpen] = useState<boolean>(false);
  const [overdraftTarget, setOverdraftTarget] = useState<AdminAccount | null>(null);
  const [overdraftInput, setOverdraftInput] = useState<string>('0');
  const [overdraftError, setOverdraftError] = useState<string>('');
  const [overdraftBusy, setOverdraftBusy] = useState<boolean>(false);

  const fetchAccounts = useCallback(async () => {
    setLoading(true);
    setActionMessage(null);
    try {
      const min = minBalance ? Number(minBalance) : undefined;
      const max = maxBalance ? Number(maxBalance) : undefined;
      const res = await ApiService.fetchAdminAccounts(staff, {
        keyword: keyword.trim() || undefined,
        status: statusFilter !== 'ALL' ? statusFilter : undefined,
        minBalance: min,
        maxBalance: max,
      });
      setAccounts(res);
    } catch (e: any) {
      console.error(e);
      setActionMessage({ text: 'Lỗi tải danh mục tài khoản: ' + e.message, type: 'error' });
    } finally {
      setLoading(false);
    }
  }, [staff, keyword, statusFilter, minBalance, maxBalance]);

  useEffect(() => {
    fetchAccounts();
  }, [fetchAccounts]);

  useEffect(() => {
    const unsubscribe = realtimeNotificationManager.subscribe((notif: RealtimeNotification) => {
      if (notif.type === 'EKYC_COMPLETED' || notif.type === 'CUSTOMER_CREATED') {
        setTimeout(() => fetchAccounts(), 350);
      }
    });
    const handleVisibility = () => {
      if (document.visibilityState === 'visible') {
        fetchAccounts();
      }
    };
    document.addEventListener('visibilitychange', handleVisibility);
    return () => {
      unsubscribe();
      document.removeEventListener('visibilitychange', handleVisibility);
    };
  }, [fetchAccounts]);

  const confirmToggleStatus = async () => {
    if (!toggleTarget) return;
    const isCurrentlyActive = toggleTarget.status === 'ACTIVE';
    const nextStatus = isCurrentlyActive ? 'BLOCKED' : 'ACTIVE';

    setLoading(true);
    const result = await ApiService.updateWalletStatus(staff, toggleTarget.walletId, nextStatus);
    if (result.success) {
      setActionMessage({
        text: `${result.message || 'Cập nhật trạng thái ví thành công'}`,
        type: 'success',
      });
      fetchAccounts();
    } else {
      setActionMessage({
        text: `${result.message || 'Cập nhật trạng thái ví thất bại'}`,
        type: 'error',
      });
      setLoading(false);
    }
  };

  const totalBalance = accounts.reduce((sum, acc) => sum + (acc.balance || 0), 0);
  const activeCount = accounts.filter((acc) => acc.status === 'ACTIVE').length;
  const blockedCount = accounts.filter((acc) => acc.status === 'BLOCKED').length;

  const handleExportAccountsCsv = () => {
    if (accounts.length === 0) {
      setActionMessage({ text: 'Không có dữ liệu tài khoản để xuất CSV', type: 'error' });
      return;
    }
    const bom = '\ufeff';
    const header =
      'STT,Họ và Tên,Số Điện Thoại,Số CCCD/CMND,Số Tài Khoản,Mã Ví,Số Dư Thực Tế (VND),Hạn Mức Thấu Chi (VND),Tổng Khả Dụng (VND),Trạng Thái,Cấp Độ eKYC,Thời Gian Mở\n';
    const rows = accounts
      .map(
        (acc, idx) =>
          `${idx + 1},"${acc.customerName}","${acc.phoneNumber}","${acc.citizenId || ''}","${acc.accountNumber}","${acc.walletId}",${acc.balance || 0},${acc.overdraftLimit || 0},${(acc.balance || 0) + (acc.overdraftLimit || 0)},"${acc.status}","${acc.kycTier}","${acc.createdAt || ''}"`
      )
      .join('\n');
    const blob = new Blob([bom + header + rows], { type: 'text/csv;charset=utf-8;' });
    const url = window.URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `danh_muc_tai_khoan_${new Date().toISOString().split('T')[0]}.csv`;
    document.body.appendChild(a);
    a.click();
    window.URL.revokeObjectURL(url);
    document.body.removeChild(a);
  };

  const openOverdraftDialog = (account: AdminAccount) => {
    setOverdraftTarget(account);
    setOverdraftInput(String(account.overdraftLimit || 0));
    setOverdraftError('');
  };

  const handleSaveOverdraftLimit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!overdraftTarget) return;
    const limit = Number(overdraftInput);
    if (!Number.isFinite(limit) || limit < 0 || limit > 200000000) {
      setOverdraftError('Hạn mức thấu chi phải nằm trong khoảng [0 - 200.000.000] VND');
      return;
    }

    setOverdraftBusy(true);
    setOverdraftError('');
    const result = await ApiService.setOverdraftLimit(staff, overdraftTarget.walletId, limit);
    setOverdraftBusy(false);

    if (result.success) {
      setOverdraftTarget(null);
      setActionMessage({ text: `${result.message || 'Cập nhật hạn mức thấu chi thành công'}`, type: 'success' });
      fetchAccounts();
    } else {
      setOverdraftError(result.message || 'Cập nhật hạn mức thấu chi thất bại');
    }
  };

  const handleDeleteClick = (account: AdminAccount) => {
    if (account.status === 'BLOCKED') {
      setActionMessage({
        type: 'error',
        text: `Không thể xoá tài khoản đang bị khóa (BLOCKED) do nghi vấn rửa tiền AML (${account.customerName} — ${account.phoneNumber}). Vui lòng hoàn tất điều tra trước khi xoá.`,
      });
      return;
    }
    setDeleteTarget(account);
  };

  const confirmDeleteAccount = async () => {
    if (!deleteTarget) return;
    setLoading(true);
    const result = await ApiService.deleteCustomerAccount(staff, deleteTarget.walletId);
    if (result.success) {
      setActionMessage({
        text: `${result.message || 'Xoá tài khoản khách hàng thành công'}`,
        type: 'success',
      });
      fetchAccounts();
    } else {
      setActionMessage({
        text: `${result.message || 'Xoá tài khoản thất bại'}`,
        type: 'error',
      });
      setLoading(false);
    }
  };

  const confirmAccrueOverdraftInterest = async () => {
    setLoading(true);
    try {
      const res = await ApiService.accrueOverdraftInterest(staff, 16.0, 1);
      if (res.success) {
        setActionMessage({
          type: 'success',
          text: `${res.message || 'Đã tính lãi vay thấu chi'} — Số ví bị trừ lãi: ${res.data?.walletsCharged ?? 0}, Tổng tiền lãi: ${formatCurrency(res.data?.totalInterestCharged || 0)}`,
        });
        fetchAccounts();
      } else {
        setActionMessage({ type: 'error', text: `Lỗi: ${res.message}` });
        setLoading(false);
      }
    } catch (e: any) {
      setActionMessage({ type: 'error', text: `Lỗi: ${e.message}` });
      setLoading(false);
    }
  };

  const renderKycBadge = (tier?: string) => {
    const t = (tier || '').toUpperCase();
    if (t === 'VERIFIED_BIOMETRIC' || t === 'TIER_2' || t === 'BIOMETRIC') {
      return <StatusBadge tone="success" icon={<CheckCircle2 />} label="NFC / Sinh trắc" />;
    }
    if (t === 'VERIFIED') {
      return <StatusBadge tone="success" icon={<CheckCircle2 />} label="Đã xác thực" />;
    }
    if (t === 'TIER_1') {
      return <StatusBadge tone="info" label="Cấp 1 (Căn cước)" />;
    }
    return <StatusBadge tone="warning" label="Chưa định danh" />;
  };

  return (
    <div className="flex flex-col gap-4">
      <SectionCard
        title="Quản trị danh mục & bộ lọc tài khoản khách hàng"
        description="Phân hệ Giám đốc / Quản trị viên: Tra cứu theo SĐT, Tên, Số dư và kiểm soát khóa/mở khóa tài khoản ví (AML)"
        icon={<Users />}
        actions={
          <>
            <Button type="button" size="sm" onClick={() => setShowCreateModal(true)} disabled={loading}>
              <UserPlus />
              Tạo tài khoản
            </Button>
            <Button
              type="button"
              variant="outline"
              size="sm"
              onClick={() => setAccrueOpen(true)}
              disabled={loading}
              title="Tính lãi vay thấu chi trên phần dư nợ âm (16%/năm theo ngày)"
            >
              <Landmark />
              Lãi Thấu Chi
            </Button>
            <Button
              type="button"
              variant="outline"
              size="sm"
              onClick={handleExportAccountsCsv}
              disabled={loading || accounts.length === 0}
            >
              <Download />
              Xuất Danh Mục (CSV)
            </Button>
            <Button type="button" variant="outline" size="sm" onClick={fetchAccounts} disabled={loading}>
              <RefreshCw className={loading ? 'animate-spin' : ''} />
              Làm mới dữ liệu
            </Button>
          </>
        }
      >
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
          <StatCard
            label="Tổng tài khoản hiển thị"
            value={accounts.length}
            hint="Tài khoản khách hàng"
            icon={<Users />}
          />
          <StatCardTone
            label="Hoạt động (ACTIVE)"
            value={activeCount}
            tone="positive"
            hint="Sẵn sàng giao dịch"
            icon={<ShieldCheck />}
          />
          <StatCardTone
            label="Đang khóa (BLOCKED)"
            value={blockedCount}
            tone="negative"
            hint="Chặn giao dịch AML"
            icon={<ShieldAlert />}
          />
          <StatCard
            label="Tổng số dư tồn ví"
            value={formatCurrency(totalBalance)}
            hint="Thanh khoản khách hàng"
            icon={<Wallet />}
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
      </SectionCard>

      <SectionCard
        title="Bộ lọc tài khoản đa tiêu chí (Real-time Filter)"
        icon={<Filter />}
        size="sm"
      >
        <div className="grid grid-cols-1 items-end gap-3 md:grid-cols-2 xl:grid-cols-[2fr_1fr_1fr_1fr_auto]">
          <Field label="Từ khóa tìm kiếm (SĐT, Số CCCD/CMND, Tên khách hàng, Mã ví)">
            <SearchInput
              value={keyword}
              onChange={setKeyword}
              placeholder="Ví dụ: 0901234567, 079099000123, BUI VAN DI..."
            />
          </Field>

          <Field label="Trạng thái tài khoản">
            <Select value={statusFilter} onValueChange={setStatusFilter}>
              <SelectTrigger className="w-full">
                <SelectValue />
              </SelectTrigger>
              <SelectContent>
                <SelectItem value="ALL">-- Tất cả trạng thái --</SelectItem>
                <SelectItem value="ACTIVE">Hoạt động (ACTIVE)</SelectItem>
                <SelectItem value="BLOCKED">Đã khóa (BLOCKED)</SelectItem>
              </SelectContent>
            </Select>
          </Field>

          <Field label="Số dư tối thiểu (VND)">
            <Input
              type="number"
              placeholder="Min Balance"
              value={minBalance}
              onChange={(e) => setMinBalance(e.target.value)}
            />
          </Field>

          <Field label="Số dư tối đa (VND)">
            <Input
              type="number"
              placeholder="Max Balance"
              value={maxBalance}
              onChange={(e) => setMaxBalance(e.target.value)}
            />
          </Field>

          <Button
            type="button"
            variant="outline"
            onClick={() => {
              setKeyword('');
              setStatusFilter('ALL');
              setMinBalance('');
              setMaxBalance('');
            }}
          >
            Đặt lại
          </Button>
        </div>
      </SectionCard>

      <SectionCard
        title="Danh sách tài khoản khách hàng"
        description={`Hiển thị ${accounts.length} tài khoản khớp bộ lọc`}
        icon={<Users />}
        contentClassName="px-0 pb-0"
      >
        <Table className="text-xs">
          <TableHeader>
            <TableRow>
              <TableHead className="pl-5">Khách hàng</TableHead>
              <TableHead>Liên hệ / Mã ví</TableHead>
              <TableHead className="text-right">Số dư &amp; Thấu chi</TableHead>
              <TableHead className="text-right">Tổng khả dụng</TableHead>
              <TableHead className="text-center">KYC</TableHead>
              <TableHead className="text-center">Trạng thái</TableHead>
              <TableHead className="pr-5 text-right">Thao tác</TableHead>
            </TableRow>
          </TableHeader>
          <TableBody>
            {accounts.length === 0 ? (
              <TableRow>
                <TableCell colSpan={7}>
                  <EmptyState
                    icon={<Users />}
                    message="Không tìm thấy tài khoản nào phù hợp với bộ lọc hiện tại."
                    hint={loading ? 'Đang đồng bộ danh mục từ Core Banking...' : 'Thử thay đổi từ khóa hoặc bộ lọc trạng thái'}
                  />
                </TableCell>
              </TableRow>
            ) : (
              accounts.map((acc) => {
                const isBlocked = acc.status === 'BLOCKED';
                const isOverdrawn = (acc.balance || 0) < 0;
                const availableTotal = (acc.balance || 0) + (acc.overdraftLimit || 0);
                const shortAccount =
                  acc.accountNumber && !acc.accountNumber.includes('-')
                    ? acc.accountNumber
                    : `...${acc.walletId.slice(-8)}`;

                return (
                  <TableRow key={acc.walletId}>
                    <TableCell className="pl-5 max-w-[170px]">
                      <div className="font-semibold leading-snug">{acc.customerName}</div>
                      <div className="font-mono text-muted-foreground text-[11px]" title={acc.userId}>
                        Mã: {acc.userId ? (acc.userId.length > 10 ? acc.userId.substring(0, 8) + '...' : acc.userId) : '—'}
                      </div>
                    </TableCell>

                    <TableCell>
                      <div className="font-mono font-medium">{acc.phoneNumber || '—'}</div>
                      <div className="font-mono text-muted-foreground text-[11px]" title={acc.walletId}>
                        {acc.citizenId ? `CCCD: ${acc.citizenId}` : `Ví: ${shortAccount}`}
                      </div>
                    </TableCell>

                    <TableCell className="whitespace-nowrap text-right">
                      <div
                        className={
                          isOverdrawn
                            ? 'font-mono font-semibold text-destructive tabular-nums'
                            : 'font-mono font-semibold tabular-nums'
                        }
                      >
                        {formatCurrency(acc.balance || 0)}
                      </div>
                      {(acc.overdraftLimit || 0) > 0 ? (
                        <div className="mt-0.5 font-mono text-emerald-600 text-[11px] tabular-nums dark:text-emerald-400">
                          TC: {formatCurrency(acc.overdraftLimit)}
                        </div>
                      ) : (
                        <div className="text-muted-foreground text-[11px]">TC: 0 đ</div>
                      )}
                    </TableCell>

                    <TableCell className="whitespace-nowrap text-right">
                      <span className="font-mono font-semibold text-emerald-600 tabular-nums dark:text-emerald-400">
                        {formatCurrency(availableTotal)}
                      </span>
                      {isOverdrawn ? (
                        <div className="text-[11px] font-medium text-destructive">Dư nợ âm</div>
                      ) : null}
                    </TableCell>

                    <TableCell className="whitespace-nowrap text-center">{renderKycBadge(acc.kycTier)}</TableCell>

                    <TableCell className="whitespace-nowrap text-center">
                      <StatusBadge
                        tone={isBlocked ? 'negative' : 'success'}
                        label={isBlocked ? 'ĐÃ KHÓA' : 'HOẠT ĐỘNG'}
                      />
                    </TableCell>

                    <TableCell className="pr-5">
                      <div className="ml-auto grid w-max grid-cols-2 gap-1">
                        <Button
                          type="button"
                          variant="outline"
                          size="xs"
                          onClick={() => {
                            setSelectedCustomer(acc);
                            setShowDetailModal(true);
                          }}
                          disabled={loading}
                          title="Xem chi tiết thông tin khách hàng"
                        >
                          <Eye />
                          Xem chi tiết
                        </Button>
                        <Button
                          type="button"
                          variant="outline"
                          size="xs"
                          onClick={() => openOverdraftDialog(acc)}
                          disabled={loading}
                          title={
                            acc.overdraftLimit
                              ? `Cấp/thu hồi hạn mức thấu chi (hiện tại: ${formatCurrency(acc.overdraftLimit)})`
                              : 'Cấp hạn mức thấu chi'
                          }
                        >
                          <Landmark />
                          Thấu chi
                        </Button>
                        <Button
                          type="button"
                          variant={isBlocked ? 'outline' : 'destructive'}
                          size="xs"
                          onClick={() => setToggleTarget(acc)}
                          disabled={loading}
                          title={isBlocked ? 'Mở khóa tài khoản ví' : 'Khóa tài khoản ví do nghi vấn rửa tiền'}
                        >
                          {isBlocked ? <Unlock /> : <Lock />}
                          {isBlocked ? 'Mở khóa ví' : 'Khóa tài khoản'}
                        </Button>
                        <Button
                          type="button"
                          variant="destructive"
                          size="xs"
                          onClick={() => handleDeleteClick(acc)}
                          disabled={loading || staff.role === 'TELLER'}
                          title={
                            staff.role === 'TELLER'
                              ? 'Chỉ Giám đốc hoặc Quản trị viên mới được xoá tài khoản'
                              : 'Xoá tài khoản khách hàng (không thể hoàn tác)'
                          }
                        >
                          <Trash2 />
                          Xoá TK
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

      {/* Modal Xem Chi Tiết Khách Hàng */}
      {selectedCustomer && (
        <CustomerDetailModal
          customer={selectedCustomer}
          staff={staff}
          isOpen={showDetailModal}
          onClose={() => {
            setShowDetailModal(false);
            setSelectedCustomer(null);
          }}
        />
      )}

      {/* Modal Tạo Tài Khoản Khách Hàng */}
      <CreateCustomerModal
        staff={staff}
        isOpen={showCreateModal}
        onClose={() => setShowCreateModal(false)}
        onCreated={() => {
          fetchAccounts();
          setTimeout(() => fetchAccounts(), 600);
        }}
      />

      {/* Dialog Cấp/Điều chỉnh Hạn mức Thấu chi */}
      <Dialog open={Boolean(overdraftTarget)} onOpenChange={(open) => { if (!open) setOverdraftTarget(null); }}>
        <DialogContent className="sm:max-w-md">
          <DialogHeader>
            <DialogTitle>Điều chỉnh hạn mức thấu chi</DialogTitle>
            <DialogDescription>
              {overdraftTarget
                ? `Khách hàng ${overdraftTarget.customerName} (${overdraftTarget.phoneNumber}) — Hạn mức tín dụng cho phép chi vượt số dư (không phải nạp tiền mặt).`
                : ''}
            </DialogDescription>
          </DialogHeader>
          {overdraftTarget ? (
            <form onSubmit={handleSaveOverdraftLimit} className="flex flex-col gap-4">
              {overdraftError ? <ErrorAlert>{overdraftError}</ErrorAlert> : null}
              <div className="grid grid-cols-2 gap-3 rounded-lg border bg-muted/40 p-3 text-xs">
                <div>
                  <div className="text-muted-foreground">Số dư thực tế</div>
                  <div className="font-mono font-semibold tabular-nums">
                    {formatCurrency(overdraftTarget.balance || 0)}
                  </div>
                </div>
                <div>
                  <div className="text-muted-foreground">Hạn mức hiện tại</div>
                  <div className="font-mono font-semibold tabular-nums">
                    {formatCurrency(overdraftTarget.overdraftLimit || 0)}
                  </div>
                </div>
              </div>
              <Field
                label="Hạn mức thấu chi mới (VND)"
                hint="Khoảng cho phép: 0 – 200.000.000 VND (nhập 0 để thu hồi)"
              >
                <Input
                  type="number"
                  min={0}
                  max={200000000}
                  step={100000}
                  value={overdraftInput}
                  onChange={(e) => setOverdraftInput(e.target.value)}
                  className="font-mono tabular-nums"
                />
              </Field>
              <DialogFooter>
                <Button
                  type="button"
                  variant="outline"
                  onClick={() => setOverdraftTarget(null)}
                  disabled={overdraftBusy}
                >
                  Hủy
                </Button>
                <Button type="submit" disabled={overdraftBusy}>
                  {overdraftBusy ? <Spinner /> : null}
                  Lưu hạn mức
                </Button>
              </DialogFooter>
            </form>
          ) : null}
        </DialogContent>
      </Dialog>

      {/* Dialog Khóa / Mở khóa Ví */}
      <ConfirmDialog
        open={Boolean(toggleTarget)}
        onOpenChange={(open) => { if (!open) setToggleTarget(null); }}
        onConfirm={confirmToggleStatus}
        title={toggleTarget?.status === 'ACTIVE' ? 'Khóa tài khoản ví khách hàng' : 'Mở khóa tài khoản ví'}
        description={
          toggleTarget?.status === 'ACTIVE'
            ? `Bạn có chắc chắn muốn KHÓA tài khoản ví của ${toggleTarget.customerName} (${toggleTarget.phoneNumber})? Tài khoản sẽ bị chặn mọi giao dịch ghi nợ/ghi có.`
            : toggleTarget
              ? `Bạn có muốn MỞ KHÓA tài khoản ví của ${toggleTarget.customerName} (${toggleTarget.phoneNumber})?`
              : ''
        }
        confirmLabel={toggleTarget?.status === 'ACTIVE' ? 'Khóa tài khoản' : 'Mở khóa ví'}
        destructive={toggleTarget?.status === 'ACTIVE'}
      />

      {/* Dialog Xoá Tài Khoản */}
      <ConfirmDialog
        open={Boolean(deleteTarget)}
        onOpenChange={(open) => { if (!open) setDeleteTarget(null); }}
        onConfirm={confirmDeleteAccount}
        title="CẢNH BÁO: Xoá vĩnh viễn tài khoản"
        description={
          deleteTarget
            ? `Thao tác xoá tài khoản ${deleteTarget.customerName} (${deleteTarget.phoneNumber}) KHÔNG THỂ HOÀN TÁC. Toàn bộ ví điện tử, hồ sơ định danh và KYC sẽ bị xoá.`
            : ''
        }
        confirmLabel="Xác nhận xoá vĩnh viễn"
        destructive
      >
        {deleteTarget ? (
          <div className="rounded-lg border bg-muted/40 p-3 text-xs space-y-1">
            <div>
              <span className="text-muted-foreground">Mã ví:</span>{' '}
              <span className="font-mono font-medium">{deleteTarget.walletId}</span>
            </div>
            <div>
              <span className="text-muted-foreground">Số dư:</span>{' '}
              <span className="font-mono font-semibold">{formatCurrency(deleteTarget.balance || 0)}</span>
            </div>
            {(deleteTarget.balance || 0) > 0 ? (
              <p className="pt-1 text-amber-600 dark:text-amber-400">
                Số dư dương sẽ được đưa vào luồng hạch toán tài khoản treo chờ; bút toán sổ cái kép được xử lý sau khi xác nhận xóa.
              </p>
            ) : null}
          </div>
        ) : null}
      </ConfirmDialog>

      {/* Dialog Tính Lãi Thấu Chi */}
      <ConfirmDialog
        open={accrueOpen}
        onOpenChange={setAccrueOpen}
        onConfirm={confirmAccrueOverdraftInterest}
        title="Tính lãi vay thấu chi theo ngày"
        description="Xác nhận tính lãi vay thấu chi trên phần dư nợ âm (16%/năm, tính theo ngày) của toàn bộ tài khoản ví?"
        confirmLabel="Chạy tính lãi"
      />
    </div>
  );
}
