import React, { useCallback, useEffect, useState } from 'react';
import {
  AdminAccount,
  LoggedInStaff,
  DisputeCase,
  DisputeEvent,
  KycApplication,
  NotificationDlqStats,
  NotificationProviderHealth,
  StaffMember,
  ResilienceDashboardData,
  EkycAiHealth,
  EkycAiMetrics,
  ChatbotHealth,
  ChatbotIngestResult,
  AccountChecksumReport,
} from '../types';
import { ApiService } from '../api';
import {
  FileText,
  BarChart3,
  ReceiptText,
  ClipboardList,
  History,
  RefreshCw,
  Layers,
  AlertCircle,
  Filter,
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
import { ConfirmDialog } from '@/components/shared/ConfirmDialog';
import { PkiVerifyPanel } from '@/components/shared/PkiVerifyPanel';
import { SectionCard } from '@/components/shared/SectionCard';
import { StatusBadge } from '@/components/shared/StatusBadge';
import { Field } from '@/components/shared/form';
import { AdminChartsSection } from './AdminChartsSection';

type AdminSectionFilter = 'ALL' | 'CHARTS' | 'EOD_TX' | 'STAFF_VAULT' | 'SUPPORT_DISPUTE' | 'INFRA_AI';

type PanelState<T> = { status: 'idle' | 'loading' | 'ready' | 'error'; data?: T; message?: string };

interface AdminOperationsProps {
  staff: LoggedInStaff | null;
}

interface TransactionPage {
  content?: Array<Record<string, unknown>>;
  totalElements?: number;
}

type ScheduledTransferPage = Array<Record<string, unknown>>;

interface ApiEnvelope<T> {
  data?: T;
}

function resolveRoleHeader(role?: string): string {
  if (role === 'ADMIN') return 'ROLE_ADMIN';
  if (role === 'MANAGER') return 'ROLE_MANAGER';
  return 'ROLE_TELLER';
}

function headers(staff: LoggedInStaff): HeadersInit {
  const roleHeader = resolveRoleHeader(staff.role);
  return {
    'Content-Type': 'application/json',
    Authorization: `Bearer ${staff.token}`,
    'X-User-Id': staff.id,
    'X-User-Role': roleHeader,
    'X-User-Roles': roleHeader,
    'X-Branch-Id': staff.branchId,
  };
}

async function getJson<T>(path: string, staff: LoggedInStaff): Promise<T> {
  const response = await fetch(path, { headers: headers(staff) });
  if (!response.ok) {
    throw new Error(`${response.status} ${response.statusText}`);
  }
  const body = (await response.json()) as ApiEnvelope<T> & T & { success?: boolean; message?: string };
  if (body && typeof body === 'object' && 'success' in body && body.success === false) {
    throw new Error(body.message || 'Yêu cầu API thất bại');
  }
  return (body.data ?? body) as T;
}

async function postJson<T>(path: string, staff: LoggedInStaff): Promise<T> {
  const response = await fetch(path, { method: 'POST', headers: headers(staff) });
  if (!response.ok) {
    throw new Error(`${response.status} ${response.statusText}`);
  }
  const body = (await response.json()) as ApiEnvelope<T> & T & { success?: boolean; message?: string };
  if (body && typeof body === 'object' && 'success' in body && body.success === false) {
    throw new Error(body.message || 'Yêu cầu API thất bại');
  }
  return (body.data ?? body) as T;
}

export function AdminOperations({ staff }: AdminOperationsProps) {
  const [transactions, setTransactions] = useState<PanelState<TransactionPage>>({ status: 'idle' });
  const [scheduled, setScheduled] = useState<PanelState<ScheduledTransferPage>>({ status: 'idle' });
  const [aml, setAml] = useState<PanelState<unknown[]>>({ status: 'idle' });
  const [reconciliation, setReconciliation] = useState<PanelState<Record<string, unknown>>>({ status: 'idle' });
  const [eod, setEod] = useState<PanelState<Record<string, unknown>>>({ status: 'idle' });
  const [eodReadiness, setEodReadiness] = useState<PanelState<any>>({ status: 'idle' });
  const [eodChecksum, setEodChecksum] = useState<AccountChecksumReport | null>(null);
  const [paymentGate, setPaymentGate] = useState<Record<string, any> | null>(null);
  const [vaultTransfers, setVaultTransfers] = useState<PanelState<unknown[]>>({ status: 'idle' });
  const [showCreateVault, setShowCreateVault] = useState(false);
  const [vaultFromBranch, setVaultFromBranch] = useState(staff?.branchId || 'BR_Q1');
  const [vaultToBranch, setVaultToBranch] = useState('BR_HK');
  const [vaultAmount, setVaultAmount] = useState('50000000');
  const [vaultStaffName, setVaultStaffName] = useState(staff?.fullName || '');
  const [vaultSeal, setVaultSeal] = useState('SEAL-SHB-2026-01');
  const [vaultNote, setVaultNote] = useState('Điều chuyển tiền mặt tiếp quỹ');
  const [staffDirectory, setStaffDirectory] = useState<PanelState<StaffMember[]>>({ status: 'idle' });
  const [staffBranchFilter, setStaffBranchFilter] = useState('ALL');
  const [editStaffTarget, setEditStaffTarget] = useState<StaffMember | null>(null);
  const [editStaffFullName, setEditStaffFullName] = useState('');
  const [editStaffEmail, setEditStaffEmail] = useState('');
  const [editStaffRole, setEditStaffRole] = useState('TELLER');
  const [editStaffBranch, setEditStaffBranch] = useState('BR_Q1');
  const [showCreateStaff, setShowCreateStaff] = useState(false);
  const [newStaffUsername, setNewStaffUsername] = useState('');
  const [newStaffFullName, setNewStaffFullName] = useState('');
  const [newStaffPhone, setNewStaffPhone] = useState('');
  const [newStaffEmail, setNewStaffEmail] = useState('');
  const [newStaffRole, setNewStaffRole] = useState('TELLER');
  const [newStaffBranch, setNewStaffBranch] = useState(staff?.branchId || 'BR_Q1');
  const [newStaffPassword] = useState('Staff@123456');
  const [supportTickets, setSupportTickets] = useState<PanelState<unknown[]>>({ status: 'idle' });
  const [disputes, setDisputes] = useState<PanelState<DisputeCase[]>>({ status: 'idle' });
  const [notificationDlq, setNotificationDlq] = useState<PanelState<NotificationDlqStats>>({ status: 'idle' });
  const [notificationHealth, setNotificationHealth] = useState<PanelState<NotificationProviderHealth>>({
    status: 'idle',
  });
  const [testPushRecipient, setTestPushRecipient] = useState('');
  const [testPushTitle, setTestPushTitle] = useState('Thông báo kiểm thử');
  const [testPushMessage, setTestPushMessage] = useState('');
  const [transactionQuery, setTransactionQuery] = useState('');
  const [amlThreshold, setAmlThreshold] = useState('400000000');
  const [operationMessage, setOperationMessage] = useState<string | null>(null);
  const [lastRefresh, setLastRefresh] = useState<Date | null>(null);
  const [manualRevTxId, setManualRevTxId] = useState('');
  const [manualRevReason, setManualRevReason] = useState('');
  const [resilience, setResilience] = useState<PanelState<ResilienceDashboardData>>({ status: 'idle' });
  const [ekycAi, setEkycAi] = useState<PanelState<{ health: EkycAiHealth | null; metrics: EkycAiMetrics | null }>>({ status: 'idle' });
  const [kycApplications, setKycApplications] = useState<KycApplication[]>([]);
  const [adminAccounts, setAdminAccounts] = useState<AdminAccount[]>([]);
  const [chatbotOps, setChatbotOps] = useState<PanelState<ChatbotHealth>>({ status: 'idle' });
  const [chatbotIngesting, setChatbotIngesting] = useState(false);
  const [lastIngest, setLastIngest] = useState<ChatbotIngestResult | null>(null);
  const [exportingReport, setExportingReport] = useState<string | null>(null);
  const [activeSection, setActiveSection] = useState<AdminSectionFilter>('ALL');

  // Confirm / Prompt dialogs thay thế window.confirm / window.prompt
  const [purgeDlqOpen, setPurgeDlqOpen] = useState(false);
  const [lockStaffTarget, setLockStaffTarget] = useState<StaffMember | null>(null);
  const [resetPassTarget, setResetPassTarget] = useState<StaffMember | null>(null);
  const [disputeDetail, setDisputeDetail] = useState<{ caseItem: DisputeCase; events: DisputeEvent[] } | null>(null);
  const [disputeAssignTarget, setDisputeAssignTarget] = useState<DisputeCase | null>(null);

  const refresh = useCallback(async () => {
    if (!staff?.token) return;
    setTransactions({ status: 'loading' });
    setScheduled({ status: 'loading' });
    setAml({ status: 'loading' });
    setReconciliation({ status: 'loading' });
    setVaultTransfers({ status: 'loading' });
    setStaffDirectory({ status: 'loading' });
    setSupportTickets({ status: 'loading' });
    setDisputes({ status: 'loading' });
    setNotificationDlq({ status: 'loading' });
    setNotificationHealth({ status: 'loading' });
    setEodReadiness({ status: 'loading' });
    setResilience({ status: 'loading' });
    setEkycAi({ status: 'loading' });
    setChatbotOps({ status: 'loading' });

    const query = new URLSearchParams({ page: '0', size: '100' });
    if (transactionQuery.trim()) query.set('walletId', transactionQuery.trim());
    const amlParams = new URLSearchParams({ minAmount: amlThreshold, page: '0', size: '20' });
    const [
      transactionResult,
      scheduledResult,
      amlResult,
      reconciliationResult,
      vaultResult,
      staffResult,
      supportResult,
      disputeResult,
      dlqResult,
      healthResult,
      eodReadinessResult,
      eodChecksumResult,
      paymentGateResult,
      resilienceResult,
      ekycHealthResult,
      ekycMetricsResult,
      kycAppsResult,
      adminAccountsResult,
      chatbotHealthResult,
    ] = await Promise.allSettled([
      getJson<TransactionPage>(`/api/v1/transactions?${query}`, staff),
      getJson<ScheduledTransferPage>('/api/v1/payments/scheduled-transfers', staff),
      getJson<{ content?: unknown[]; totalElements?: number }>(`/api/v1/transactions/aml/large?${amlParams}`, staff),
      getJson<Record<string, unknown>>('/api/v1/ledger/accounts/balance-check', staff),
      getJson<unknown[]>('/api/v1/cash/vault/transfers', staff),
      staffBranchFilter !== 'ALL' && typeof ApiService.fetchStaffByBranch === 'function'
        ? ApiService.fetchStaffByBranch(staff, staffBranchFilter)
        : ApiService.fetchStaffMembers(staff),
      getJson<unknown[]>('/api/v1/support/admin/tickets', staff),
      getJson<{ content?: DisputeCase[]; totalElements?: number }>('/api/v1/payments/disputes', staff),
      ApiService.fetchNotificationDlqStats(staff),
      ApiService.fetchNotificationProviderHealth(staff),
      ApiService.fetchEodReadiness(staff),
      typeof ApiService.fetchEodChecksum === 'function' ? ApiService.fetchEodChecksum(staff) : Promise.resolve(null),
      typeof ApiService.fetchPaymentEodGate === 'function' ? ApiService.fetchPaymentEodGate(staff) : Promise.resolve(null),
      ApiService.fetchResilienceDashboard(staff),
      typeof ApiService.fetchEkycAiHealth === 'function' ? ApiService.fetchEkycAiHealth(staff) : Promise.resolve(null),
      typeof ApiService.fetchEkycAiMetrics === 'function' ? ApiService.fetchEkycAiMetrics(staff) : Promise.resolve(null),
      typeof ApiService.fetchKycApplications === 'function' ? ApiService.fetchKycApplications(staff, 'ALL') : Promise.resolve([]),
      typeof ApiService.fetchAdminAccounts === 'function' ? ApiService.fetchAdminAccounts(staff) : Promise.resolve([]),
      typeof ApiService.fetchChatbotHealth === 'function' ? ApiService.fetchChatbotHealth(staff) : Promise.resolve(null),
    ]);

    setTransactions(
      transactionResult.status === 'fulfilled'
        ? { status: 'ready', data: transactionResult.value }
        : {
            status: 'error',
            message:
              transactionResult.reason instanceof Error ? transactionResult.reason.message : 'Không tải được giao dịch',
          }
    );
    setScheduled(
      scheduledResult.status === 'fulfilled'
        ? {
            status: 'ready',
            data: Array.isArray(scheduledResult.value)
              ? scheduledResult.value
              : ((scheduledResult.value as { content?: Array<Record<string, unknown>> })?.content ?? []),
          }
        : {
            status: 'error',
            message:
              scheduledResult.reason instanceof Error ? scheduledResult.reason.message : 'Không tải được lệnh định kỳ',
          }
    );
    setAml(
      amlResult.status === 'fulfilled'
        ? { status: 'ready', data: amlResult.value.content ?? [] }
        : {
            status: 'error',
            message: amlResult.reason instanceof Error ? amlResult.reason.message : 'Không tải được cảnh báo AML',
          }
    );
    setReconciliation(
      reconciliationResult.status === 'fulfilled'
        ? { status: 'ready', data: reconciliationResult.value }
        : {
            status: 'error',
            message:
              reconciliationResult.reason instanceof Error ? reconciliationResult.reason.message : 'Không tải được đối soát',
          }
    );
    setVaultTransfers(
      vaultResult.status === 'fulfilled'
        ? {
            status: 'ready',
            data: Array.isArray(vaultResult.value)
              ? vaultResult.value
              : ((vaultResult.value as { content?: unknown[] })?.content ?? []),
          }
        : {
            status: 'error',
            message:
              vaultResult.reason instanceof Error ? vaultResult.reason.message : 'Không tải được lệnh điều chuyển két',
          }
    );
    setStaffDirectory(
      staffResult.status === 'fulfilled'
        ? { status: 'ready', data: staffResult.value }
        : {
            status: 'error',
            message: staffResult.reason instanceof Error ? staffResult.reason.message : 'Không tải được danh sách cán bộ',
          }
    );
    setSupportTickets(
      supportResult.status === 'fulfilled'
        ? {
            status: 'ready',
            data: Array.isArray(supportResult.value)
              ? supportResult.value
              : ((supportResult.value as { content?: unknown[] })?.content ?? []),
          }
        : {
            status: 'error',
            message: supportResult.reason instanceof Error ? supportResult.reason.message : 'Không tải được ticket hỗ trợ',
          }
    );
    setDisputes(
      disputeResult.status === 'fulfilled'
        ? {
            status: 'ready',
            data: Array.isArray(disputeResult.value)
              ? disputeResult.value
              : (disputeResult.value?.content ?? []),
          }
        : {
            status: 'error',
            message:
              disputeResult.reason instanceof Error ? disputeResult.reason.message : 'Không tải được yêu cầu tra soát',
          }
    );
    setNotificationDlq(
      dlqResult.status === 'fulfilled' && dlqResult.value
        ? { status: 'ready', data: dlqResult.value }
        : {
            status: 'error',
            message:
              dlqResult.status === 'rejected' && dlqResult.reason instanceof Error
                ? dlqResult.reason.message
                : 'Không tải được thống kê DLQ',
          }
    );
    setNotificationHealth(
      healthResult.status === 'fulfilled' && healthResult.value
        ? { status: 'ready', data: healthResult.value }
        : {
            status: 'error',
            message:
              healthResult.status === 'rejected' && healthResult.reason instanceof Error
                ? healthResult.reason.message
                : 'Không tải được trạng thái thông báo',
          }
    );
    setEodReadiness(
      eodReadinessResult.status === 'fulfilled' && eodReadinessResult.value
        ? { status: 'ready', data: eodReadinessResult.value }
        : { status: 'error', message: 'Không tải được trạng thái EOD' }
    );
    setEodChecksum(eodChecksumResult.status === 'fulfilled' ? eodChecksumResult.value : null);
    setPaymentGate(paymentGateResult.status === 'fulfilled' ? paymentGateResult.value : null);
    setResilience(
      resilienceResult.status === 'fulfilled' && resilienceResult.value
        ? { status: 'ready', data: resilienceResult.value }
        : { status: 'error', message: 'Không tải được chỉ số Resilience' }
    );
    const resolvedEkycHealth = ekycHealthResult.status === 'fulfilled' ? ekycHealthResult.value : null;
    const resolvedEkycMetrics = ekycMetricsResult.status === 'fulfilled' ? ekycMetricsResult.value : null;
    setEkycAi(
      resolvedEkycHealth || resolvedEkycMetrics
        ? { status: 'ready', data: { health: resolvedEkycHealth, metrics: resolvedEkycMetrics } }
        : { status: 'error', message: 'Không tải được sức khỏe AI eKYC' }
    );
    setKycApplications(kycAppsResult.status === 'fulfilled' && Array.isArray(kycAppsResult.value) ? kycAppsResult.value : []);
    setAdminAccounts(
      adminAccountsResult.status === 'fulfilled' && Array.isArray(adminAccountsResult.value)
        ? adminAccountsResult.value
        : []
    );
    setChatbotOps(
      chatbotHealthResult.status === 'fulfilled' && chatbotHealthResult.value
        ? { status: 'ready', data: chatbotHealthResult.value }
        : { status: 'error', message: 'Không tải được trạng thái RAG Chatbot' }
    );
    setLastRefresh(new Date());
  }, [amlThreshold, staff, staffBranchFilter, transactionQuery]);

  useEffect(() => {
    void refresh();
  }, [refresh]);

  const executeDueTransfers = async () => {
    if (!staff?.token) return;
    setOperationMessage(null);
    try {
      await postJson<unknown>('/api/v1/payments/scheduled-transfers/execute-due', staff);
      setOperationMessage('Đã gửi yêu cầu chạy các lệnh đến hạn.');
      await refresh();
    } catch (error) {
      setOperationMessage(`Không thể chạy lệnh đến hạn: ${error instanceof Error ? error.message : 'lỗi không xác định'}`);
    }
  };

  const executeDueBills = async () => {
    if (!staff?.token) return;
    setOperationMessage(null);
    const res = await ApiService.executeDueBillSubscriptions(staff);
    if (res.success) {
      setOperationMessage(`Đã quét & trích nợ hóa đơn tự động: ${JSON.stringify(res.data || {})}`);
      await refresh();
    } else {
      setOperationMessage(`Không thể chạy hóa đơn đến hạn: ${res.message || 'lỗi không xác định'}`);
    }
  };

  const closeEndOfDay = async (force: boolean = false) => {
    if (!staff?.token || staff.role !== 'MANAGER') return;
    setEod({ status: 'loading' });
    setOperationMessage(null);
    try {
      const result = await ApiService.closeEndOfDay(staff, force, 'Khóa sổ qua Portal Quản trị');
      if (result.success) {
        setEod({ status: 'ready', data: result.data });
        setOperationMessage(
          `Khóa sổ cuối ngày ${result.data?.valueDate} thành công (${result.data?.status}). Chuyển sang ngày ${result.data?.nextValueDate}.`
        );
        await refresh();
      } else {
        setEod({ status: 'error', message: result.message });
        setOperationMessage(`Lỗi khóa sổ: ${result.message}`);
      }
    } catch (error) {
      setEod({ status: 'error', message: error instanceof Error ? error.message : 'Không thể khóa sổ cuối ngày' });
    }
  };

  const handleDrainOutbox = async () => {
    if (!staff?.token || staff.role !== 'MANAGER') return;
    setOperationMessage(null);
    try {
      const res = await ApiService.drainPaymentOutbox(staff);
      if (res.success) {
        setOperationMessage(`Đã kích hoạt xả Outbox: còn lại ${res.data?.remainingPending ?? 0} sự kiện.`);
        await refresh();
      } else {
        setOperationMessage(res.message || 'Lỗi xả outbox');
      }
    } catch (error) {
      setOperationMessage(`Lỗi xả outbox: ${error instanceof Error ? error.message : 'lỗi không xác định'}`);
    }
  };

  const panelCard = (title: string, state: PanelState<unknown>, detail: React.ReactNode) => (
    <SectionCard
      title={title}
      size="sm"
      actions={
        <StatusBadge
          tone={
            state.status === 'ready'
              ? 'success'
              : state.status === 'error'
                ? 'negative'
                : state.status === 'loading'
                  ? 'info'
                  : 'neutral'
          }
          label={
            state.status === 'ready'
              ? 'LIVE'
              : state.status === 'loading'
                ? 'ĐANG TẢI'
                : state.status === 'error'
                  ? 'LỖI'
                  : 'CHƯA TẢI'
          }
        />
      }
      className="min-h-[150px]"
    >
      {state.status === 'error' ? (
        <p className="text-muted-foreground text-xs">Không có dữ liệu: {state.message}</p>
      ) : (
        detail
      )}
    </SectionCard>
  );

  if (!staff) {
    return (
      <SectionCard title="Trung tâm vận hành" icon={<Layers />}>
        <p className="text-muted-foreground text-sm">Đăng nhập để truy cập trung tâm vận hành.</p>
      </SectionCard>
    );
  }

  const transactionCount = transactions.data?.totalElements ?? transactions.data?.content?.length ?? 0;
  const scheduledCount = scheduled.data?.length ?? 0;
  const amlCount = aml.data?.length ?? 0;
  const pendingVaultTransfers = (vaultTransfers.data ?? []).filter((item) => {
    if (!item || typeof item !== 'object') return false;
    const status = (item as { status?: unknown }).status;
    return typeof status === 'string' && ['PENDING', 'PENDING_APPROVAL'].includes(status.toUpperCase());
  });

  const approveVaultTransfer = async (id: string) => {
    if (staff.role !== 'MANAGER') return;
    setOperationMessage(null);
    try {
      await postJson<unknown>(`/api/v1/cash/vault/transfers/${encodeURIComponent(id)}/approve`, staff);
      setOperationMessage('Đã phê duyệt lệnh điều chuyển két quỹ.');
      await refresh();
    } catch (error) {
      setOperationMessage(
        `Không thể phê duyệt lệnh điều chuyển: ${error instanceof Error ? error.message : 'lỗi không xác định'}`
      );
    }
  };

  const handleCreateVaultTransfer = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!staff) return;
    const amt = Number(vaultAmount);
    if (!Number.isFinite(amt) || amt < 1_000_000) {
      setOperationMessage('Số tiền điều chuyển két quỹ tối thiểu là 1.000.000 VND.');
      return;
    }
    setOperationMessage(null);
    const res = await ApiService.createVaultTransfer(staff, {
      fromBranchId: vaultFromBranch.trim(),
      toBranchId: vaultToBranch.trim(),
      amount: amt,
      currency: 'VND',
      transportStaffName: vaultStaffName.trim() || staff.fullName,
      sealNumber: vaultSeal.trim(),
      note: vaultNote.trim() || undefined,
    });
    if (res.success) {
      setOperationMessage(res.message || 'Đã lập lệnh điều chuyển két quỹ.');
      setShowCreateVault(false);
      await refresh();
    } else {
      setOperationMessage(res.message || 'Lỗi tạo lệnh điều chuyển két quỹ');
    }
  };

  const handleInspectDispute = async (d: DisputeCase) => {
    if (!staff) return;
    const [detail, events] = await Promise.all([
      ApiService.fetchDisputeDetail(staff, d.id),
      ApiService.fetchDisputeEvents(staff, d.id),
    ]);
    setDisputeDetail({ caseItem: detail || d, events });
  };

  const confirmAssignDispute = async (note?: string) => {
    if (!staff || !disputeAssignTarget) return;
    const res = await ApiService.assignDispute(
      staff,
      disputeAssignTarget.id,
      staff.id,
      note || `Phân công xử lý cho ${staff.username}`
    );
    if (res.success) {
      setOperationMessage(`Đã phân công tra soát #${disputeAssignTarget.id.substring(0, 8)} cho ${staff.username}.`);
      setDisputeAssignTarget(null);
      await refresh();
    } else {
      setOperationMessage(res.message || 'Không thể phân công tra soát');
    }
  };

  const openEditStaff = (member: StaffMember) => {
    setEditStaffTarget(member);
    setEditStaffFullName(member.fullName || '');
    setEditStaffEmail(member.email || '');
    setEditStaffRole(member.role || 'TELLER');
    setEditStaffBranch(member.branchId || 'BR_Q1');
  };

  const handleSaveStaffEdit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!staff || !editStaffTarget) return;
    const res = await ApiService.updateStaffMember(staff, editStaffTarget.id, {
      fullName: editStaffFullName.trim(),
      email: editStaffEmail.trim(),
      role: editStaffRole,
      branchId: editStaffBranch.trim(),
    });
    if (res.success) {
      setOperationMessage(`Đã cập nhật thông tin cán bộ @${editStaffTarget.username}.`);
      setEditStaffTarget(null);
      await refresh();
    } else {
      setOperationMessage(res.message || 'Cập nhật cán bộ thất bại');
    }
  };

  const updateSupportTicket = async (id: string, action: 'resolve' | 'close') => {
    if (staff.role !== 'MANAGER') return;
    setOperationMessage(null);
    try {
      const suffix =
        action === 'resolve' ? `?resolutionNotes=${encodeURIComponent('Đã xử lý bởi Trung tâm vận hành')}` : '';
      await postJson<unknown>(`/api/v1/support/tickets/${encodeURIComponent(id)}/${action}${suffix}`, staff);
      setOperationMessage(action === 'resolve' ? 'Đã đánh dấu ticket đã giải quyết.' : 'Đã đóng ticket.');
      await refresh();
    } catch (error) {
      setOperationMessage(
        `Không thể cập nhật ticket: ${error instanceof Error ? error.message : 'lỗi không xác định'}`
      );
    }
  };

  const handleResolveDispute = async (id: string, action: 'REFUND' | 'REJECT') => {
    if (!staff?.token || staff.role !== 'MANAGER') return;
    setOperationMessage(null);
    try {
      const res = await ApiService.resolveDispute(
        staff,
        id,
        action,
        action === 'REFUND' ? 'Quản lý duyệt hoàn tiền qua Trung tâm vận hành' : 'Quản lý từ chối tra soát'
      );
      if (res.success) {
        setOperationMessage(
          action === 'REFUND' ? 'Đã duyệt hoàn tiền và đảo bút toán thành công.' : 'Đã từ chối tra soát.'
        );
        await refresh();
      } else {
        setOperationMessage(res.message || 'Lỗi xử lý tra soát');
      }
    } catch (error) {
      setOperationMessage(`Lỗi xử lý tra soát: ${error instanceof Error ? error.message : 'lỗi không xác định'}`);
    }
  };

  const handleManualReversal = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!staff?.token || staff.role !== 'MANAGER') return;
    if (!manualRevTxId.trim() || !manualRevReason.trim()) {
      setOperationMessage('Vui lòng nhập đầy đủ mã giao dịch và lý do đảo bút toán.');
      return;
    }
    setOperationMessage(null);
    try {
      const res = await ApiService.executeManualReversal(staff, manualRevTxId.trim(), manualRevReason.trim());
      if (res.success) {
        setOperationMessage(`Đảo bút toán thành công cho GD #${manualRevTxId}. Tiền đã hoàn về ví nguồn.`);
        setManualRevTxId('');
        setManualRevReason('');
        await refresh();
      } else {
        setOperationMessage(res.message || 'Lỗi đảo bút toán');
      }
    } catch (error) {
      setOperationMessage(`Lỗi đảo bút toán: ${error instanceof Error ? error.message : 'lỗi không xác định'}`);
    }
  };

  const handleRetryDlq = async () => {
    if (!staff?.token || staff.role !== 'MANAGER') return;
    setOperationMessage(null);
    try {
      const res = await ApiService.retryNotificationDlq(staff, 50);
      if (res.success) {
        setOperationMessage(`Đã retry DLQ thành công: chuyển ${res.data?.requeued ?? 0} tin về hàng đợi chính.`);
        await refresh();
      } else {
        setOperationMessage(res.message || 'Lỗi retry DLQ');
      }
    } catch (e: any) {
      setOperationMessage(`Lỗi retry DLQ: ${e.message}`);
    }
  };

  const confirmPurgeDlq = async () => {
    if (!staff?.token || staff.role !== 'MANAGER') return;
    setOperationMessage(null);
    try {
      const res = await ApiService.purgeNotificationDlq(staff);
      if (res.success) {
        setOperationMessage('Đã dọn sạch hàng đợi Dead Letter Queue.');
        await refresh();
      } else {
        setOperationMessage(res.message || 'Lỗi dọn sạch DLQ');
      }
    } catch (e: any) {
      setOperationMessage(`Lỗi dọn sạch DLQ: ${e.message}`);
    }
  };

  const handleSendTestPush = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!staff?.token || staff.role !== 'MANAGER') return;
    if (!testPushRecipient.trim() || !testPushMessage.trim()) {
      setOperationMessage('Vui lòng nhập mã người nhận và nội dung thông báo kiểm thử.');
      return;
    }
    setOperationMessage(null);
    try {
      const res = await ApiService.sendTestNotification(staff, {
        recipientId: testPushRecipient.trim(),
        title: testPushTitle.trim(),
        message: testPushMessage.trim(),
        channel: 'ALL',
      });
      if (res.success) {
        setOperationMessage(
          `Đã gửi thông báo kiểm thử tới ${testPushRecipient}: FCM=${res.data?.fcmResult}, WebSocket=${res.data?.wsResult}`
        );
        setTestPushMessage('');
      } else {
        setOperationMessage(res.message || 'Lỗi gửi thông báo kiểm thử');
      }
    } catch (e: any) {
      setOperationMessage(`Lỗi gửi thông báo: ${e.message}`);
    }
  };

  const handleCreateStaff = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!staff?.token || staff.role !== 'MANAGER') return;
    if (!newStaffUsername.trim() || !newStaffFullName.trim() || !newStaffPhone.trim() || !newStaffEmail.trim()) {
      setOperationMessage('Vui lòng điền đầy đủ thông tin cán bộ.');
      return;
    }
    setOperationMessage(null);
    try {
      const res = await ApiService.createStaffMember(staff, {
        username: newStaffUsername.trim(),
        fullName: newStaffFullName.trim(),
        phoneNumber: newStaffPhone.trim(),
        email: newStaffEmail.trim(),
        role: newStaffRole,
        branchId: newStaffBranch.trim(),
        initialPassword: newStaffPassword.trim(),
      });
      if (res.success) {
        setOperationMessage(`Tạo cán bộ ${res.data?.username} (${res.data?.role}) thành công.`);
        setShowCreateStaff(false);
        setNewStaffUsername('');
        setNewStaffFullName('');
        setNewStaffPhone('');
        setNewStaffEmail('');
        await refresh();
      } else {
        setOperationMessage(res.message || 'Lỗi tạo mới cán bộ');
      }
    } catch (error: any) {
      setOperationMessage(`Lỗi tạo cán bộ: ${error.message}`);
    }
  };

  const handleToggleLockStaff = async (targetStaff: StaffMember) => {
    if (!staff?.token || staff.role !== 'MANAGER') return;
    if (targetStaff.status === 'ACTIVE') {
      setLockStaffTarget(targetStaff);
      return;
    }
    setOperationMessage(null);
    try {
      const res = await ApiService.unlockStaffMember(staff, targetStaff.id);
      if (res.success) {
        setOperationMessage(`Đã mở khóa tài khoản cán bộ ${targetStaff.username}.`);
        await refresh();
      } else {
        setOperationMessage(res.message || 'Lỗi mở khóa cán bộ');
      }
    } catch (error: any) {
      setOperationMessage(`Lỗi xử lý tài khoản: ${error.message}`);
    }
  };

  const confirmLockStaff = async (reason?: string) => {
    if (!staff?.token || staff.role !== 'MANAGER' || !lockStaffTarget || !reason) return;
    setOperationMessage(null);
    try {
      const res = await ApiService.lockStaffMember(staff, lockStaffTarget.id, reason);
      if (res.success) {
        setOperationMessage(`Đã khóa tài khoản cán bộ ${lockStaffTarget.username}.`);
        await refresh();
      } else {
        setOperationMessage(res.message || 'Lỗi khóa tài khoản cán bộ');
      }
    } catch (error: any) {
      setOperationMessage(`Lỗi xử lý tài khoản: ${error.message}`);
    }
  };

  const confirmResetStaffPassword = async (newPass?: string) => {
    if (!staff?.token || staff.role !== 'MANAGER' || !resetPassTarget || !newPass) return;
    setOperationMessage(null);
    try {
      const res = await ApiService.resetStaffPassword(staff, resetPassTarget.id, newPass);
      if (res.success) {
        setOperationMessage(`Đặt lại mật khẩu thành công cho cán bộ ${resetPassTarget.username}.`);
      } else {
        setOperationMessage(res.message || 'Lỗi đặt lại mật khẩu');
      }
    } catch (error: any) {
      setOperationMessage(`Lỗi đặt lại mật khẩu: ${error.message}`);
    }
  };

  const handleDownloadReport = async (endpointUrl: string, filename: string, reportName: string) => {
    if (!staff?.token) return;
    setExportingReport(reportName);
    setOperationMessage(null);
    try {
      const res = await ApiService.downloadExportFile(staff, endpointUrl, filename);
      if (res.success) {
        setOperationMessage(`Đã xuất và tải xuống thành công báo cáo "${reportName}".`);
      } else {
        setOperationMessage(res.message || `Lỗi tải báo cáo "${reportName}"`);
      }
    } catch (e: any) {
      setOperationMessage(`Lỗi xuất báo cáo: ${e.message}`);
    } finally {
      setExportingReport(null);
    }
  };

  return (
    <div className="flex flex-col gap-4">
      <SectionCard
        title="Trung tâm vận hành hệ thống"
        description={`Dữ liệu thật theo quyền ${staff.role} · ${staff.branchName || staff.branchId}${
          lastRefresh ? ` · Cập nhật lúc ${lastRefresh.toLocaleTimeString('vi-VN')}` : ''
        }`}
        icon={<Layers />}
        actions={
          <Button type="button" variant="outline" size="sm" onClick={() => void refresh()}>
            <RefreshCw />
            Làm mới
          </Button>
        }
      >
        <div className="grid grid-cols-1 items-end gap-3 sm:grid-cols-[1fr_1fr_auto]">
          <Field label="Wallet ID">
            <Input
              value={transactionQuery}
              onChange={(event) => setTransactionQuery(event.target.value)}
              placeholder="Nhập wallet ID để tra cứu"
              className="font-mono text-xs"
            />
          </Field>
          <Field label="Ngưỡng AML (VND)">
            <Input
              inputMode="numeric"
              value={amlThreshold}
              onChange={(event) => setAmlThreshold(event.target.value)}
              className="font-mono text-xs"
            />
          </Field>
          <Button type="button" variant="outline" onClick={() => void refresh()}>
            <Filter />
            Áp dụng bộ lọc
          </Button>
        </div>

        {operationMessage ? (
          <Alert>
            <AlertCircle />
            <AlertDescription>{operationMessage}</AlertDescription>
          </Alert>
        ) : null}

        <div className="flex flex-wrap items-center gap-1.5 border-t pt-3">
          {(
            [
              ['ALL', 'Tất cả'],
              ['CHARTS', 'Biểu đồ & KPI'],
              ['EOD_TX', 'Giao dịch & EOD'],
              ['STAFF_VAULT', 'Nhân sự & Quỹ'],
              ['SUPPORT_DISPUTE', 'Tra soát & Hỗ trợ'],
              ['INFRA_AI', 'Hạ tầng & AI'],
            ] as const
          ).map(([key, label]) => (
            <Button
              key={key}
              type="button"
              size="xs"
              variant={activeSection === key ? 'default' : 'outline'}
              onClick={() => setActiveSection(key)}
            >
              {label}
            </Button>
          ))}
        </div>
      </SectionCard>

      {(activeSection === 'ALL' || activeSection === 'CHARTS') ? (
        <AdminChartsSection
          transactions={transactions.data?.content ?? []}
          transactionTotalCount={transactionCount}
          amlAlerts={aml.data ?? []}
          scheduledTransfers={scheduled.data ?? []}
          disputes={disputes.data ?? []}
          supportTickets={supportTickets.data ?? []}
          vaultTransfers={vaultTransfers.data ?? []}
          staffMembers={staffDirectory.data ?? []}
          eodBalanced={Boolean(reconciliation.data?.balanced)}
          eodReadyToClose={Boolean(eodReadiness.data?.readyToClose)}
          eodMakerCheckerPending={Number(eodReadiness.data?.makerCheckerPending ?? 0)}
          eodOutboxPending={Number(eodReadiness.data?.outboxPending ?? 0)}
          resilience={resilience.data}
          ekycHealth={ekycAi.data?.health ?? null}
          ekycMetrics={ekycAi.data?.metrics ?? null}
          kycApplications={kycApplications}
          adminAccounts={adminAccounts}
          notificationDlq={notificationDlq.data}
        />
      ) : null}

      {(activeSection === 'ALL' || activeSection === 'EOD_TX') ? (
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3">
        {panelCard(
          'Tra cứu giao dịch',
          transactions,
          <strong className="text-lg font-semibold tabular-nums">{transactionCount} giao dịch trong trang hiện tại</strong>
        )}
        {panelCard(
          'Cảnh báo AML/PCRT',
          aml,
          <strong className="text-lg font-semibold tabular-nums">{amlCount} giao dịch giá trị lớn cần rà soát</strong>
        )}
        {panelCard(
          'Lệnh chuyển định kỳ',
          scheduled,
          <strong className="text-lg font-semibold tabular-nums">{scheduledCount} lệnh đang được theo dõi</strong>
        )}
      </div>
      ) : null}

      <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
        {(activeSection === 'ALL' || activeSection === 'EOD_TX') ? (
          <>
        {panelCard(
          'Điều hành lệnh đến hạn',
          scheduled,
          <div className="flex flex-col items-start gap-3">
            <p className="text-muted-foreground text-xs">
              Chỉ kích hoạt job backend, không tạo giao dịch trực tiếp trên trình duyệt.
            </p>
            <div className="flex flex-wrap gap-2">
              <Button type="button" variant="outline" size="sm" onClick={() => void executeDueTransfers()}>
                Chạy lệnh đến hạn
              </Button>
              <Button type="button" variant="outline" size="sm" onClick={() => void executeDueBills()}>
                Chạy hóa đơn đến hạn
              </Button>
            </div>
          </div>
        )}

        {panelCard(
          'Khóa sổ cuối ngày (EOD / COB Gates)',
          reconciliation,
          <div className="flex flex-col gap-3">
            <div className="flex flex-wrap gap-1.5">
              <StatusBadge
                tone={reconciliation.data?.balanced ? 'success' : 'negative'}
                label={`Cân đối kép: ${reconciliation.data?.balanced ? 'KHỚP' : 'LỆCH'}`}
              />
              <StatusBadge
                tone={eodReadiness.data?.accountChecksumValid ? 'success' : 'negative'}
                label={`Checksum TK: ${eodReadiness.data?.accountChecksumValid ? 'KHỚP' : 'LỆCH'}`}
              />
              <StatusBadge
                tone={eodReadiness.data?.makerCheckerPending === 0 ? 'success' : 'warning'}
                label={`Duyệt MC: ${eodReadiness.data?.makerCheckerPending ?? 0} chờ`}
              />
              <StatusBadge
                tone={eodReadiness.data?.outboxPending === 0 ? 'success' : 'warning'}
                label={`Outbox: ${eodReadiness.data?.outboxPending ?? 0} tồn`}
              />
            </div>

            {eodChecksum || paymentGate ? (
              <div className="rounded-md border bg-muted/30 p-2 font-mono text-[11px] text-muted-foreground">
                {eodChecksum ? (
                  <div>
                    Checksum chi tiết: {eodChecksum.validAccountsCount}/{eodChecksum.totalAccountsChecked} TK hợp lệ
                    {eodChecksum.corruptedAccountsCount > 0 ? ` (${eodChecksum.corruptedAccountsCount} lệch)` : ''}
                  </div>
                ) : null}
                {paymentGate ? (
                  <div>
                    Payment EOD Gate: {String(paymentGate.gateStatus || paymentGate.overallStatus || ((paymentGate.canCloseEod ?? paymentGate.readyToClose) ? 'CLEARED' : 'PENDING'))} (MC: {String(paymentGate.pendingMakerCheckerTotal ?? paymentGate.makerCheckerPending ?? 0)}, Outbox: {String(paymentGate.pendingOutboxCount ?? paymentGate.outboxPending ?? 0)})
                  </div>
                ) : null}
              </div>
            ) : null}

            {eodReadiness.data?.blockingReasons && eodReadiness.data.blockingReasons.length > 0 ? (
              <div className="rounded-md border border-amber-500/30 bg-amber-500/10 p-2.5 text-amber-700 text-xs dark:text-amber-300">
                <div className="font-semibold">Cảnh báo cổng kiểm soát:</div>
                <ul className="mt-1 list-disc pl-4">
                  {eodReadiness.data.blockingReasons.slice(0, 3).map((r: string, idx: number) => (
                    <li key={idx}>{r}</li>
                  ))}
                </ul>
              </div>
            ) : null}

            {staff.role === 'MANAGER' ? (
              <div className="flex flex-wrap gap-2">
                {eodReadiness.data?.outboxPending > 0 ? (
                  <Button type="button" variant="outline" size="xs" onClick={() => void handleDrainOutbox()}>
                    Xả Outbox
                  </Button>
                ) : null}
                <Button
                  type="button"
                  variant="outline"
                  size="xs"
                  onClick={() => void closeEndOfDay(false)}
                  disabled={Boolean(eodReadiness.data && !eodReadiness.data.readyToClose)}
                >
                  Khóa sổ cuối ngày
                </Button>
                {eodReadiness.data && !eodReadiness.data.readyToClose && reconciliation.data?.balanced ? (
                  <Button type="button" variant="destructive" size="xs" onClick={() => void closeEndOfDay(true)}>
                    Khóa sổ cưỡng chế (Force)
                  </Button>
                ) : null}
              </div>
            ) : null}

            {eod.status === 'ready' ? (
              <p className="text-muted-foreground text-xs">
                Khóa sổ gần nhất: #{String(eod.data?.eodBatchId)} ({String(eod.data?.status)})
              </p>
            ) : null}
            {eod.status === 'error' ? <p className="text-destructive text-xs">Lỗi: {eod.message}</p> : null}
          </div>
        )}
          </>
        ) : null}

        {(activeSection === 'ALL' || activeSection === 'SUPPORT_DISPUTE') ? panelCard(
          'Tra soát & Đảo bút toán / Hoàn tiền',
          disputes,
          <div className="flex flex-col gap-3">
            <strong className="text-sm">{disputes.data?.length ?? 0} yêu cầu tra soát</strong>
            {disputes.data && disputes.data.length > 0 ? (
              <div className="flex max-h-52 flex-col gap-2 overflow-y-auto">
                {disputes.data.slice(0, 5).map((d) => (
                  <div key={d.id} className="rounded-lg border p-2.5 text-xs">
                    <div className="flex items-center justify-between font-semibold">
                      <span className="font-mono">GD #{d.transactionId?.substring(0, 8)}...</span>
                      <StatusBadge status={d.status} />
                    </div>
                    <div className="mt-1 text-muted-foreground">
                      Số tiền: {new Intl.NumberFormat('vi-VN').format(d.refundAmount)} đ · {d.reason}
                    </div>
                    <div className="mt-2 flex flex-wrap gap-1.5">
                      <Button
                        type="button"
                        variant="outline"
                        size="xs"
                        onClick={() => void handleInspectDispute(d)}
                      >
                        Chi tiết &amp; Log
                      </Button>
                      {(d.status === 'OPEN' || d.status === 'UNDER_REVIEW') ? (
                        <Button
                          type="button"
                          variant="outline"
                          size="xs"
                          onClick={() => setDisputeAssignTarget(d)}
                        >
                          Phân công tôi
                        </Button>
                      ) : null}
                      {(d.status === 'OPEN' || d.status === 'UNDER_REVIEW') && staff.role === 'MANAGER' ? (
                        <>
                          <Button
                            type="button"
                            size="xs"
                            onClick={() => void handleResolveDispute(d.id, 'REFUND')}
                          >
                            Duyệt hoàn tiền
                          </Button>
                          <Button
                            type="button"
                            variant="destructive"
                            size="xs"
                            onClick={() => void handleResolveDispute(d.id, 'REJECT')}
                          >
                            Từ chối
                          </Button>
                        </>
                      ) : null}
                    </div>
                  </div>
                ))}
              </div>
            ) : null}

            {staff.role === 'MANAGER' ? (
              <form onSubmit={handleManualReversal} className="flex flex-col gap-2 border-t pt-3">
                <div className="text-xs font-semibold">Đảo bút toán trực tiếp (Manual Reversal):</div>
                <Input
                  placeholder="Mã Transaction ID"
                  value={manualRevTxId}
                  onChange={(e) => setManualRevTxId(e.target.value)}
                  className="h-8 font-mono text-xs"
                />
                <Input
                  placeholder="Lý do đảo bút toán / hoàn tiền"
                  value={manualRevReason}
                  onChange={(e) => setManualRevReason(e.target.value)}
                  className="h-8 text-xs"
                />
                <Button type="submit" variant="outline" size="xs" className="w-fit">
                  Thực hiện Đảo bút toán
                </Button>
              </form>
            ) : null}
          </div>
        ) : null}

        {(activeSection === 'ALL' || activeSection === 'STAFF_VAULT') ? (
          <>
        {panelCard(
          'Điều chuyển két quỹ',
          vaultTransfers,
          <div className="flex flex-col gap-3">
            <div className="flex items-center justify-between gap-2">
              <strong className="text-sm">{vaultTransfers.data?.length ?? 0} lệnh trong chi nhánh</strong>
              <Button
                type="button"
                variant="outline"
                size="xs"
                onClick={() => setShowCreateVault(!showCreateVault)}
              >
                {showCreateVault ? 'Đóng form' : '+ Lập lệnh CIT'}
              </Button>
            </div>
            {showCreateVault ? (
              <form onSubmit={handleCreateVaultTransfer} className="flex flex-col gap-2 rounded-lg border bg-muted/40 p-3">
                <div className="grid grid-cols-1 gap-2 sm:grid-cols-2">
                  <Input
                    className="h-8 text-xs font-mono"
                    placeholder="Từ chi nhánh (BR_Q1)"
                    value={vaultFromBranch}
                    onChange={(e) => setVaultFromBranch(e.target.value)}
                  />
                  <Input
                    className="h-8 text-xs font-mono"
                    placeholder="Đến chi nhánh (BR_HK)"
                    value={vaultToBranch}
                    onChange={(e) => setVaultToBranch(e.target.value)}
                  />
                  <Input
                    className="h-8 text-xs font-mono"
                    type="number"
                    min={1000000}
                    placeholder="Số tiền (>= 1.000.000)"
                    value={vaultAmount}
                    onChange={(e) => setVaultAmount(e.target.value)}
                  />
                  <Input
                    className="h-8 text-xs"
                    placeholder="Cán bộ áp tải"
                    value={vaultStaffName}
                    onChange={(e) => setVaultStaffName(e.target.value)}
                  />
                  <Input
                    className="h-8 text-xs font-mono"
                    placeholder="Số niêm phong Seal"
                    value={vaultSeal}
                    onChange={(e) => setVaultSeal(e.target.value)}
                  />
                  <Input
                    className="h-8 text-xs"
                    placeholder="Ghi chú"
                    value={vaultNote}
                    onChange={(e) => setVaultNote(e.target.value)}
                  />
                </div>
                <Button type="submit" size="xs" className="w-fit">
                  Tạo lệnh điều chuyển CIT
                </Button>
              </form>
            ) : null}
            {pendingVaultTransfers.length > 0 ? (
              <div className="flex flex-col gap-2">
                <p className="text-muted-foreground text-xs">{pendingVaultTransfers.length} lệnh đang chờ duyệt.</p>
                <div className="flex flex-wrap gap-1.5">
                  {staff.role === 'MANAGER' &&
                    pendingVaultTransfers.map((item) => {
                      const record = item as { id?: unknown; orderCode?: unknown };
                      const id = typeof record.id === 'string' ? record.id : '';
                      if (!id) return null;
                      return (
                        <Button
                          key={id}
                          type="button"
                          variant="outline"
                          size="xs"
                          onClick={() => void approveVaultTransfer(id)}
                        >
                          Duyệt {typeof record.orderCode === 'string' ? record.orderCode : id}
                        </Button>
                      );
                    })}
                </div>
              </div>
            ) : null}
          </div>
        )}

        {panelCard(
          'Quản trị Nhân sự chi nhánh (Staff IAM)',
          staffDirectory,
          <div className="flex flex-col gap-3">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <strong className="text-sm">{staffDirectory.data?.length ?? 0} cán bộ hệ thống</strong>
              <div className="flex items-center gap-1.5">
                <Select value={staffBranchFilter} onValueChange={setStaffBranchFilter}>
                  <SelectTrigger size="sm" className="w-32 text-xs">
                    <SelectValue />
                  </SelectTrigger>
                  <SelectContent>
                    <SelectItem value="ALL">Mọi chi nhánh</SelectItem>
                    <SelectItem value="BR_Q1">BR_Q1</SelectItem>
                    <SelectItem value="BR_HK">BR_HK</SelectItem>
                    <SelectItem value="BR_TB">BR_TB</SelectItem>
                  </SelectContent>
                </Select>
                {staff.role === 'MANAGER' ? (
                  <Button
                    type="button"
                    variant="outline"
                    size="xs"
                    onClick={() => setShowCreateStaff(!showCreateStaff)}
                  >
                    {showCreateStaff ? 'Đóng form' : '+ Thêm cán bộ'}
                  </Button>
                ) : null}
              </div>
            </div>

            {showCreateStaff && staff.role === 'MANAGER' ? (
              <form onSubmit={handleCreateStaff} className="flex flex-col gap-2 rounded-lg border bg-muted/40 p-3">
                <div className="text-xs font-semibold">Thêm cán bộ mới:</div>
                <div className="grid grid-cols-1 gap-2 sm:grid-cols-2">
                  <Input
                    className="h-8 text-xs"
                    placeholder="Username"
                    value={newStaffUsername}
                    onChange={(e) => setNewStaffUsername(e.target.value)}
                  />
                  <Input
                    className="h-8 text-xs"
                    placeholder="Họ và tên"
                    value={newStaffFullName}
                    onChange={(e) => setNewStaffFullName(e.target.value)}
                  />
                  <Input
                    className="h-8 text-xs"
                    placeholder="Số điện thoại"
                    value={newStaffPhone}
                    onChange={(e) => setNewStaffPhone(e.target.value)}
                  />
                  <Input
                    className="h-8 text-xs"
                    placeholder="Email"
                    value={newStaffEmail}
                    onChange={(e) => setNewStaffEmail(e.target.value)}
                  />
                  <Select value={newStaffRole} onValueChange={setNewStaffRole}>
                    <SelectTrigger size="sm" className="w-full text-xs">
                      <SelectValue />
                    </SelectTrigger>
                    <SelectContent>
                      <SelectItem value="TELLER">TELLER (Giao dịch viên)</SelectItem>
                      <SelectItem value="MANAGER">MANAGER (Kiểm soát viên / Quản lý)</SelectItem>
                      <SelectItem value="ADMIN">ADMIN (Quản trị viên)</SelectItem>
                    </SelectContent>
                  </Select>
                  <Input
                    className="h-8 text-xs"
                    placeholder="Chi nhánh (BR_Q1, BR_HK...)"
                    value={newStaffBranch}
                    onChange={(e) => setNewStaffBranch(e.target.value)}
                  />
                </div>
                <Button type="submit" size="xs" className="w-fit">
                  Lưu cán bộ
                </Button>
              </form>
            ) : null}

            {staffDirectory.data && staffDirectory.data.length > 0 ? (
              <div className="flex max-h-56 flex-col gap-1.5 overflow-y-auto">
                {staffDirectory.data.map((item) => (
                  <div
                    key={item.id}
                    className="flex flex-wrap items-center justify-between gap-2 rounded-md border px-2.5 py-2 text-xs"
                  >
                    <div>
                      <div className="font-semibold">
                        {item.fullName || item.username} (@{item.username})
                      </div>
                      <div className="text-muted-foreground">
                        {item.role} · Chi nhánh: {item.branchId}
                      </div>
                    </div>
                    <div className="flex items-center gap-1.5">
                      <StatusBadge status={item.status} />
                      {staff.role === 'MANAGER' ? (
                        <Button
                          type="button"
                          variant="outline"
                          size="xs"
                          onClick={() => openEditStaff(item)}
                        >
                          Sửa
                        </Button>
                      ) : null}
                      {staff.role === 'MANAGER' && item.id !== staff.id ? (
                        <>
                          <Button
                            type="button"
                            variant={item.status === 'ACTIVE' ? 'destructive' : 'outline'}
                            size="xs"
                            onClick={() => void handleToggleLockStaff(item)}
                          >
                            {item.status === 'ACTIVE' ? 'Khóa' : 'Mở'}
                          </Button>
                          <Button
                            type="button"
                            variant="outline"
                            size="xs"
                            onClick={() => setResetPassTarget(item)}
                          >
                            Reset MK
                          </Button>
                        </>
                      ) : null}
                    </div>
                  </div>
                ))}
              </div>
            ) : null}
          </div>
        )}
          </>
        ) : null}

        {(activeSection === 'ALL' || activeSection === 'SUPPORT_DISPUTE') ? panelCard(
          'Ticket hỗ trợ',
          supportTickets,
          <div className="flex flex-col gap-2">
            <strong className="text-sm">{supportTickets.data?.length ?? 0} ticket toàn hệ thống</strong>
            {staff.role === 'MANAGER' &&
              supportTickets.data &&
              supportTickets.data.slice(0, 5).map((item) => {
                const record = item as { id?: unknown; status?: unknown; subject?: unknown };
                const id = typeof record.id === 'string' ? record.id : '';
                if (!id) return null;
                const status = typeof record.status === 'string' ? record.status.toUpperCase() : '';
                return (
                  <div key={id} className="flex flex-wrap items-center justify-between gap-2 rounded-md border p-2 text-xs">
                    <span className="font-medium">
                      {typeof record.subject === 'string' ? record.subject : id} · {status || 'OPEN'}
                    </span>
                    {status !== 'CLOSED' ? (
                      <div className="flex gap-1.5">
                        {status !== 'RESOLVED' ? (
                          <Button
                            type="button"
                            variant="outline"
                            size="xs"
                            onClick={() => void updateSupportTicket(id, 'resolve')}
                          >
                            Giải quyết
                          </Button>
                        ) : null}
                        <Button
                          type="button"
                          variant="outline"
                          size="xs"
                          onClick={() => void updateSupportTicket(id, 'close')}
                        >
                          Đóng
                        </Button>
                      </div>
                    ) : null}
                  </div>
                );
              })}
          </div>
        ) : null}

        {(activeSection === 'ALL' || activeSection === 'INFRA_AI') ? (() => {
          const dlqData = notificationDlq.data as (NotificationDlqStats & { dlqQueue?: string; mainQueue?: string; dlqMessageCount?: number }) | undefined;
          const dlqCount = dlqData?.dlqMessageCount ?? dlqData?.messageCount ?? 0;
          const dlqName = dlqData?.dlqQueue || dlqData?.dlqQueueName || 'notification.events.dlq';
          const mainName = dlqData?.mainQueue || dlqData?.mainQueueName || 'notification.events.queue';
          return panelCard(
          'Hàng đợi thông báo (DLQ & RabbitMQ)',
          notificationDlq,
          <div className="flex flex-col gap-2.5">
            <div className="flex items-center justify-between text-xs">
              <span>
                DLQ: <strong className="font-mono">{dlqName}</strong>
              </span>
              <StatusBadge
                tone={dlqCount > 0 ? 'negative' : 'success'}
                label={`${dlqCount} tin lỗi`}
              />
            </div>
            <div className="text-muted-foreground text-xs">
              Queue chính: <span className="font-mono">{mainName}</span> (
              {dlqData?.mainQueueMessageCount ?? 0} tin)
            </div>
            {staff.role === 'MANAGER' ? (
              <div className="flex flex-wrap gap-2 pt-1">
                <Button
                  type="button"
                  variant="outline"
                  size="xs"
                  onClick={() => void handleRetryDlq()}
                  disabled={!dlqCount}
                >
                  Retry DLQ (50 tin)
                </Button>
                <Button
                  type="button"
                  variant="destructive"
                  size="xs"
                  onClick={() => setPurgeDlqOpen(true)}
                  disabled={!dlqCount}
                >
                  Xóa sạch DLQ
                </Button>
              </div>
            ) : null}
          </div>
        );
        })() : null}

        {(activeSection === 'ALL' || activeSection === 'INFRA_AI') ? panelCard(
          'Hạ tầng thông báo & Test Push',
          notificationHealth,
          <div className="flex flex-col gap-3">
            <div className="flex flex-wrap gap-1.5">
              <StatusBadge
                tone={notificationHealth.data?.websocket?.status === 'UP' ? 'success' : 'negative'}
                label={`WS: ${notificationHealth.data?.websocket?.status || 'UNKNOWN'}`}
              />
              <StatusBadge
                tone={notificationHealth.data?.fcm?.status === 'UP' ? 'success' : 'info'}
                label={`FCM: ${notificationHealth.data?.fcm?.status || 'OFFLINE'}`}
              />
              <StatusBadge
                tone={notificationHealth.data?.rabbitmq?.status === 'UP' ? 'success' : 'negative'}
                label={`RabbitMQ: ${notificationHealth.data?.rabbitmq?.status || 'UNKNOWN'}`}
              />
              <StatusBadge
                tone={notificationHealth.data?.kafka?.status === 'UP' ? 'success' : 'negative'}
                label={`Kafka: ${notificationHealth.data?.kafka?.status || 'UNKNOWN'}`}
              />
            </div>
            <div className="text-muted-foreground text-xs">
              Thiết bị kích hoạt (FCM tokens):{' '}
              <strong>
                {notificationHealth.data?.activeDeviceTokens ??
                  (notificationHealth.data?.fcm as { registeredDeviceTokens?: number } | undefined)
                    ?.registeredDeviceTokens ??
                  0}
              </strong>
            </div>
            {staff.role === 'MANAGER' ? (
              <form onSubmit={handleSendTestPush} className="flex flex-col gap-2 border-t pt-3">
                <div className="text-xs font-semibold">Gửi thông báo kiểm thử (Diagnostic Test):</div>
                <Input
                  className="h-8 font-mono text-xs"
                  placeholder="Mã User / Customer ID"
                  value={testPushRecipient}
                  onChange={(e) => setTestPushRecipient(e.target.value)}
                />
                <Input
                  className="h-8 text-xs"
                  placeholder="Tiêu đề thông báo"
                  value={testPushTitle}
                  onChange={(e) => setTestPushTitle(e.target.value)}
                />
                <Input
                  className="h-8 text-xs"
                  placeholder="Nội dung kiểm thử"
                  value={testPushMessage}
                  onChange={(e) => setTestPushMessage(e.target.value)}
                />
                <Button type="submit" variant="outline" size="xs" className="w-fit">
                  Phát tin chẩn đoán
                </Button>
              </form>
            ) : null}
          </div>
        ) : null}

        {(activeSection === 'ALL' || activeSection === 'EOD_TX') ? panelCard(
          'Trung tâm Báo cáo & Xuất dữ liệu Kế toán',
          { status: exportingReport ? 'loading' : 'ready' },
          <div className="flex flex-col gap-3">
            <p className="text-muted-foreground text-xs">
              Xuất chứng từ kế toán, sổ phụ giao dịch và báo cáo kiểm toán phục vụ đối soát định kỳ.
            </p>
            <div className="grid grid-cols-1 gap-2 sm:grid-cols-2">
              <Button
                type="button"
                variant="outline"
                size="sm"
                onClick={() =>
                  void handleDownloadReport(
                    transactionQuery.trim()
                      ? `/api/v1/transactions/export/pdf?walletId=${encodeURIComponent(transactionQuery.trim())}`
                      : '/api/v1/transactions/export/pdf',
                    `statement-${transactionQuery.trim() || 'all'}.pdf`,
                    'Sổ phụ giao dịch PDF'
                  )
                }
                disabled={Boolean(exportingReport)}
              >
                <FileText /> Sổ phụ GD (PDF)
              </Button>
              <Button
                type="button"
                variant="outline"
                size="sm"
                onClick={() =>
                  void handleDownloadReport(
                    transactionQuery.trim()
                      ? `/api/v1/transactions/export/csv?walletId=${encodeURIComponent(transactionQuery.trim())}`
                      : '/api/v1/transactions/export/csv',
                    `statement-${transactionQuery.trim() || 'all'}.csv`,
                    'Sao kê giao dịch CSV'
                  )
                }
                disabled={Boolean(exportingReport)}
              >
                <BarChart3 /> Sao kê GD (CSV)
              </Button>
              <Button
                type="button"
                variant="outline"
                size="sm"
                onClick={() =>
                  void handleDownloadReport(
                    '/api/v1/ledger/reports/journal-entries/export',
                    `journal-entries-${new Date().toISOString().slice(0, 10)}.csv`,
                    'Bút toán Sổ cái kép'
                  )
                }
                disabled={Boolean(exportingReport)}
              >
                <ReceiptText /> Bút toán Sổ cái (CSV)
              </Button>
              <Button
                type="button"
                variant="outline"
                size="sm"
                onClick={() =>
                  void handleDownloadReport(
                    '/api/v1/ledger/reports/accounts/export',
                    `chart-of-accounts-${new Date().toISOString().slice(0, 10)}.csv`,
                    'Danh mục tài khoản kế toán'
                  )
                }
                disabled={Boolean(exportingReport)}
              >
                <ClipboardList /> Danh mục TK (CSV)
              </Button>
            </div>
            <Button
              type="button"
              variant="outline"
              size="sm"
              onClick={() =>
                void handleDownloadReport(
                  '/api/v1/ledger/reports/eod-history/export',
                  `eod-history-${new Date().toISOString().slice(0, 10)}.csv`,
                  'Lịch sử phiên khóa sổ EOD'
                )
              }
              disabled={Boolean(exportingReport)}
            >
              <History /> Lịch sử khóa sổ EOD Batches (CSV)
            </Button>
            {exportingReport ? (
              <div className="text-emerald-600 text-xs dark:text-emerald-400">
                Đang xuất báo cáo {exportingReport}...
              </div>
            ) : null}
          </div>
        ) : null}

        {(activeSection === 'ALL' || activeSection === 'INFRA_AI') ? (
          <>
        {panelCard(
          'Khả năng phục hồi & Sức khỏe vi dịch vụ',
          resilience,
          <div className="flex flex-col gap-3">
            <div className="flex items-center justify-between text-xs">
              <span className="font-semibold">Toàn hệ thống:</span>
              <StatusBadge status={resilience.data?.overallStatus || 'UNKNOWN'} />
            </div>
            <div className="flex flex-wrap gap-1.5">
              <StatusBadge
                tone={resilience.data?.database?.status === 'UP' ? 'success' : 'negative'}
                label={`DB Pool: ${resilience.data?.database?.activeConnections ?? 0}/${resilience.data?.database?.totalConnections ?? 0}`}
              />
              <StatusBadge
                tone={resilience.data?.redis?.status === 'UP' ? 'success' : 'negative'}
                label={`Redis: ${resilience.data?.redis?.status === 'UP' ? `${resilience.data?.redis?.latencyMs ?? 0}ms` : 'OFFLINE'}`}
              />
              <StatusBadge
                tone={resilience.data?.messaging?.rabbitMqStatus === 'UP' ? 'success' : 'negative'}
                label={`RabbitMQ: ${resilience.data?.messaging?.rabbitMqStatus || 'OFFLINE'}`}
              />
              <StatusBadge
                tone={resilience.data?.messaging?.kafkaStatus === 'UP' ? 'success' : 'negative'}
                label={`Kafka: ${resilience.data?.messaging?.kafkaStatus || 'OFFLINE'}`}
              />
              <StatusBadge
                tone={resilience.data?.grpc?.status === 'UP' ? 'success' : 'negative'}
                label={`gRPC: ${resilience.data?.grpc?.status || 'OFFLINE'}`}
              />
            </div>
            {resilience.data?.microservices ? (
              <div className="border-t pt-2.5 text-xs">
                <div className="mb-2 font-semibold">Trạng thái 6 Microservices:</div>
                <div className="grid grid-cols-1 gap-1.5 sm:grid-cols-2">
                  {Object.entries(resilience.data.microservices).map(([key, svc]) => (
                    <div
                      key={key}
                      className="flex items-center justify-between rounded-md border bg-muted/30 px-2.5 py-1.5"
                    >
                      <span className="text-muted-foreground">{svc.name}</span>
                      <StatusBadge status={svc.status} />
                    </div>
                  ))}
                </div>
              </div>
            ) : null}
            <PkiVerifyPanel currentStaff={staff} className="mt-2" />
          </div>
        )}

        {panelCard(
          'Giám sát AI eKYC Engine & SLA (ekyc-service)',
          ekycAi,
          <div className="flex flex-col gap-3 text-xs">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <div className="flex flex-wrap gap-1.5">
                <StatusBadge
                  tone={ekycAi.data?.health?.aiStatus === 'SERVING' ? 'success' : 'warning'}
                  label={`AI: ${ekycAi.data?.health?.aiStatus || 'UNKNOWN'}`}
                />
                <StatusBadge
                  tone={ekycAi.data?.health?.redisBacked ? 'success' : 'warning'}
                  label={ekycAi.data?.health?.redisBacked ? 'Redis Session OK' : 'Redis Down'}
                />
              </div>
              <span className="font-mono text-muted-foreground">
                {ekycAi.data?.health?.provider || '—'}
              </span>
            </div>
            <div className="grid grid-cols-1 gap-2 sm:grid-cols-2">
              <div className="rounded-md border bg-muted/30 p-2">
                <div className="text-muted-foreground">Models &amp; Threshold</div>
                <div className="mt-1 font-mono">
                  {(ekycAi.data?.health?.loadedModels || [])
                    .map((m: unknown) =>
                      typeof m === 'string'
                        ? m
                        : (m as { modelName?: string; capability?: string })?.modelName ||
                          (m as { capability?: string })?.capability ||
                          'model'
                    )
                    .join(', ') || '—'}{' '}
                  (≥ {ekycAi.data?.health?.faceMatchThreshold ?? '—'})
                </div>
              </div>
              <div className="rounded-md border bg-muted/30 p-2">
                <div className="text-muted-foreground">SLA Latency (P50 / P95 / Max)</div>
                <div className="mt-1 font-mono font-semibold tabular-nums">
                  {ekycAi.data?.metrics
                    ? `${ekycAi.data.metrics.latencyMs.p50} / ${ekycAi.data.metrics.latencyMs.p95} / ${ekycAi.data.metrics.latencyMs.max} ms (Breaches: ${ekycAi.data.metrics.latencyMs.slaBreaches})`
                    : '—'}
                </div>
              </div>
            </div>
            {ekycAi.data?.metrics ? (
              <div className="font-mono text-[11px] text-muted-foreground tabular-nums">
                Cửa sổ {ekycAi.data.metrics.windowSize} phiên (Uptime {ekycAi.data.metrics.uptimeSeconds}s) — Duyệt: {ekycAi.data.metrics.decisions.approved} (Auto {ekycAi.data.metrics.decisions.autoApproved}) • Hậu kiểm: {ekycAi.data.metrics.decisions.manualReview} • Từ chối: {ekycAi.data.metrics.decisions.rejected}
              </div>
            ) : null}
          </div>
        )}

        {panelCard(
          'AI Chatbot & Kho Tri Thức RAG (pgvector)',
          chatbotOps,
          <div className="flex flex-col gap-3 text-xs">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <div className="flex flex-wrap gap-1.5">
                <StatusBadge
                  tone={chatbotOps.data?.status === 'UP' ? 'success' : 'negative'}
                  label={`Chatbot: ${chatbotOps.data?.status || 'UNKNOWN'}`}
                />
                <StatusBadge
                  tone={chatbotOps.data?.vector_db_ready ? 'success' : 'warning'}
                  label={`pgvector: ${chatbotOps.data?.total_vectors ?? 0} chunks`}
                />
                <StatusBadge
                  tone={chatbotOps.data?.llm_configured ? 'success' : 'warning'}
                  label={`LLM Keys: ${chatbotOps.data?.configured_keys_count ?? 0}`}
                />
              </div>
            </div>
            <div className="rounded-md border bg-muted/30 p-2 font-mono text-[11px]">
              Embedding Model: {chatbotOps.data?.embedding_model || '—'}
            </div>
            {lastIngest ? (
              <div className="rounded-md border border-emerald-500/30 bg-emerald-500/10 p-2 text-emerald-700 dark:text-emerald-300">
                Nạp KB gần nhất ({lastIngest.status}): {lastIngest.documents_indexed} tài liệu, {lastIngest.chunks_created} vector chunks.
              </div>
            ) : null}
            {staff?.role === 'MANAGER' ? (
              <div className="flex flex-wrap gap-2">
                <Button
                  type="button"
                  variant="outline"
                  size="xs"
                  disabled={chatbotIngesting}
                  onClick={async () => {
                    setChatbotIngesting(true);
                    setOperationMessage(null);
                    try {
                      const res = await ApiService.triggerChatbotIngest(staff, false);
                      if (res.success && res.data) {
                        setLastIngest(res.data);
                        setOperationMessage(`Nạp tăng dần KB thành công: ${res.data.chunks_created} vector chunks.`);
                        await refresh();
                      } else {
                        setOperationMessage(`Lỗi nạp KB RAG: ${res.message || 'Không xác định'}`);
                      }
                    } finally {
                      setChatbotIngesting(false);
                    }
                  }}
                >
                  {chatbotIngesting ? 'Đang nạp...' : 'Nạp tăng dần KB RAG'}
                </Button>
                <Button
                  type="button"
                  size="xs"
                  disabled={chatbotIngesting}
                  onClick={async () => {
                    setChatbotIngesting(true);
                    setOperationMessage(null);
                    try {
                      const res = await ApiService.triggerChatbotIngest(staff, true);
                      if (res.success && res.data) {
                        setLastIngest(res.data);
                        setOperationMessage(`Nạp lại toàn bộ KB thành công: ${res.data.chunks_created} vector chunks.`);
                        await refresh();
                      } else {
                        setOperationMessage(`Lỗi nạp lại KB RAG: ${res.message || 'Không xác định'}`);
                      }
                    } finally {
                      setChatbotIngesting(false);
                    }
                  }}
                >
                  Nạp lại toàn bộ KB (Force)
                </Button>
              </div>
            ) : (
              <p className="text-muted-foreground text-[11px]">
                Quyền TELLER chỉ xem trạng thái. Cần quyền MANAGER để nạp lại kho tri thức KB.
              </p>
            )}
          </div>
        )}
          </>
        ) : null}
      </div>

      <ConfirmDialog
        open={purgeDlqOpen}
        onOpenChange={setPurgeDlqOpen}
        onConfirm={confirmPurgeDlq}
        title="Dọn sạch Dead Letter Queue"
        description="Bạn có chắc chắn muốn dọn sạch toàn bộ tin trong DLQ không? Hành động này không thể hoàn tác."
        confirmLabel="Xóa sạch DLQ"
        destructive
      />

      <ConfirmDialog
        open={Boolean(lockStaffTarget)}
        onOpenChange={(open) => { if (!open) setLockStaffTarget(null); }}
        onConfirm={confirmLockStaff}
        title={lockStaffTarget ? `Khóa tài khoản cán bộ ${lockStaffTarget.username}` : ''}
        description="Cán bộ sẽ bị chặn đăng nhập ngay lập tức."
        confirmLabel="Khóa tài khoản"
        destructive
        prompt={{
          label: 'Lý do khóa tài khoản',
          defaultValue: 'Khóa bởi Quản lý chi nhánh',
          placeholder: 'Nhập lý do khóa tài khoản...',
        }}
      />

      <ConfirmDialog
        open={Boolean(resetPassTarget)}
        onOpenChange={(open) => { if (!open) setResetPassTarget(null); }}
        onConfirm={confirmResetStaffPassword}
        title={resetPassTarget ? `Đặt lại mật khẩu cho ${resetPassTarget.username}` : ''}
        description="Nhập mật khẩu tạm mới để cấp cho cán bộ."
        confirmLabel="Đặt lại mật khẩu"
        prompt={{
          label: 'Mật khẩu mới',
          defaultValue: 'Staff@123456',
          placeholder: 'Nhập mật khẩu mới...',
        }}
      />

      <ConfirmDialog
        open={Boolean(disputeAssignTarget)}
        onOpenChange={(open) => { if (!open) setDisputeAssignTarget(null); }}
        onConfirm={confirmAssignDispute}
        title={disputeAssignTarget ? `Phân công tra soát #${disputeAssignTarget.id.substring(0, 8)}` : ''}
        description="Nhận xử lý hồ sơ tra soát này dưới tài khoản cán bộ đang đăng nhập."
        confirmLabel="Xác nhận phân công"
        prompt={{
          label: 'Ghi chú phân công',
          defaultValue: `Tiếp nhận xử lý bởi ${staff.username}`,
          placeholder: 'Nhập ghi chú...',
        }}
      />

      <Dialog open={Boolean(disputeDetail)} onOpenChange={(open) => { if (!open) setDisputeDetail(null); }}>
        <DialogContent className="max-h-[85vh] max-w-lg overflow-y-auto">
          <DialogHeader>
            <DialogTitle>Chi tiết Tra soát #{disputeDetail?.caseItem.id.substring(0, 8)}</DialogTitle>
            <DialogDescription>
              GD: {disputeDetail?.caseItem.transactionId} • Khách hàng: {disputeDetail?.caseItem.customerId}
            </DialogDescription>
          </DialogHeader>
          {disputeDetail ? (
            <div className="flex flex-col gap-3 text-xs">
              <div className="rounded-lg border bg-muted/30 p-3 space-y-1">
                <div>Loại: <b>{disputeDetail.caseItem.disputeType}</b> • Trạng thái: <b>{disputeDetail.caseItem.status}</b></div>
                <div>Số tiền yêu cầu hoàn: <b className="font-mono">{new Intl.NumberFormat('vi-VN').format(disputeDetail.caseItem.refundAmount)} VND</b></div>
                <div>Lý do: {disputeDetail.caseItem.reason}</div>
                {disputeDetail.caseItem.assignedTo ? <div>Phân công: <span className="font-mono">{disputeDetail.caseItem.assignedTo}</span></div> : null}
              </div>
              <div className="font-semibold">Nhật ký sự kiện ({disputeDetail.events.length})</div>
              {disputeDetail.events.length === 0 ? (
                <p className="text-muted-foreground">Chưa có sự kiện nào được ghi nhận.</p>
              ) : (
                <div className="flex flex-col gap-1.5">
                  {disputeDetail.events.map((ev) => (
                    <div key={ev.id} className="rounded border p-2">
                      <div className="flex items-center justify-between font-mono text-[11px]">
                        <span className="font-semibold">{ev.action}</span>
                        <span className="text-muted-foreground">{ev.createdAt ? new Date(ev.createdAt).toLocaleString('vi-VN') : ''}</span>
                      </div>
                      <div className="text-muted-foreground">Actor: {ev.actorId} {ev.note ? `• ${ev.note}` : ''}</div>
                    </div>
                  ))}
                </div>
              )}
            </div>
          ) : null}
          <DialogFooter>
            <Button type="button" variant="outline" onClick={() => setDisputeDetail(null)}>Đóng</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <Dialog open={Boolean(editStaffTarget)} onOpenChange={(open) => { if (!open) setEditStaffTarget(null); }}>
        <DialogContent className="sm:max-w-md">
          <DialogHeader>
            <DialogTitle>Cập nhật cán bộ @{editStaffTarget?.username}</DialogTitle>
            <DialogDescription>Chỉnh sửa thông tin, vai trò và chi nhánh trực thuộc qua identity-service</DialogDescription>
          </DialogHeader>
          <form onSubmit={handleSaveStaffEdit} className="flex flex-col gap-3">
            <Field label="Họ và tên">
              <Input value={editStaffFullName} onChange={(e) => setEditStaffFullName(e.target.value)} />
            </Field>
            <Field label="Email">
              <Input type="email" value={editStaffEmail} onChange={(e) => setEditStaffEmail(e.target.value)} />
            </Field>
            <Field label="Vai trò">
              <Select value={editStaffRole} onValueChange={setEditStaffRole}>
                <SelectTrigger><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="TELLER">TELLER</SelectItem>
                  <SelectItem value="MANAGER">MANAGER</SelectItem>
                  <SelectItem value="ADMIN">ADMIN</SelectItem>
                </SelectContent>
              </Select>
            </Field>
            <Field label="Chi nhánh">
              <Input value={editStaffBranch} onChange={(e) => setEditStaffBranch(e.target.value)} />
            </Field>
            <DialogFooter>
              <Button type="button" variant="outline" onClick={() => setEditStaffTarget(null)}>Hủy</Button>
              <Button type="submit">Lưu thay đổi</Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </div>
  );
}
