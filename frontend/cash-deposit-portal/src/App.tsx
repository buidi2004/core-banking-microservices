import React, { useState, useMemo, useEffect, useCallback } from 'react';
import { Role, CashDeposit, VaultSummary, LedgerBalance, CustomerAccount, LoggedInStaff, LoanApplication } from './types';
import { INITIAL_DEPOSITS, CUSTOMER_ACCOUNTS, OPENING_VAULT_BALANCE, MAX_VAULT_LIMIT } from './data';
import { generateReceiptHash } from './utils';
import { ApiService } from './api';
import { TellerForm } from './components/TellerForm';
import { TransferForm } from './components/TransferForm';
import { ManagerQueue } from './components/ManagerQueue';
import { VaultSummaryWidget } from './components/VaultSummaryWidget';
import { TransactionHistory } from './components/TransactionHistory';
import { DoubleEntryLedger } from './components/DoubleEntryLedger';
import { ReceiptModal } from './components/ReceiptModal';
import { LoginForm } from './components/LoginForm';
import { LoanManagement } from './components/LoanManagement';
import { AccountManagement } from './components/AccountManagement';
import { LedgerManagement } from './components/LedgerManagement';
import { KycManagement } from './components/KycManagement';
import { SavingsManagement } from './components/SavingsManagement';
import { SupportDeskManagement } from './components/SupportDeskManagement';
import { AdminOperations } from './components/AdminOperations';
import { AmlCaseManagement } from './components/AmlCaseManagement';
import { LedgerAuditLogManagement } from './components/LedgerAuditLogManagement';
import { CardManagement } from './components/CardManagement';
import { ReconciliationManagement } from './components/ReconciliationManagement';
import { RiskLimitManagement } from './components/RiskLimitManagement';
import { BannerManagement } from './components/BannerManagement';
import { RemittanceManagement } from './components/RemittanceManagement';
import { LifestyleVasManagement } from './components/LifestyleVasManagement';
import { CryptoSigningManagement } from './components/CryptoSigningManagement';
import { ChatbotManagement } from './components/ChatbotManagement';
import { Wallet, FileText, Scale, Users, PiggyBank, Headphones, ShieldAlert, ShieldCheck, UserCheck, ScrollText, Layers, X, AlertCircle, CreditCard, FileSpreadsheet, Megaphone, Globe, Plane, KeyRound, Bot } from 'lucide-react';
import { realtimeNotificationManager, RealtimeNotification } from './realtime';
import { formatCurrency } from './utils';
import { SidebarProvider, SidebarInset } from '@/components/ui/sidebar';
import { Badge } from '@/components/ui/badge';
import { AppSidebar } from './components/shell/AppSidebar';
import { AppHeader } from './components/shell/AppHeader';
import { TabId, NavTab } from './components/shell/nav';
import { ConfirmDialog } from './components/shared/ConfirmDialog';
import { cn } from './lib/utils';

type ToastTone = 'success' | 'error' | 'info';

interface AppToast {
  id: string;
  title: string;
  body: string;
  time: string;
  tone: ToastTone;
}

function isJwtExpired(token?: string | null): boolean {
  if (!token) return true;
  try {
    const parts = token.split('.');
    if (parts.length !== 3) return true;
    const normalized = parts[1].replace(/-/g, '+').replace(/_/g, '/');
    const payload = JSON.parse(decodeURIComponent(escape(atob(normalized))));
    if (!payload.exp) return false;
    return Date.now() >= payload.exp * 1000;
  } catch {
    return true;
  }
}

export default function App() {
  // Trạng thái đăng nhập cán bộ (Khởi tạo từ localStorage nếu có token còn hạn)
  const [currentStaff, setCurrentStaff] = useState<LoggedInStaff | null>(() => {
    try {
      const saved = localStorage.getItem('senhong_staff_session');
      if (saved) {
        const parsed = JSON.parse(saved);
        if (parsed && parsed.token && !isJwtExpired(parsed.token)) {
          return parsed;
        }
        localStorage.removeItem('senhong_staff_session');
      }
      return null;
    } catch {
      return null;
    }
  });

  const [activeTab, setActiveTab] = useState<TabId>('DEPOSIT');
  const [accounts, setAccounts] = useState<CustomerAccount[]>(CUSTOMER_ACCOUNTS);
  const [deposits, setDeposits] = useState<CashDeposit[]>(INITIAL_DEPOSITS);
  const [loans, setLoans] = useState<LoanApplication[]>([]);
  const [receiptDeposit, setReceiptDeposit] = useState<CashDeposit | null>(null);
  const [rejectDepositId, setRejectDepositId] = useState<string | null>(null);
  const [isOnlineBackend, setIsOnlineBackend] = useState<boolean>(false);
  const [backendVaultSummary, setBackendVaultSummary] = useState<VaultSummary | null>(null);
  const [backendCashSummary, setBackendCashSummary] = useState<LedgerBalance | null>(null);
  const [liveToast, setLiveToast] = useState<AppToast | null>(null);

  const [currentTime, setCurrentTime] = useState<string>(() => new Date().toLocaleTimeString('vi-VN'));
  const [isRefreshing, setIsRefreshing] = useState<boolean>(false);

  useEffect(() => {
    const timer = setInterval(() => {
      setCurrentTime(new Date().toLocaleTimeString('vi-VN'));
    }, 1000);
    return () => clearInterval(timer);
  }, []);

  useEffect(() => {
    const handleAuthExpired = () => {
      handleSetStaff(null);
    };
    window.addEventListener('auth:expired', handleAuthExpired);
    return () => window.removeEventListener('auth:expired', handleAuthExpired);
  }, []);

  const role: Role = currentStaff?.role || 'TELLER';

  // Lưu phiên đăng nhập cán bộ
  const handleSetStaff = (staff: LoggedInStaff | null) => {
    setCurrentStaff(staff);
    if (staff) {
      try {
        localStorage.setItem('senhong_staff_session', JSON.stringify(staff));
      } catch {}
    } else {
      localStorage.removeItem('senhong_staff_session');
    }
  };

  // Tải dữ liệu thật từ Backend qua API Gateway
  const loadBackendData = useCallback(async () => {
    if (!currentStaff || !currentStaff.token) return;
    try {
      // 1. Tải báo cáo két quỹ thực tế từ Backend
      const vault = await ApiService.fetchVaultSummary(currentStaff);
      if (vault) {
        setBackendVaultSummary(vault);
        setIsOnlineBackend(true);
      }

      if (typeof ApiService.fetchLedgerCashSummary === 'function') {
        const cashSum = await ApiService.fetchLedgerCashSummary(currentStaff);
        if (cashSum) {
          setBackendCashSummary({
            debit1011: cashSum.debit1011,
            credit4211: cashSum.credit4211,
            delta: cashSum.delta,
          });
        }
      }

      // 2. Tải danh sách nạp quầy từ Backend
      const realDeposits = await ApiService.fetchDeposits(currentStaff);
      setDeposits(realDeposits);
      setIsOnlineBackend(true);

      // 3. Tải danh sách hồ sơ vay chờ duyệt
      const pendingLoans = await ApiService.fetchPendingLoans(currentStaff);
      setLoans(pendingLoans);
      if (pendingLoans.length > 0) {
        setIsOnlineBackend(true);
      }

      // 4. Tải danh mục tài khoản ví thật từ Database
      const adminAccounts = await ApiService.fetchAdminAccounts(currentStaff);
      if (adminAccounts.length > 0) {
        const mappedAccounts: CustomerAccount[] = adminAccounts.map(acc => ({
          userId: acc.userId,
          accountNumber: acc.accountNumber || acc.walletId,
          phoneNumber: acc.phoneNumber,
          citizenId: acc.citizenId || '',
          customerName: acc.customerName,
          balance: acc.balance,
          status: acc.status,
          kycTier: (acc.kycTier as any) || 'VERIFIED_BIOMETRIC',
          branchName: 'Chi nhánh Quận 1 (TP.HCM)'
        }));
        setAccounts(mappedAccounts);
        setIsOnlineBackend(true);
      }
    } catch (e) {
      console.warn('Backend currently offline or unreachable, using local state:', e);
      setIsOnlineBackend(false);
    }
  }, [currentStaff]);

  useEffect(() => {
    loadBackendData();

    // 1. Lắng nghe sự kiện Realtime STOMP WebSocket (cập nhật tức thì 0s, không cần F5)
    const unsubscribe = realtimeNotificationManager.subscribe((notif: RealtimeNotification) => {
      console.log('⚡ [Realtime STOMP Web] Sự kiện mới phát sinh, làm mới giao diện ngay lập tức:', notif);
      loadBackendData();
      const title = notif.title || (notif.type === 'EKYC_COMPLETED'
        ? 'Cập nhật eKYC tự động'
        : notif.type === 'CUSTOMER_CREATED'
          ? 'Khách hàng mới'
          : 'Biến động số dư mới');
      const body = notif.body || `${notif.type || 'Giao dịch'}: ${notif.amount ? (notif.amount.toLocaleString('vi-VN') + ' đ') : ''}`;
      pushToast(title, body);
    });

    // 2. Polling dự phòng thông minh: chỉ poll khi tab đang hiển thị, chu kỳ 20s (thay vì 5s gây nghẽn)
    const timer = setInterval(() => {
      if (document.visibilityState === 'visible') {
        loadBackendData();
      }
    }, 20000);

    const handleVisibilityChange = () => {
      if (document.visibilityState === 'visible') {
        loadBackendData();
      }
    };
    document.addEventListener('visibilitychange', handleVisibilityChange);

    return () => {
      clearInterval(timer);
      document.removeEventListener('visibilitychange', handleVisibilityChange);
      unsubscribe();
    };
  }, [loadBackendData]);

  // Toast hệ thống thống nhất (thay cho alert() native) - đơn sắc, tự động ẩn
  const pushToast = useCallback((title: string, body: string, tone: ToastTone = 'success') => {
    const now = new Date().toLocaleTimeString('vi-VN');
    setLiveToast({ id: `${Date.now()}`, title, body, time: now, tone });
    setTimeout(() => {
      setLiveToast((prev) => (prev && prev.time === now ? null : prev));
    }, 6000);
  }, []);

  // Phân biệt lỗi mạng (fallback cục bộ) với lỗi nghiệp vụ (từ chối giao dịch)
  const isNetworkError = (msg?: string) =>
    !msg || /fetch|network|mạng|ECONN|timed?\s?out|aborted/i.test(msg);

  const vaultSummary = useMemo<VaultSummary>(() => {
    if (backendVaultSummary) return backendVaultSummary;
    const completed = deposits.filter(d => d.status === 'COMPLETED');
    const pending = deposits.filter(d => d.status === 'PENDING_APPROVAL');
    const totalCashIn = completed.reduce((sum, d) => sum + d.amount, 0);
    return {
      openingBalance: OPENING_VAULT_BALANCE,
      totalCashIn,
      currentBalance: OPENING_VAULT_BALANCE + totalCashIn,
      maxLimit: MAX_VAULT_LIMIT,
      successCount: completed.length,
      pendingCount: pending.length,
    };
  }, [backendVaultSummary, deposits]);

  const ledgerBalance = useMemo<LedgerBalance>(() => {
    if (backendCashSummary) return backendCashSummary;
    const total = vaultSummary.totalCashIn;
    return { debit1011: total, credit4211: total, delta: 0 };
  }, [backendCashSummary, vaultSummary.totalCashIn]);

  const handleManualRefresh = async () => {
    setIsRefreshing(true);
    await loadBackendData();
    setTimeout(() => setIsRefreshing(false), 500);
  };

  const navTabs = useMemo<NavTab[]>(() => [
    {
      id: 'DEPOSIT' as const,
      category: 'OPERATIONS' as const,
      label: 'Nạp Quầy & Chuyển Tiền',
      icon: Wallet,
    },
    {
      id: 'SWIFT_FX' as const,
      category: 'OPERATIONS' as const,
      label: 'Quốc Tế SWIFT & FX',
      icon: Globe,
    },
    {
      id: 'LOANS' as const,
      category: 'LENDING' as const,
      label: 'Phê Duyệt Vay',
      icon: FileText,
      badge: loans.filter(l => l.status === 'PENDING_APPROVAL').length,
    },
    {
      id: 'SAVINGS' as const,
      category: 'LENDING' as const,
      label: 'Sổ Tiết Kiệm',
      icon: PiggyBank,
    },
    {
      id: 'LEDGER' as const,
      category: 'LEDGER_GOVERNANCE' as const,
      label: 'Sổ Cái Kép (Δ=0)',
      icon: Scale,
    },
    {
      id: 'ACCOUNTS' as const,
      category: 'CUSTOMERS' as const,
      label: 'Danh Mục Tài Khoản',
      icon: Users,
    },
    {
      id: 'CARDS' as const,
      category: 'CUSTOMERS' as const,
      label: 'Quản Lý Thẻ',
      icon: CreditCard,
    },
    {
      id: 'KYC' as const,
      category: 'CUSTOMERS' as const,
      label: 'Duyệt Hồ Sơ eKYC',
      icon: UserCheck,
    },
    {
      id: 'SUPPORT' as const,
      category: 'CUSTOMERS' as const,
      label: 'Hỗ Trợ CSKH',
      icon: Headphones,
    },
    {
      id: 'BANNERS' as const,
      category: 'CUSTOMERS' as const,
      label: 'Banner & Ưu Đãi',
      icon: Megaphone,
    },
    {
      id: 'LIFESTYLE_VAS' as const,
      category: 'CUSTOMERS' as const,
      label: 'Dịch Vụ Đối Tác VAS',
      icon: Plane,
    },
    {
      id: 'CHATBOT' as const,
      category: 'CUSTOMERS' as const,
      label: 'Trợ Lý AI Chatbot',
      icon: Bot,
    },
    {
      id: 'AML' as const,
      category: 'LEDGER_GOVERNANCE' as const,
      label: 'Hồ Sơ AML / PCRT',
      icon: ShieldAlert,
    },
    {
      id: 'RISK_LIMIT' as const,
      category: 'LEDGER_GOVERNANCE' as const,
      label: 'Rủi Ro & Hạn Mức',
      icon: ShieldCheck,
    },
    {
      id: 'RECONCILIATION' as const,
      category: 'LEDGER_GOVERNANCE' as const,
      label: 'Đối Soát EOD',
      icon: FileSpreadsheet,
    },
    {
      id: 'AUDIT' as const,
      category: 'LEDGER_GOVERNANCE' as const,
      label: 'Kiểm Toán Sổ Cái',
      icon: ScrollText,
    },
    {
      id: 'CRYPTO' as const,
      category: 'LEDGER_GOVERNANCE' as const,
      label: 'Chữ Ký Số & OTP',
      icon: KeyRound,
    },
    {
      id: 'OPERATIONS' as const,
      category: 'LEDGER_GOVERNANCE' as const,
      label: 'Vận Hành Hệ Thống',
      icon: Layers,
    },
  ], [loans]);

  const categories = useMemo(() => [
    { id: 'ALL' as const, label: 'Tất cả nghiệp vụ (18)' },
    { id: 'OPERATIONS' as const, label: 'Giao dịch quầy' },
    { id: 'LENDING' as const, label: 'Tín dụng & Tiết kiệm' },
    { id: 'CUSTOMERS' as const, label: 'Khách hàng' },
    { id: 'LEDGER_GOVERNANCE' as const, label: 'Sổ cái & Kiểm soát' },
  ], []);

  const visibleTabs = navTabs;

  // Điều hướng tab qua sidebar; vào tab Phê Duyệt Vay thì tải lại hồ sơ mới nhất
  const handleTabSelect = useCallback((tab: TabId) => {
    setActiveTab(tab);
    if (tab === 'LOANS') {
      loadBackendData();
    }
  }, [loadBackendData]);

  // Lập lệnh nạp tiền tại quầy (Maker)
  const handleCreateDeposit = async (data: {
    accountNumber: string;
    customerName: string;
    citizenId: string;
    phoneNumber: string;
    amount: number;
    note: string;
  }) => {
    if (!currentStaff) return;

    try {
      // 1. Gửi lệnh nạp tiền tới Backend API Gateway thực tế
      const apiResult = await ApiService.createDeposit(currentStaff, data);
      const isAutoApprove = data.amount <= 50_000_000;
      const code = apiResult.data?.depositCode || ('DEP-' + Math.floor(Math.random() * 899999 + 100000));

      const newDeposit: CashDeposit = {
        id: apiResult.data?.id || Date.now().toString(),
        code,
        customerName: data.customerName,
        accountNumber: data.accountNumber,
        citizenId: data.citizenId,
        phoneNumber: data.phoneNumber,
        amount: data.amount,
        makerName: currentStaff.fullName,
        makerId: currentStaff.id,
        checkerName: isAutoApprove ? 'Hệ thống tự động duyệt (≤50M)' : null,
        status: isAutoApprove ? 'COMPLETED' : 'PENDING_APPROVAL',
        timestamp: new Date().toISOString(),
        note: data.note,
        hash: isAutoApprove ? generateReceiptHash(code, data.amount, data.accountNumber) : undefined,
      };

      const applyLocal = () => {
        setDeposits(prev => [newDeposit, ...prev]);
        // Nếu tự động duyệt -> cộng tiền ví ngay lập tức
        if (isAutoApprove) {
          setAccounts(prev => prev.map(a =>
            a.accountNumber === data.accountNumber
              ? { ...a, balance: a.balance + data.amount }
              : a
          ));
          setReceiptDeposit(newDeposit);
        }
      };

      if (apiResult.success) {
        applyLocal();
        pushToast('Nạp tiền thành công', `Mã GD ${code} • ${formatCurrency(data.amount)} VND ${isAutoApprove ? '• Đã tự động duyệt' : '• Chờ Kiểm soát viên duyệt'}`);
        // Reload lại từ server
        setTimeout(loadBackendData, 500);
      } else if (isNetworkError(apiResult.message)) {
        // Mất kết nối Backend: giữ lệnh ở chế độ cục bộ (máy trạm quầy) và báo rõ cho giao dịch viên
        applyLocal();
        pushToast('Chế độ cục bộ', `Không tới được Backend (${apiResult.message || 'mất kết nối'}). Lệnh ${code} đã lưu tạm trên máy trạm, cần đồng bộ lại.`, 'info');
      } else {
        pushToast('LỖI — Lệnh nạp tiền bị từ chối', apiResult.message || 'Backend từ chối lệnh nạp tiền. Vui lòng kiểm tra dữ liệu khách hàng.', 'error');
      }
    } catch (err: any) {
      pushToast('LỖI — Không thể lập lệnh nạp tiền', err?.message || 'Lỗi không xác định khi gửi lệnh tới Backend.', 'error');
    }
  };

  // Phê duyệt nạp tiền quầy (Checker)
  const handleApprove = async (id: string) => {
    if (!currentStaff) return;
    const dep = deposits.find(d => d.id === id);
    if (!dep) return;

    // Kiểm tra quy chuẩn Maker-Checker
    if (dep.makerId === currentStaff.id) {
      pushToast('LỖI 403 — Quy chuẩn Maker-Checker', 'Bạn là người lập lệnh (Maker) nên KHÔNG ĐƯỢC PHÉP tự phê duyệt lệnh của chính mình.', 'error');
      return;
    }

    try {
      // Gọi Backend API phê duyệt
      const apiResult = await ApiService.approveDeposit(currentStaff, dep.id);

      const hash = generateReceiptHash(dep.code, dep.amount, dep.accountNumber);

      setDeposits(prev => prev.map(d => d.id === id ? {
        ...d,
        status: 'COMPLETED',
        checkerName: currentStaff.fullName,
        hash,
      } : d));

      // Cộng tiền ví khách hàng
      setAccounts(prev => prev.map(a =>
        a.accountNumber === dep.accountNumber
          ? { ...a, balance: a.balance + dep.amount }
          : a
      ));

      const updated = {
        ...dep,
        status: 'COMPLETED' as const,
        checkerName: currentStaff.fullName,
        hash,
      };
      setReceiptDeposit(updated);

      if (apiResult.success) {
        pushToast('Phê duyệt thành công', `Mã GD ${dep.code} • ${formatCurrency(dep.amount)} VND đã vào ví khách hàng.`);
        setTimeout(loadBackendData, 500);
      } else if (isNetworkError(apiResult.message)) {
        pushToast('Chế độ cục bộ', `Không tới được Backend (${apiResult.message || 'mất kết nối'}). Phê duyệt đang áp dụng trên máy trạm.`, 'info');
      } else {
        pushToast('LỖI — Phê duyệt thất bại', apiResult.message || 'Backend từ chối phê duyệt lệnh này.', 'error');
      }
    } catch (err: any) {
      pushToast('LỖI — Không thể phê duyệt', err?.message || 'Lỗi không xác định khi gọi Backend.', 'error');
    }
  };

  // Từ chối nạp tiền quầy (Checker)
  const handleReject = (id: string) => {
    setRejectDepositId(id);
  };

  const confirmRejectDeposit = async (reason?: string) => {
    if (!reason || !currentStaff || !rejectDepositId) return;
    const id = rejectDepositId;

    try {
      const apiResult = await ApiService.rejectDeposit(currentStaff, id, reason);
      setDeposits(prev => prev.map(d => d.id === id ? { ...d, status: 'REJECTED', rejectionReason: reason } : d));
      if (!apiResult.success) {
        pushToast('Chế độ cục bộ', `Không đồng bộ được lệnh từ chối với Backend (${apiResult.message || 'mất kết nối'}).`, 'info');
      } else {
        pushToast('Đã từ chối lệnh', `Mã GD cập nhật trạng thái REJECTED • Lý do: ${reason}`);
      }
      setTimeout(loadBackendData, 500);
    } catch (err: any) {
      pushToast('LỖI — Không thể từ chối lệnh', err?.message || 'Lỗi không xác định khi gọi Backend.', 'error');
    }
  };

  // Chuyển tiền P2P
  const handleP2PTransfer = async (data: {
    senderPhone: string;
    receiverPhone: string;
    amount: number;
    note: string;
  }) => {
    if (!currentStaff) {
      pushToast('Chưa xác thực', 'Vui lòng đăng nhập trước khi thực hiện chuyển tiền.', 'error');
      return;
    }

    try {
      const result = await ApiService.transferP2p(currentStaff, data);
      if (result.success) {
        pushToast('Chuyển tiền thành công', result.message || 'Giao dịch P2P đã được ghi sổ.');
        loadBackendData();
      } else {
        pushToast('LỖI — Chuyển tiền thất bại', result.message || 'Backend từ chối giao dịch. Vui lòng kiểm tra số dư và thông tin người nhận.', 'error');
      }
    } catch (err: any) {
      pushToast('LỖI — Không thể chuyển tiền', err?.message || 'Lỗi không xác định khi gọi Backend.', 'error');
    }
  };

  const closeReceipt = () => setReceiptDeposit(null);

  // Màn hình Đăng nhập nếu chưa xác thực cán bộ
  if (!currentStaff) {
    return (
      <div className="flex min-h-svh items-center justify-center bg-muted/40 p-6">
        <LoginForm onLoginSuccess={handleSetStaff} />
      </div>
    );
  }

  return (
    <SidebarProvider>
      <AppSidebar
        tabs={visibleTabs}
        activeTab={activeTab}
        onSelect={handleTabSelect}
        staff={currentStaff}
        gatewayOnline={isOnlineBackend}
      />
      <SidebarInset className="p-4 md:p-6">
      <AppHeader
        tab={navTabs.find(t => t.id === activeTab)}
        currentTime={currentTime}
        gatewayOnline={isOnlineBackend}
        isRefreshing={isRefreshing}
        onRefresh={handleManualRefresh}
        onNavigateHome={handleTabSelect}
        staff={currentStaff}
        onLogout={() => handleSetStaff(null)}
      />
      <div className="flex flex-1 flex-col gap-4">
      {/* Toast thông báo hệ thống (Realtime + kết quả thao tác) - đơn sắc, không cần F5 */}
      {liveToast && (
        <div
          role="status"
          aria-live="polite"
          className={cn(
            'fixed top-4 right-4 z-9999 flex w-[340px] max-w-[calc(100vw-2rem)] items-start gap-3 rounded-lg border bg-popover p-3 text-popover-foreground shadow-lg',
            liveToast.tone === 'error' && 'border-destructive/40',
            liveToast.tone === 'info' && 'border-border'
          )}
        >
          {liveToast.tone === 'error' ? (
            <AlertCircle className="mt-0.5 size-4 shrink-0 text-destructive" />
          ) : (
            <span className="mt-1.5 size-2 shrink-0 rounded-full bg-emerald-500" />
          )}
          <div className="min-w-0 flex-1">
            <div className="flex items-center gap-2">
              <span className="truncate text-sm font-semibold">{liveToast.title}</span>
              <span className="ml-auto shrink-0 font-mono text-muted-foreground text-xs">{liveToast.time}</span>
            </div>
            <div className="mt-0.5 text-muted-foreground text-xs leading-relaxed">{liveToast.body}</div>
          </div>
          <button
            type="button"
            onClick={() => setLiveToast(null)}
            aria-label="Đóng thông báo"
            title="Đóng thông báo"
            className="shrink-0 rounded-md p-1 text-muted-foreground transition-colors hover:bg-accent hover:text-foreground"
          >
            <X className="size-3.5" />
          </button>
        </div>
      )}

        {activeTab === 'DEPOSIT' && (
          <div className="grid grid-cols-1 gap-4 xl:grid-cols-2">
            <div className="flex flex-col gap-4">
              {role === 'TELLER' ? (
                <>
                  <TellerForm onSubmit={handleCreateDeposit} accounts={accounts} currentStaff={currentStaff} />
                  <TransferForm
                    onTransfer={handleP2PTransfer}
                    accounts={accounts}
                    currentStaff={currentStaff}
                    onBatchSuccess={loadBackendData}
                  />
                </>
              ) : (
                <ManagerQueue
                  deposits={deposits.filter(d => d.status === 'PENDING_APPROVAL')}
                  currentUserId={currentStaff.id}
                  onApprove={handleApprove}
                  onReject={handleReject}
                />
              )}
            </div>
            <div className="flex flex-col gap-4">
              <VaultSummaryWidget summary={vaultSummary} />
              <TransactionHistory deposits={deposits} onReceipt={setReceiptDeposit} staff={currentStaff} />
              <DoubleEntryLedger ledger={ledgerBalance} />
            </div>
          </div>
        )}

        {activeTab === 'LOANS' && (
          <LoanManagement
            currentStaff={currentStaff}
            loans={loans}
            accounts={accounts}
            onRefresh={loadBackendData}
            onLoanApproved={() => {
              loadBackendData();
            }}
          />
        )}

        {activeTab === 'LEDGER' && (
          <LedgerManagement staff={currentStaff} />
        )}

        {activeTab === 'ACCOUNTS' && (
          <AccountManagement staff={currentStaff} />
        )}

        {activeTab === 'CARDS' && (
          <CardManagement currentStaff={currentStaff} />
        )}

        {activeTab === 'KYC' && (
          <KycManagement currentStaff={currentStaff} onRefresh={loadBackendData} />
        )}

        {activeTab === 'SAVINGS' && (
          <SavingsManagement currentStaff={currentStaff} onRefresh={loadBackendData} />
        )}

        {activeTab === 'SUPPORT' && (
          <SupportDeskManagement currentStaff={currentStaff} onRefresh={loadBackendData} />
        )}

        {activeTab === 'OPERATIONS' && (
          <AdminOperations staff={currentStaff} />
        )}

        {activeTab === 'AML' && (
          <AmlCaseManagement currentStaff={currentStaff} onRefresh={loadBackendData} />
        )}

        {activeTab === 'RISK_LIMIT' && (
          <RiskLimitManagement currentStaff={currentStaff} />
        )}

        {activeTab === 'RECONCILIATION' && (
          <ReconciliationManagement currentStaff={currentStaff} />
        )}

        {activeTab === 'AUDIT' && (
          <LedgerAuditLogManagement currentStaff={currentStaff} />
        )}

        {activeTab === 'BANNERS' && (
          <BannerManagement currentStaff={currentStaff} />
        )}
        {activeTab === 'SWIFT_FX' && (
          <RemittanceManagement currentStaff={currentStaff} />
        )}
        {activeTab === 'LIFESTYLE_VAS' && (
          <LifestyleVasManagement currentStaff={currentStaff} />
        )}
        {activeTab === 'CRYPTO' && (
          <CryptoSigningManagement currentStaff={currentStaff} deposits={deposits} />
        )}
        {activeTab === 'CHATBOT' && (
          <ChatbotManagement currentStaff={currentStaff} />
        )}
      {/* Modal In Biên Lai */}
      {receiptDeposit && (
        <ReceiptModal
          deposit={receiptDeposit}
          tellerName={receiptDeposit.makerName}
          onClose={closeReceipt}
          onPrint={() => window.print()}
        />
      )}
      <ConfirmDialog
        open={Boolean(rejectDepositId)}
        onOpenChange={(open) => { if (!open) setRejectDepositId(null); }}
        onConfirm={confirmRejectDeposit}
        title="Từ chối lệnh nộp tiền tại quầy"
        description="Vui lòng nhập lý do từ chối theo quy chuẩn phòng, chống rửa tiền (AML)."
        confirmLabel="Từ chối lệnh"
        destructive
        prompt={{
          label: 'Lý do từ chối',
          defaultValue: 'Nguồn tiền mặt không chứng minh được',
          placeholder: 'Nhập lý do từ chối...',
        }}
      />
      </div>
      </SidebarInset>
    </SidebarProvider>
  );
}
