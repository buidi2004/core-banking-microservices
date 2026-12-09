import { CashDeposit, LoggedInStaff, LoanApplication, VaultSummary, AdminAccount, LedgerReconciliation, LedgerJournalEntry, KycApplication, CreateCustomerPayload, AdminSavingsAccount, SupportTicket, TicketMessage, AmlTransaction, AmlReportResponse, DisputeCase, DisputeEvent, NotificationDlqStats, NotificationProviderHealth, TestPushRequest, StaffMember, CreateStaffPayload, ResilienceDashboardData, AmlCase, AmlCaseEvent, CreateAmlCasePayload, LedgerAuditLog, AuditLogFilter, SearchMethod, CustomerDetail, CicDebtReport, AdminCardRecord, ReconciliationRunRecord, ReconciliationBreakRecord, RiskRuleRecord, RiskLimitPolicyRecord, RiskDecisionRecord, PromoBannerCampaign, PromoBannerPayload, BannerPresetsResponse, BannerMediaUploadResult, BannerStatusFilter, CryptoSigningLog, SmartOtpStatus, SmartOtpTimeSync, SmartOtpGenerateResult, SmartOtpVerifyResult, SignedReceiptResult, ChatbotHealth, ChatbotIngestResult, ChatHistoryMessage, ChatbotQueryResponse, EkycAiHealth, EkycAiMetrics, BatchTransferPayload, BatchTransferResponseData, CreateVaultTransferPayload, VaultTransferRecord, LedgerCashSummary, LedgerAccountRecord, EodBatchRecord, LedgerStatementPosting, LoanScheduleDetail, ReconciliationRunReport, CardIssuePayload, CardSettingsPayload, CardAuthorizePayload, CardAuthorizeResult, FxQuoteResult } from './types';

const API_BASE = ''; // Proxied by Vite to http://localhost:8080

export async function authFetch(input: RequestInfo | URL, init?: RequestInit): Promise<Response> {
  const res = await fetch(input, init);
  if (res.status === 401) {
    try {
      localStorage.removeItem('senhong_staff_session');
    } catch {}
    window.dispatchEvent(new CustomEvent('auth:expired'));
  }
  return res;
}

function getAuthHeaders(staff?: LoggedInStaff | null): HeadersInit {
  const headers: Record<string, string> = {
    'Content-Type': 'application/json',
  };
  if (staff?.token) {
    headers['Authorization'] = `Bearer ${staff.token}`;
  }
  if (staff?.id) {
    headers['X-User-Id'] = staff.id;
  }
  if (staff?.role) {
    headers['X-User-Role'] = staff.role === 'TELLER' ? 'ROLE_TELLER' : 'ROLE_MANAGER';
    headers['X-User-Roles'] = staff.role === 'TELLER' ? 'ROLE_TELLER' : 'ROLE_MANAGER';
  }
  if (staff?.branchId) {
    headers['X-Branch-Id'] = staff.branchId;
  }
  return headers;
}

function getMultipartAuthHeaders(staff?: LoggedInStaff | null): HeadersInit {
  const headers: Record<string, string> = {};
  if (staff?.token) {
    headers['Authorization'] = `Bearer ${staff.token}`;
  }
  if (staff?.id) {
    headers['X-User-Id'] = staff.id;
  }
  if (staff?.role) {
    headers['X-User-Role'] = staff.role === 'TELLER' ? 'ROLE_TELLER' : 'ROLE_MANAGER';
    headers['X-User-Roles'] = staff.role === 'TELLER' ? 'ROLE_TELLER' : 'ROLE_MANAGER';
  }
  if (staff?.branchId) {
    headers['X-Branch-Id'] = staff.branchId;
  }
  return headers;
}

async function parseJsonSafe(res: Response): Promise<any> {
  const text = await res.text();
  if (!text) return {};
  try {
    return JSON.parse(text);
  } catch {
    return { success: false, message: `Phản hồi không hợp lệ (HTTP ${res.status})` };
  }
}

export const ApiService = {
  // --- AUTHENTICATION ---
  async loginStaff(username: string, password: string): Promise<{ success: boolean; staff?: LoggedInStaff; message?: string }> {
    try {
      const cleanUser = username.trim();
      const res = await fetch(`${API_BASE}/api/v1/auth/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          username: cleanUser,
          phoneNumber: cleanUser,
          phoneOrEmail: cleanUser,
          password
        }),
      });
      const data = await res.json();
      if (res.ok && data.success && data.data) {
        const token = data.data.accessToken || data.data.token;
        const payload = data.data.user || data.data;
        const roles: string[] = Array.isArray(payload.roles)
          ? payload.roles
          : (payload.role ? [payload.role] : []);
        const isManagerOrAdmin = roles.some((r: string) => {
          const upper = r.toUpperCase();
          return upper.includes('MANAGER') || upper.includes('ADMIN');
        }) || (payload.role || '').toUpperCase().includes('MANAGER') ||
          (payload.role || '').toUpperCase().includes('ADMIN');

        const staff: LoggedInStaff = {
          id: payload.userId || payload.id || 'staff-' + Date.now(),
          username: payload.username || payload.phoneNumber || cleanUser,
          fullName: payload.fullName || payload.name || (isManagerOrAdmin ? 'Kiểm soát viên' : 'Giao dịch viên'),
          role: isManagerOrAdmin ? 'MANAGER' : 'TELLER',
          branchId: payload.branchId || 'BR_Q1',
          branchName: payload.branchName || (isManagerOrAdmin ? 'Kiểm soát viên Chi nhánh Quận 1' : 'Chi nhánh Quận 1 (TP.HCM)'),
          token,
        };
        return { success: true, staff };
      }
      return { success: false, message: data.message || 'Đăng nhập không thành công' };
    } catch (err: any) {
      return { success: false, message: err.message || 'Không thể kết nối API Gateway' };
    }
  },

  // --- CASH DEPOSITS ---
  async fetchVaultSummary(staff?: LoggedInStaff | null): Promise<VaultSummary | null> {
    try {
      // Thử gọi /api/v1/cash/vault/summary trước, nếu cần fallback sang /vault-summary
      let res = await authFetch(`${API_BASE}/api/v1/cash/vault/summary`, {
        headers: getAuthHeaders(staff),
      });
      if (!res.ok) {
        res = await authFetch(`${API_BASE}/api/v1/cash/vault-summary`, {
          headers: getAuthHeaders(staff),
        });
      }
      if (res.ok) {
        const json = await res.json();
        if (json.data) return json.data;
      }
      return null;
    } catch {
      return null;
    }
  },

  async fetchDeposits(staff?: LoggedInStaff | null): Promise<CashDeposit[]> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/cash/deposits`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await res.json();
        if (Array.isArray(json.data)) {
          return json.data.map((item: any) => ({
            id: item.id || item.depositCode,
            code: item.depositCode || item.code,
            customerName: item.customerName,
            accountNumber: item.accountNumber,
            citizenId: item.citizenId,
            phoneNumber: item.phoneNumber,
            amount: Number(item.amount),
            makerName: item.makerName || item.makerId || 'Giao dịch viên',
            makerId: item.makerId,
            checkerName: item.checkerName || item.checkerId,
            status: item.status,
            timestamp: item.createdAt || item.timestamp || new Date().toISOString(),
            note: item.note,
            hash: item.receiptHash || item.hash,
            rejectionReason: item.rejectionReason,
          }));
        }
      }
      return [];
    } catch {
      return [];
    }
  },

  async createDeposit(
    staff: LoggedInStaff,
    data: { accountNumber: string; customerName: string; amount: number; note: string; citizenId?: string; phoneNumber?: string }
  ): Promise<{ success: boolean; data?: any; message?: string }> {
    try {
      const idemKey = 'dep_fe_' + Date.now() + '_' + Math.floor(Math.random() * 10000);
      const res = await authFetch(`${API_BASE}/api/v1/cash/deposits`, {
        method: 'POST',
        headers: {
          ...getAuthHeaders(staff),
          'Idempotency-Key': idemKey,
        },
        body: JSON.stringify({
          accountNumber: data.accountNumber,
          customerName: data.customerName,
          amount: data.amount,
          currency: 'VND',
          branchId: staff.branchId,
          makerId: staff.id,
          note: data.note,
          idempotencyKey: idemKey,
        }),
      });
      const json = await res.json();
      if (res.ok && json.success) {
        return { success: true, data: json.data, message: json.message };
      }
      return { success: false, message: json.message || 'Lỗi khi lập lệnh nạp tiền' };
    } catch (err: any) {
      return { success: false, message: err.message };
    }
  },

  async approveDeposit(staff: LoggedInStaff, depositId: string): Promise<{ success: boolean; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/cash/deposits/${depositId}/approve`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify({
          checkerId: staff.id,
          role: 'ROLE_MANAGER',
        }),
      });
      const json = await res.json();
      if (res.ok && json.success) {
        return { success: true, message: json.message };
      }
      return { success: false, message: json.message || 'Lỗi khi phê duyệt nạp tiền' };
    } catch (err: any) {
      return { success: false, message: err.message };
    }
  },

  async rejectDeposit(staff: LoggedInStaff, depositId: string, reason: string): Promise<{ success: boolean; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/cash/deposits/${depositId}/reject`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify({
          checkerId: staff.id,
          role: 'ROLE_MANAGER',
          reason,
        }),
      });
      const json = await res.json();
      if (res.ok && json.success) {
        return { success: true, message: json.message };
      }
      return { success: false, message: json.message || 'Lỗi khi từ chối nạp tiền' };
    } catch (err: any) {
      return { success: false, message: err.message };
    }
  },

  // --- P2P TRANSFERS & TRA CỨU KHÁCH HÀNG ---
  async lookupRecipientInfo(
    staff?: LoggedInStaff | null,
    queryValue: string = '',
    method: SearchMethod = 'PHONE'
  ): Promise<{ ownerId?: string; fullName?: string; walletId?: string; accountNumber?: string; phoneNumber?: string; citizenId?: string; balance?: number; kycTier?: string; status?: string } | null> {
    try {
      const clean = queryValue.trim();
      if (!clean) return null;
      const paramKey =
        method === 'CITIZEN_ID'
          ? 'citizenId'
          : method === 'ACCOUNT_NUMBER'
            ? 'walletId'
            : 'phoneNumber';
      const res = await authFetch(`${API_BASE}/api/v1/wallets/recipient-info?${paramKey}=${encodeURIComponent(clean)}`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await res.json();
        if (json.success && json.data) {
          return {
            ownerId: json.data.ownerId || json.data.userId,
            fullName: json.data.fullName || json.data.customerName,
            walletId: json.data.walletId || json.data.id,
            accountNumber: json.data.accountNumber || json.data.walletId,
            phoneNumber: json.data.phoneNumber || (method === 'PHONE' ? clean : ''),
            citizenId: json.data.citizenId || (method === 'CITIZEN_ID' ? clean : undefined),
            balance: json.data.balance !== undefined ? Number(json.data.balance) : 0,
            kycTier: json.data.kycTier,
            status: json.data.status || 'ACTIVE',
          };
        }
      }
      return null;
    } catch {
      return null;
    }
  },

  async transferP2p(
    staff: LoggedInStaff,
    data: { senderPhone: string; receiverPhone: string; amount: number; note: string }
  ): Promise<{ success: boolean; message: string; data?: any }> {
    try {
      // 1. Tra cứu người gửi và người nhận để lấy userId
      const [senderInfo, receiverInfo] = await Promise.all([
        this.lookupRecipientInfo(staff, data.senderPhone),
        this.lookupRecipientInfo(staff, data.receiverPhone),
      ]);

      if (!senderInfo || !senderInfo.ownerId) {
        return { success: false, message: `Không tìm thấy ví của người gửi (SĐT: ${data.senderPhone})` };
      }
      if (!receiverInfo || !receiverInfo.ownerId) {
        return { success: false, message: `Không tìm thấy ví của người nhận (SĐT: ${data.receiverPhone})` };
      }

      const idemKey = 'tf_fe_' + Date.now() + '_' + Math.floor(Math.random() * 10000);
      const res = await authFetch(`${API_BASE}/api/v1/payments/transfer`, {
        method: 'POST',
        headers: {
          ...getAuthHeaders(staff),
          'Idempotency-Key': idemKey,
        },
        body: JSON.stringify({
          sourceUserId: senderInfo.ownerId,
          targetUserId: receiverInfo.ownerId,
          amount: data.amount,
          currency: 'VND',
          note: data.note || 'Chuyển tiền ví điện tử',
          idempotencyKey: idemKey,
        }),
      });
      const json = await res.json();
      if (res.ok && json.success) {
        return { success: true, message: json.message || 'Chuyển tiền P2P thành công', data: json.data };
      }
      return { success: false, message: json.message || 'Chuyển tiền thất bại' };
    } catch (err: any) {
      return { success: false, message: err.message || 'Lỗi mạng khi thực hiện chuyển tiền' };
    }
  },

  // --- LOAN APPROVALS ---
  async fetchPendingLoans(staff?: LoggedInStaff | null): Promise<LoanApplication[]> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/loans/pending`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await res.json();
        if (Array.isArray(json.data)) {
          const knownMap: Record<string, { name: string; phone: string }> = {
            'a11ce000-0000-0000-0000-000000000001': { name: 'ALICE NGUYEN', phone: '0901234567' },
            '574317da-37d4-4a29-aff9-e97454947c98': { name: 'BÙI VĂN DĨ', phone: '0987654322' },
            '2db12d83-d354-4e9c-8538-eab4e0307370': { name: 'BÙI VĂN DĨ', phone: '0987654321' },
            '497260ee-3b16-4199-9675-fb8a5f8e15d1': { name: 'ALICE NGUYEN', phone: '0901234567' },
          };

          return json.data.map((item: any) => {
            const uid = item.userId || '';
            const matched = knownMap[uid];
            const resolvedName = item.customerName || (matched ? matched.name : (uid && !uid.includes('-') ? uid : `KHÁCH HÀNG ${uid.substring(0, 8).toUpperCase()}`));
            const resolvedPhone = item.phoneNumber || (matched ? matched.phone : '0901234567');

            return {
              id: item.id,
              userId: item.userId,
              contractNumber: item.contractNumber,
              customerName: resolvedName,
              phoneNumber: resolvedPhone,
              productType: item.productType || item.productCode,
              productCode: item.productCode || item.productType,
              productName: item.productName || 'Vay Tiêu Dùng Sen Hồng',
              amount: Number(item.principalAmount || item.amount || 0),
              termMonths: Number(item.termMonths || 6),
              interestRateYear: Number(item.annualInterestRate || item.interestRateYear || 14.4),
              purpose: item.purpose || 'Chi tiêu cá nhân',
              status: item.status || 'PENDING_APPROVAL',
              monthlyEstimate: Number(item.monthlyPayment || item.monthlyEstimate || 0),
              createdAt: item.createdAt || new Date().toISOString(),
              approvedBy: item.approvedBy,
              rejectReason: item.rejectReason || item.rejectionReason,
              rejectionReason: item.rejectReason || item.rejectionReason,
              cicGroup: item.cicGroup,
              cicGroupName: item.cicGroupName,
              overdueDays: item.overdueDays,
              riskProvisionAmount: item.riskProvisionAmount,
            };
          });
        }
      }
      return [];
    } catch {
      return [];
    }
  },

  async approveLoan(staff: LoggedInStaff, loanId: string): Promise<{ success: boolean; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/loans/${loanId}/approve`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const json = await res.json();
      if (res.ok && json.success) {
        return { success: true, message: json.message || 'Phê duyệt khoản vay và giải ngân thành công' };
      }
      return { success: false, message: json.message || 'Lỗi khi duyệt khoản vay' };
    } catch (err: any) {
      return { success: false, message: err.message };
    }
  },

  async rejectLoan(staff: LoggedInStaff, loanId: string, reason: string): Promise<{ success: boolean; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/loans/${loanId}/reject?reason=${encodeURIComponent(reason)}`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const json = await res.json();
      if (res.ok && json.success) {
        return { success: true, message: json.message || 'Từ chối hồ sơ vay thành công' };
      }
      return { success: false, message: json.message || 'Lỗi khi từ chối hồ sơ vay' };
    } catch (err: any) {
      return { success: false, message: err.message };
    }
  },

  // --- ADMIN / DIRECTOR: ACCOUNT DIRECTORY & FILTER ---
  async fetchAdminAccounts(
    staff: LoggedInStaff,
    filters?: { keyword?: string; status?: string; minBalance?: number; maxBalance?: number }
  ): Promise<AdminAccount[]> {
    try {
      const params = new URLSearchParams();
      if (filters?.keyword) params.append('keyword', filters.keyword);
      if (filters?.status && filters.status !== 'ALL') params.append('status', filters.status);
      if (filters?.minBalance !== undefined && filters.minBalance > 0) params.append('minBalance', filters.minBalance.toString());
      if (filters?.maxBalance !== undefined && filters.maxBalance > 0) params.append('maxBalance', filters.maxBalance.toString());

      const url = `${API_BASE}/api/v1/wallets/admin/accounts${params.toString() ? '?' + params.toString() : ''}`;
      const res = await fetch(url, { headers: getAuthHeaders(staff) });
      if (res.ok) {
        const json = await res.json();
        if (Array.isArray(json.data)) {
          return json.data.map((item: any) => ({
            id: item.id || item.walletId,
            walletId: item.walletId || item.id,
            accountNumber: item.accountNumber || item.id,
            userId: item.userId || item.ownerId,
            customerName: item.customerName || 'Khách hàng',
            phoneNumber: item.phoneNumber || 'N/A',
            citizenId: item.citizenId || '',
            balance: Number(item.balance || 0),
            overdraftLimit: Number(item.overdraftLimit || 0),
            currency: item.currency || 'VND',
            status: item.status || 'ACTIVE',
            kycTier: item.kycTier || 'TIER_1',
            createdAt: item.createdAt,
            updatedAt: item.updatedAt,
            branchName: item.branchName || 'Chi nhánh Quận 1 (TP.HCM)',
          }));
        }
      }
      return [];
    } catch (e) {
      console.error('fetchAdminAccounts error:', e);
      return [];
    }
  },

  async updateWalletStatus(
    staff: LoggedInStaff,
    walletId: string,
    status: 'ACTIVE' | 'BLOCKED'
  ): Promise<{ success: boolean; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/wallets/admin/accounts/${walletId}/status?status=${status}`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const json = await res.json();
      if (res.ok && json.success) {
        return { success: true, message: json.message || `Cập nhật trạng thái ví thành công: ${status}` };
      }
      return { success: false, message: json.message || 'Lỗi khi cập nhật trạng thái ví' };
    } catch (err: any) {
      return { success: false, message: err.message };
    }
  },

  // --- TÍNH NĂNG 4.1: HẠN MỨC THẤU CHI (OVERDRAFT LIMIT) ---
  async setOverdraftLimit(
    staff: LoggedInStaff,
    walletId: string,
    limit: number
  ): Promise<{ success: boolean; message?: string; data?: any }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/wallets/admin/accounts/${walletId}/overdraft-limit?limit=${limit}`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const json = await res.json();
      if (res.ok && json.success) {
        return { success: true, message: json.message || 'Cập nhật hạn mức thấu chi thành công', data: json.data };
      }
      return { success: false, message: json.message || 'Lỗi khi cập nhật hạn mức thấu chi' };
    } catch (err: any) {
      return { success: false, message: err.message };
    }
  },

  async accrueOverdraftInterest(
    staff?: LoggedInStaff | null,
    annualRate: number = 16.0,
    days: number = 1
  ): Promise<{ success: boolean; message: string; data?: any }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/wallets/admin/overdraft-interest/accrue?annualRate=${annualRate}&daysInPeriod=${days}`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const json = await res.json();
      if (res.ok && json.success) {
        return { success: true, message: json.message || 'Tính lãi vay thấu chi thành công', data: json.data };
      }
      return { success: false, message: json.message || 'Lỗi tính lãi thấu chi' };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi kết nối tính lãi thấu chi' };
    }
  },

  // --- LEDGER RECONCILIATION & JOURNAL ENTRIES ---
  async fetchLedgerBalanceCheck(staff?: LoggedInStaff | null): Promise<LedgerReconciliation | null> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/ledger/accounts/balance-check`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await res.json();
        const data = json.data;
        if (data) {
          const totalDebit = Number(data.totalDebit || 0);
          const totalCredit = Number(data.totalCredit || 0);
          const delta = Math.abs(totalDebit - totalCredit);
          return {
            totalDebit,
            totalCredit,
            delta,
            balanced: data.balanced ?? (delta === 0),
            generatedAt: data.reconciledAt || new Date().toISOString(),
          };
        }
      }
      return null;
    } catch (e) {
      console.error('fetchLedgerBalanceCheck error:', e);
      return null;
    }
  },

  async fetchEodReadiness(staff?: LoggedInStaff | null): Promise<any> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/ledger/admin/eod/readiness`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await res.json();
        return json.data || null;
      }
      return null;
    } catch (e) {
      console.error('fetchEodReadiness error:', e);
      return null;
    }
  },

  async fetchEodChecksum(staff?: LoggedInStaff | null): Promise<any> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/ledger/admin/eod/checksum`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await res.json();
        return json.data || null;
      }
      return null;
    } catch (e) {
      console.error('fetchEodChecksum error:', e);
      return null;
    }
  },

  async closeEndOfDay(
    staff?: LoggedInStaff | null,
    force: boolean = false,
    notes?: string
  ): Promise<{ success: boolean; message: string; data?: any }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/ledger/admin/eod/close-day`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify({ force, notes }),
      });
      const json = await res.json();
      if (res.ok && json.success) {
        return { success: true, message: json.message || 'Khóa sổ kế toán cuối ngày thành công', data: json.data };
      }
      return { success: false, message: json.message || 'Lỗi khóa sổ cuối ngày' };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi kết nối khóa sổ cuối ngày' };
    }
  },

  async fetchPaymentEodGate(staff?: LoggedInStaff | null): Promise<any> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/payments/ops/eod-gate`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await res.json();
        return json.data || null;
      }
      return null;
    } catch (e) {
      console.error('fetchPaymentEodGate error:', e);
      return null;
    }
  },

  async drainPaymentOutbox(staff?: LoggedInStaff | null): Promise<{ success: boolean; message?: string; data?: any }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/payments/ops/outbox/drain`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi xả outbox' };
    }
  },

  async accrueCasaInterest(
    staff?: LoggedInStaff | null,
    annualRate: number = 0.2,
    days: number = 30
  ): Promise<{ success: boolean; message: string; data?: any }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/wallets/admin/casa-interest/accrue?annualRate=${annualRate}&daysInPeriod=${days}`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const json = await res.json();
      if (res.ok && json.success) {
        return { success: true, message: json.message || 'Tính lãi tiền gửi không kỳ hạn CASA thành công', data: json.data };
      }
      return { success: false, message: json.message || 'Lỗi tính lãi CASA' };
    } catch (e: any) {
      return { success: false, message: e.message };
    }
  },

  async fetchJournalEntries(staff?: LoggedInStaff | null): Promise<LedgerJournalEntry[]> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/ledger/entries`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await res.json();
        if (Array.isArray(json.data)) {
          return json.data.map((item: any) => ({
            id: item.id || item.entryId,
            transactionId: item.transactionId || item.referenceId || 'N/A',
            transactionType: item.transactionType || item.type || 'P2P_TRANSFER',
            description: item.description || 'Giao dịch chuyển tiền / nạp rút',
            status: item.status || 'POSTED',
            totalDebit: Number(item.totalDebit || 0),
            totalCredit: Number(item.totalCredit || 0),
            postings: Array.isArray(item.postings) ? item.postings.map((p: any) => ({
              id: p.id,
              accountId: p.accountId,
              accountNumber: p.accountNumber,
              accountName: p.accountName,
              type: p.type || p.entryType,
              amount: Number(p.amount || 0),
              currency: p.currency || 'VND',
            })) : [],
            createdAt: item.createdAt || item.postedAt || new Date().toISOString(),
          }));
        }
      }
      return [];
    } catch (e) {
      console.error('fetchJournalEntries error:', e);
      return [];
    }
  },

  // --- eKYC Management ---
  mapKycItem(item: any): KycApplication {
    return {
      id: item.id || '',
      userId: item.userId,
      documentType: item.documentType || 'CCCD',
      documentNumber: item.documentNumber || '',
      frontImageUrl: item.frontImageUrl,
      backImageUrl: item.backImageUrl,
      faceImageUrl: item.faceImageUrl,
      chipPhotoBase64: item.chipPhotoBase64,
      verificationStatus: item.verificationStatus || 'PENDING',
      rejectReason: item.rejectReason,
      currentKycTier: item.currentKycTier || 'UNVERIFIED',
      livenessScore: item.livenessScore !== undefined && item.livenessScore !== null ? Number(item.livenessScore) : undefined,
      faceSimilarity: item.faceSimilarity !== undefined && item.faceSimilarity !== null ? Number(item.faceSimilarity) : undefined,
      ekycSessionId: item.ekycSessionId,
      decision: item.decision,
      ocrExtractedData: item.ocrExtractedData || undefined,
      createdAt: item.createdAt || new Date().toISOString(),
      verifiedAt: item.verifiedAt,
    };
  },

  async fetchPendingKyc(staff?: LoggedInStaff | null): Promise<KycApplication[]> {
    return this.fetchKycApplications(staff, 'PENDING');
  },

  async fetchKycApplications(
    staff?: LoggedInStaff | null,
    status: string = 'ALL'
  ): Promise<KycApplication[]> {
    try {
      const url = `${API_BASE}/api/v1/kyc/applications?status=${encodeURIComponent(status)}`;
      let res = await authFetch(url, { headers: getAuthHeaders(staff) });
      if (!res.ok && status.toUpperCase() === 'PENDING') {
        res = await authFetch(`${API_BASE}/api/v1/kyc/pending`, {
          headers: getAuthHeaders(staff),
        });
      }
      if (res.ok) {
        const json = await res.json();
        if (Array.isArray(json.data)) {
          return json.data.map((item: any) => this.mapKycItem(item));
        }
      }
      return [];
    } catch (e) {
      console.error('fetchKycApplications error:', e);
      return [];
    }
  },

  async fetchCustomerEkycStatus(
    staff: LoggedInStaff | null,
    customerUserId: string
  ): Promise<KycApplication | null> {
    try {
      const res = await authFetch(
        `${API_BASE}/api/v1/kyc/status?ownerId=${encodeURIComponent(customerUserId)}`,
        { headers: getAuthHeaders(staff) }
      );
      if (!res.ok) return null;
      const json = await res.json();
      if (json.success && json.data) {
        return this.mapKycItem(json.data);
      }
      return null;
    } catch {
      return null;
    }
  },

  async reviewKyc(
    staff: LoggedInStaff | null,
    kycId: string,
    status: 'APPROVED' | 'REJECTED',
    reason?: string
  ): Promise<{ success: boolean; message: string }> {
    try {
      const query = new URLSearchParams({ status });
      if (reason) query.set('reason', reason);
      const res = await authFetch(`${API_BASE}/api/v1/kyc/${kycId}/review?${query.toString()}`, {
        method: 'PUT',
        headers: getAuthHeaders(staff),
      });
      const data = await res.json();
      if (res.ok && data.success) {
        return { success: true, message: data.message || 'Cập nhật trạng thái duyệt eKYC thành công' };
      }
      return { success: false, message: data.message || 'Thao tác không thành công' };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi kết nối duyệt eKYC' };
    }
  },

  // Lấy ảnh giấy tờ eKYC từ identity-service (GET /api/v1/kyc/images/{imageType}?ownerId=...)
  // Gateway luôn ghi đè header X-User-Id bằng JWT của cán bộ nên phải truyền ownerId qua query param;
  // BE chỉ chấp nhận ownerId khi người gọi là ROLE_MANAGER (kiểm duyệt portal).
  async fetchKycImage(
    staff: LoggedInStaff | null,
    customerUserId: string,
    imageType: 'front' | 'back' | 'selfie' | 'chip'
  ): Promise<string | null> {
    try {
      const res = await authFetch(
        `${API_BASE}/api/v1/kyc/images/${imageType}?ownerId=${encodeURIComponent(customerUserId)}&_t=${Date.now()}`,
        { headers: getAuthHeaders(staff) }
      );
      if (!res.ok) return null;
      const blob = await res.blob();
      if (!blob.size) return null;
      return URL.createObjectURL(blob);
    } catch {
      return null;
    }
  },

  // --- Admin Savings Accounts ---
  async fetchAdminSavings(staff?: LoggedInStaff | null): Promise<AdminSavingsAccount[]> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/savings/admin/accounts`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await res.json();
        if (Array.isArray(json.data)) {
          return json.data.map((item: any) => ({
            id: item.id,
            userId: item.userId,
            walletId: item.walletId,
            accountNumber: item.accountNumber,
            productType: item.productType || 'TERM_DEPOSIT',
            productName: item.productName || 'Tiết kiệm có kỳ hạn',
            principal: Number(item.principal || 0),
            interestRate: Number(item.interestRate || 0),
            termMonths: Number(item.termMonths || 0),
            expectedInterest: Number(item.expectedInterest || 0),
            accruedInterest: Number(item.accruedInterest || 0),
            rolloverType: item.rolloverType || 'PRINCIPAL_AND_INTEREST',
            status: item.status || 'ACTIVE',
            startDate: item.startDate || new Date().toISOString().split('T')[0],
            maturityDate: item.maturityDate || new Date().toISOString().split('T')[0],
          }));
        }
      }
      return [];
    } catch (e) {
      console.error('fetchAdminSavings error:', e);
      return [];
    }
  },

  async withdrawSavingsPartial(
    staff: LoggedInStaff | null,
    savingsId: string,
    amount: number,
    pinToken?: string
  ): Promise<{ success: boolean; message: string; data?: any }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/savings/accounts/${savingsId}/withdraw-partial`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify({ withdrawAmount: amount, pinToken }),
      });
      const json = await res.json();
      if (res.ok && json.success) {
        return { success: true, message: json.message || 'Rút gốc từng phần thành công', data: json.data };
      }
      return { success: false, message: json.message || 'Lỗi rút gốc từng phần' };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi kết nối rút gốc từng phần' };
    }
  },

  // --- Customer Support Helpdesk ---
  async fetchSupportTickets(staff?: LoggedInStaff | null): Promise<SupportTicket[]> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/support/admin/tickets`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await res.json();
        if (Array.isArray(json.data)) {
          return json.data;
        }
      }
      return [];
    } catch (e) {
      console.error('fetchSupportTickets error:', e);
      return [];
    }
  },

  async fetchTicketDetail(staff: LoggedInStaff | null, ticketId: string): Promise<{ ticket: SupportTicket; messages: TicketMessage[] } | null> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/support/tickets/${ticketId}`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await res.json();
        if (json.data) {
          return json.data;
        }
      }
      return null;
    } catch (e) {
      console.error('fetchTicketDetail error:', e);
      return null;
    }
  },

  async sendTicketReply(staff: LoggedInStaff | null, ticketId: string, content: string): Promise<{ success: boolean; message: string; data?: TicketMessage }> {
    try {
      const query = new URLSearchParams({ content, senderType: 'STAFF' });
      const res = await authFetch(`${API_BASE}/api/v1/support/tickets/${ticketId}/messages?${query.toString()}`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const data = await res.json();
      if (res.ok && data.success) {
        return { success: true, message: data.message || 'Phản hồi thành công', data: data.data };
      }
      return { success: false, message: data.message || 'Không thể gửi phản hồi' };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi gửi tin nhắn phản hồi' };
    }
  },

  async resolveSupportTicket(staff: LoggedInStaff | null, ticketId: string, notes?: string): Promise<{ success: boolean; message: string }> {
    try {
      const query = new URLSearchParams();
      if (notes) query.set('resolutionNotes', notes);
      const res = await authFetch(`${API_BASE}/api/v1/support/tickets/${ticketId}/resolve?${query.toString()}`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const data = await res.json();
      if (res.ok && data.success) {
        return { success: true, message: data.message || 'Đã giải quyết yêu cầu hỗ trợ' };
      }
      return { success: false, message: data.message || 'Không thể giải quyết ticket' };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi xử lý yêu cầu' };
    }
  },

  async closeSupportTicket(staff: LoggedInStaff | null, ticketId: string): Promise<{ success: boolean; message: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/support/tickets/${ticketId}/close`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const data = await res.json();
      if (res.ok && data.success) {
        return { success: true, message: data.message || 'Đã đóng yêu cầu hỗ trợ' };
      }
      return { success: false, message: data.message || 'Không thể đóng ticket' };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi đóng ticket' };
    }
  },

  // --- Export Statements & Receipts ---
  async exportTransactionsCsv(staff?: LoggedInStaff | null, walletId?: string): Promise<Blob | null> {
    try {
      const query = new URLSearchParams();
      if (walletId) query.set('walletId', walletId);
      const res = await authFetch(`${API_BASE}/api/v1/transactions/export/csv?${query.toString()}`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        return await res.blob();
      }
      return null;
    } catch (e) {
      console.error('exportTransactionsCsv error:', e);
      return null;
    }
  },

  async downloadReceiptPdf(staff: LoggedInStaff | null, txId: string): Promise<Blob | null> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/transactions/${txId}/receipt.pdf`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        return await res.blob();
      }
      return null;
    } catch (e) {
      console.error('downloadReceiptPdf error:', e);
      return null;
    }
  },

  // --- AML Large Transactions Monitoring (Luật PCRT 2022) ---
  async fetchAmlLargeTransactions(
    staff?: LoggedInStaff | null,
    minAmount: number = 400000000,
    page: number = 0,
    size: number = 50
  ): Promise<AmlReportResponse | null> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/transactions/aml/large?minAmount=${minAmount}&page=${page}&size=${size}`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await res.json();
        if (json.data) {
          return json.data;
        }
      }
      return null;
    } catch (e) {
      console.error('fetchAmlLargeTransactions error:', e);
      return null;
    }
  },

  // --- Dispute & Refund Operations (Tra soát & Hoàn tiền) ---
  async fetchDisputes(
    staff?: LoggedInStaff | null,
    status?: string,
    page: number = 0,
    size: number = 20
  ): Promise<{ content: DisputeCase[]; totalElements: number } | null> {
    try {
      const query = new URLSearchParams({ page: String(page), size: String(size) });
      if (status && status !== 'ALL') query.set('status', status);
      const res = await authFetch(`${API_BASE}/api/v1/payments/disputes?${query}`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await res.json();
        return json.data || null;
      }
      return null;
    } catch (e) {
      console.error('fetchDisputes error:', e);
      return null;
    }
  },

  async fetchDisputeDetail(
    staff: LoggedInStaff | null,
    disputeId: string
  ): Promise<DisputeCase | null> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/payments/disputes/${disputeId}`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await res.json();
        return json.data || null;
      }
      return null;
    } catch (e) {
      console.error('fetchDisputeDetail error:', e);
      return null;
    }
  },

  async fetchDisputeEvents(
    staff: LoggedInStaff | null,
    disputeId: string
  ): Promise<DisputeEvent[]> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/payments/disputes/${disputeId}/events`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await res.json();
        return json.data || [];
      }
      return [];
    } catch (e) {
      console.error('fetchDisputeEvents error:', e);
      return [];
    }
  },

  async assignDispute(
    staff: LoggedInStaff,
    disputeId: string,
    assigneeId: string,
    note?: string
  ): Promise<{ success: boolean; data?: DisputeCase; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/payments/disputes/${disputeId}/assign`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify({ assigneeId, note }),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi phân công tra soát' };
    }
  },

  async resolveDispute(
    staff: LoggedInStaff,
    disputeId: string,
    action: 'REFUND' | 'REJECT',
    resolutionNote: string
  ): Promise<{ success: boolean; data?: DisputeCase; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/payments/disputes/${disputeId}/resolve`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify({ action, resolutionNote }),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi xử lý kết luận tra soát' };
    }
  },

  async executeManualReversal(
    staff: LoggedInStaff,
    transactionId: string,
    reason: string
  ): Promise<{ success: boolean; data?: any; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/payments/transactions/${transactionId}/reversal`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify({ reason }),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi đảo bút toán thủ công' };
    }
  },

  // --- Notification Operations (DLQ, Health, Test Push) ---
  async fetchNotificationDlqStats(
    staff: LoggedInStaff
  ): Promise<NotificationDlqStats | null> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/notifications/ops/dlq/stats`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await res.json();
        return json.data || null;
      }
      return null;
    } catch (e) {
      console.error('fetchNotificationDlqStats error:', e);
      return null;
    }
  },

  async retryNotificationDlq(
    staff: LoggedInStaff,
    maxMessages: number = 50
  ): Promise<{ success: boolean; data?: any; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/notifications/ops/dlq/retry?maxMessages=${maxMessages}`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi xử lý retry DLQ' };
    }
  },

  async purgeNotificationDlq(
    staff: LoggedInStaff
  ): Promise<{ success: boolean; data?: any; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/notifications/ops/dlq/purge`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi dọn sạch DLQ' };
    }
  },

  async fetchNotificationProviderHealth(
    staff: LoggedInStaff
  ): Promise<NotificationProviderHealth | null> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/notifications/ops/providers/health`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await res.json();
        return json.data || null;
      }
      return null;
    } catch (e) {
      console.error('fetchNotificationProviderHealth error:', e);
      return null;
    }
  },

  async sendTestNotification(
    staff: LoggedInStaff,
    req: TestPushRequest
  ): Promise<{ success: boolean; data?: any; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/notifications/ops/test-push`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(req),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi gửi thông báo kiểm thử' };
    }
  },

  // --- Staff IAM Administration (Quản trị nhân sự chi nhánh) ---
  async fetchStaffMembers(
    staff: LoggedInStaff,
    branchId?: string,
    role?: string,
    status?: string
  ): Promise<StaffMember[]> {
    try {
      const params = new URLSearchParams();
      if (branchId && branchId !== 'ALL') params.set('branchId', branchId);
      if (role && role !== 'ALL') params.set('role', role);
      if (status && status !== 'ALL') params.set('status', status);

      const url = `${API_BASE}/api/v1/staff${params.toString() ? `?${params}` : ''}`;
      const res = await fetch(url, { headers: getAuthHeaders(staff) });
      if (res.ok) {
        const json = await res.json();
        return json.data || [];
      }
      return [];
    } catch (e) {
      console.error('fetchStaffMembers error:', e);
      return [];
    }
  },

  async createStaffMember(
    staff: LoggedInStaff,
    payload: CreateStaffPayload
  ): Promise<{ success: boolean; data?: StaffMember; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/staff`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi tạo mới cán bộ' };
    }
  },

  async updateStaffMember(
    staff: LoggedInStaff,
    staffId: string,
    payload: { fullName: string; email: string; role: string; branchId: string }
  ): Promise<{ success: boolean; data?: StaffMember; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/staff/${staffId}`, {
        method: 'PUT',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi cập nhật cán bộ' };
    }
  },

  async lockStaffMember(
    staff: LoggedInStaff,
    staffId: string,
    reason: string
  ): Promise<{ success: boolean; data?: StaffMember; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/staff/${staffId}/lock`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify({ reason }),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi khóa tài khoản cán bộ' };
    }
  },

  async unlockStaffMember(
    staff: LoggedInStaff,
    staffId: string
  ): Promise<{ success: boolean; data?: StaffMember; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/staff/${staffId}/unlock`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi mở khóa tài khoản cán bộ' };
    }
  },

  async resetStaffPassword(
    staff: LoggedInStaff,
    staffId: string,
    newPassword: string
  ): Promise<{ success: boolean; data?: StaffMember; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/staff/${staffId}/reset-password`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify({ newPassword }),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi đặt lại mật khẩu cán bộ' };
    }
  },

  // --- RESILIENCE & OBSERVABILITY ---
  async fetchResilienceDashboard(staff: LoggedInStaff): Promise<ResilienceDashboardData | null> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/payments/ops/resilience`, {
        headers: getAuthHeaders(staff),
      });
      if (!res.ok) return null;
      const json = await res.json();
      return json.data || null;
    } catch {
      return null;
    }
  },

  // --- REPORTING & EXPORT DOWNLOAD ---
  async downloadExportFile(staff: LoggedInStaff, endpointUrl: string, suggestedFilename: string): Promise<{ success: boolean; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}${endpointUrl}`, {
        headers: getAuthHeaders(staff),
      });
      if (!res.ok) {
        return { success: false, message: `Lỗi tải file (${res.status} ${res.statusText})` };
      }
      const blob = await res.blob();
      const blobUrl = window.URL.createObjectURL(blob);
      const link = document.createElement('a');
      link.href = blobUrl;
      link.download = suggestedFilename;
      document.body.appendChild(link);
      link.click();
      document.body.removeChild(link);
      window.URL.revokeObjectURL(blobUrl);
      return { success: true };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi tải xuống báo cáo' };
    }
  },

  // --- AML Case Management (Luật PCRT 2022) ---
  async fetchAmlCases(staff: LoggedInStaff | null, status?: string): Promise<AmlCase[]> {
    try {
      const query = status && status !== 'ALL' ? `?status=${encodeURIComponent(status)}` : '';
      const res = await authFetch(`${API_BASE}/api/v1/aml/cases${query}`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await res.json();
        if (Array.isArray(json.data)) {
          return json.data.map((item: any) => ({
            id: item.id,
            transactionId: item.transactionId,
            customerId: item.customerId,
            status: item.status,
            reason: item.reason,
            assignedTo: item.assignedTo,
            createdBy: item.createdBy,
            riskScore: item.riskScore,
            sourceChannel: item.sourceChannel,
            slaDueAt: item.slaDueAt,
            createdAt: item.createdAt,
            updatedAt: item.updatedAt,
            closedAt: item.closedAt,
            version: item.version,
          }));
        }
      }
      return [];
    } catch (e) {
      console.error('fetchAmlCases error:', e);
      return [];
    }
  },

  async createAmlCase(
    staff: LoggedInStaff,
    payload: CreateAmlCasePayload
  ): Promise<{ success: boolean; data?: AmlCase; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/aml/cases`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi tạo hồ sơ AML' };
    }
  },

  async assignAmlCase(
    staff: LoggedInStaff,
    caseId: string,
    assigneeId: string,
    reason: string
  ): Promise<{ success: boolean; data?: AmlCase; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/aml/cases/${caseId}/assign`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify({ assigneeId, reason }),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi phân công điều tra AML' };
    }
  },

  async updateAmlCaseStatus(
    staff: LoggedInStaff,
    caseId: string,
    status: string,
    reason: string
  ): Promise<{ success: boolean; data?: AmlCase; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/aml/cases/${caseId}/status`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify({ status, reason }),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi chuyển trạng thái hồ sơ AML' };
    }
  },

  async fetchAmlCaseEvents(staff: LoggedInStaff | null, caseId: string): Promise<AmlCaseEvent[]> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/aml/cases/${caseId}/events`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await res.json();
        if (Array.isArray(json.data)) {
          return json.data;
        }
      }
      return [];
    } catch (e) {
      console.error('fetchAmlCaseEvents error:', e);
      return [];
    }
  },

  // --- XOÁ TÀI KHOẢN KHÁCH HÀNG (Admin / Giám đốc) ---
  async deleteCustomerAccount(
    staff: LoggedInStaff,
    walletId: string
  ): Promise<{ success: boolean; message?: string; data?: any }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/wallets/admin/accounts/${walletId}`, {
        method: 'DELETE',
        headers: getAuthHeaders(staff),
      });
      const json = await res.json();
      if (res.ok && json.success) {
        return { success: true, message: json.message || 'Xoá tài khoản khách hàng thành công', data: json.data };
      }
      return { success: false, message: json.message || 'Lỗi khi xoá tài khoản khách hàng' };
    } catch (err: any) {
      return { success: false, message: err.message || 'Lỗi kết nối khi xoá tài khoản' };
    }
  },

  // --- XEM CHI TIẾT & TẠO KHÁCH HÀNG (Teller / Manager / Admin) ---
  async fetchCustomerDetail(
    staff: LoggedInStaff,
    userId: string
  ): Promise<{ success: boolean; data?: CustomerDetail; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/customers/${userId}/detail`, {
        headers: getAuthHeaders(staff),
      });
      const json = await res.json().catch(() => null);
      if (res.ok) {
        if (json?.success && json?.data) {
          return { success: true, data: json.data as CustomerDetail, message: json.message };
        }
        return { success: false, message: json?.message || 'Không lấy được chi tiết khách hàng' };
      }
      const serverMsg = json?.message || json?.detail;
      if (res.status === 403) {
        return { success: false, message: serverMsg || 'Bạn không có quyền xem chi tiết khách hàng này' };
      }
      if (res.status === 404) {
        return { success: false, message: serverMsg || 'Không tìm thấy khách hàng' };
      }
      return { success: false, message: serverMsg || 'Lỗi khi lấy chi tiết khách hàng' };
    } catch (err: any) {
      return { success: false, message: err.message || 'Lỗi kết nối khi lấy chi tiết khách hàng' };
    }
  },

  async createCustomerAccount(
    staff: LoggedInStaff,
    payload: CreateCustomerPayload
  ): Promise<{ success: boolean; data?: CustomerDetail; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/customers`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await res.json().catch(() => null);
      if (res.ok && json?.success && json?.data) {
        return { success: true, data: json.data as CustomerDetail, message: json.message || 'Tạo tài khoản khách hàng thành công' };
      }
      if (json?.data && typeof json.data === 'object' && json?.error === 'VALIDATION_FAILED') {
        const firstErr = Object.values(json.data)[0];
        if (typeof firstErr === 'string') {
          return { success: false, message: firstErr };
        }
      }
      return {
        success: false,
        message: json?.message || json?.detail || 'Không thể tạo tài khoản khách hàng',
      };
    } catch (err: any) {
      return { success: false, message: err.message || 'Lỗi kết nối khi tạo tài khoản khách hàng' };
    }
  },

  // --- Ledger Audit Logs (Nhật ký kiểm toán sổ cái) ---
  async fetchLedgerAuditLogs(
    staff: LoggedInStaff | null,
    filters?: AuditLogFilter
  ): Promise<LedgerAuditLog[]> {
    try {
      const params = new URLSearchParams();
      if (filters?.correlationId?.trim()) params.set('correlationId', filters.correlationId.trim());
      else {
        if (filters?.actorId?.trim()) params.set('actorId', filters.actorId.trim());
        if (filters?.entityType?.trim() && filters?.entityId?.trim()) {
          params.set('entityType', filters.entityType.trim());
          params.set('entityId', filters.entityId.trim());
        }
      }
      const url = `${API_BASE}/api/v1/ledger/admin/audit-logs${params.toString() ? '?' + params.toString() : ''}`;
      const res = await fetch(url, { headers: getAuthHeaders(staff) });
      if (res.ok) {
        const json = await res.json();
        if (Array.isArray(json.data)) {
          return json.data.map((item: any) => ({
            id: item.id,
            eventType: item.eventType,
            entityType: item.entityType,
            entityId: item.entityId,
            description: item.description,
            performedBy: item.performedBy,
            performedAt: item.performedAt,
            serviceName: item.serviceName,
            actorRole: item.actorRole,
            branchId: item.branchId,
            correlationId: item.correlationId,
            clientIp: item.clientIp,
            deviceId: item.deviceId,
          }));
        }
      }
      return [];
    } catch (e) {
      console.error('fetchLedgerAuditLogs error:', e);
      return [];
    }
  },

  // --- CIC 5-Group Classification (lending-service :8089) ---
  async classifyCicDebt(staff: LoggedInStaff): Promise<{ success: boolean; data?: CicDebtReport; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/loans/admin/cic-classify`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi kết nối lending-service' };
    }
  },

  // --- Cards Admin (card-service Go :8087) ---
  async fetchAdminCards(staff: LoggedInStaff | null): Promise<{ success: boolean; data: AdminCardRecord[]; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/cards/admin`, {
        headers: getAuthHeaders(staff),
      });
      const json = await res.json();
      if (res.ok && json.success && Array.isArray(json.data)) {
        return { success: true, data: json.data };
      }
      return { success: false, data: [], message: json.message || `HTTP ${res.status}` };
    } catch (e: any) {
      return { success: false, data: [], message: e.message || 'Lỗi kết nối card-service' };
    }
  },

  async updateAdminCardStatus(
    staff: LoggedInStaff,
    cardId: string,
    status: 'ACTIVE' | 'LOCKED' | 'BLOCKED'
  ): Promise<{ success: boolean; data?: AdminCardRecord; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/cards/admin/${encodeURIComponent(cardId)}/status`, {
        method: 'PATCH',
        headers: getAuthHeaders(staff),
        body: JSON.stringify({ status }),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi cập nhật trạng thái thẻ' };
    }
  },

  // --- EOD Reconciliation (reconciliation-service C# :8088) ---
  async fetchReconciliationRuns(staff: LoggedInStaff | null): Promise<{ success: boolean; data: ReconciliationRunRecord[]; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/reconciliation/runs`, {
        headers: getAuthHeaders(staff),
      });
      const json = await res.json();
      if (res.ok && json.success && Array.isArray(json.data)) {
        return { success: true, data: json.data };
      }
      return { success: false, data: [], message: json.message || `HTTP ${res.status}` };
    } catch (e: any) {
      return { success: false, data: [], message: e.message || 'Lỗi kết nối reconciliation-service' };
    }
  },

  async fetchReconciliationBreaks(staff: LoggedInStaff | null, status?: string): Promise<{ success: boolean; data: ReconciliationBreakRecord[]; message?: string }> {
    try {
      const q = status && status !== 'ALL' ? `?status=${encodeURIComponent(status)}` : '';
      const res = await authFetch(`${API_BASE}/api/v1/reconciliation/breaks${q}`, {
        headers: getAuthHeaders(staff),
      });
      const json = await res.json();
      if (res.ok && json.success && Array.isArray(json.data)) {
        return { success: true, data: json.data };
      }
      return { success: false, data: [], message: json.message || `HTTP ${res.status}` };
    } catch (e: any) {
      return { success: false, data: [], message: e.message || 'Lỗi tải danh sách break' };
    }
  },

  async importReconciliationStatement(
    staff: LoggedInStaff,
    payload: {
      partnerCode: string;
      businessDate: string;
      records: Array<{ externalRef: string; transactionId: string; amountVnd: number; currency: string; status: string; settledAt: string }>;
    }
  ): Promise<{ success: boolean; data?: any; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/reconciliation/statements/import`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi import sao kê đối tác' };
    }
  },

  async triggerReconciliationRun(
    staff: LoggedInStaff,
    partnerCode: string,
    businessDate: string,
    dryRun: boolean
  ): Promise<{ success: boolean; data?: ReconciliationRunRecord; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/reconciliation/runs`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify({ partnerCode, businessDate, dryRun }),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi chạy batch đối soát EOD' };
    }
  },

  async applyReconciliationBreakAction(
    staff: LoggedInStaff,
    breakId: string,
    action: 'ASSIGN' | 'ADJUST_DRY_RUN' | 'RESOLVE' | 'WAIVE',
    resolutionNote: string,
    owner?: string
  ): Promise<{ success: boolean; data?: ReconciliationBreakRecord; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/reconciliation/breaks/${encodeURIComponent(breakId)}/resolve`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify({ action, owner: owner || null, resolutionNote }),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi xử lý break đối soát' };
    }
  },

  // --- Risk & Limit Control (risk-limit-service Go :8086) ---
  async fetchRiskRules(staff: LoggedInStaff | null): Promise<{ success: boolean; data: RiskRuleRecord[]; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/risk/rules`, {
        headers: getAuthHeaders(staff),
      });
      const json = await res.json();
      if (res.ok && json.success && Array.isArray(json.data)) {
        return { success: true, data: json.data };
      }
      return { success: false, data: [], message: json.message || `HTTP ${res.status}` };
    } catch (e: any) {
      return { success: false, data: [], message: e.message || 'Lỗi kết nối risk-limit-service' };
    }
  },

  async createAndPublishRiskRule(
    staff: LoggedInStaff,
    payload: {
      code: string;
      name: string;
      version: number;
      priority: number;
      action: 'APPROVE' | 'REVIEW' | 'BLOCK';
      scoreDelta: number;
      condition: Record<string, unknown>;
    }
  ): Promise<{ success: boolean; data?: RiskRuleRecord; message?: string }> {
    try {
      const resCreate = await authFetch(`${API_BASE}/api/v1/risk/rules`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const jsonCreate = await resCreate.json();
      if (!resCreate.ok || !jsonCreate.success || !jsonCreate.data?.id) {
        return { success: false, message: jsonCreate.message || jsonCreate.error || 'Tạo draft rule thất bại' };
      }
      const resPub = await authFetch(`${API_BASE}/api/v1/risk/rules/${encodeURIComponent(jsonCreate.data.id)}/publish`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const jsonPub = await resPub.json();
      return { success: resPub.ok && jsonPub.success, data: jsonPub.data, message: jsonPub.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi tạo/publish risk rule' };
    }
  },

  async fetchRiskLimits(staff: LoggedInStaff | null): Promise<{ success: boolean; data: RiskLimitPolicyRecord[]; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/risk/limits`, {
        headers: getAuthHeaders(staff),
      });
      const json = await res.json();
      if (res.ok && json.success && Array.isArray(json.data)) {
        return { success: true, data: json.data };
      }
      return { success: false, data: [], message: json.message || `HTTP ${res.status}` };
    } catch (e: any) {
      return { success: false, data: [], message: e.message || 'Lỗi tải danh sách hạn mức' };
    }
  },

  async upsertRiskLimit(
    staff: LoggedInStaff,
    payload: {
      targetType: 'USER' | 'KYC_TIER' | 'CHANNEL' | 'PRODUCT';
      targetId: string;
      perTransactionLimitVnd: number;
      dailyLimitVnd: number;
      monthlyLimitVnd: number;
      reason: string;
    }
  ): Promise<{ success: boolean; data?: RiskLimitPolicyRecord; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/risk/limits`, {
        method: 'PUT',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi cập nhật hạn mức' };
    }
  },

  async fetchRiskDecisions(staff: LoggedInStaff | null): Promise<{ success: boolean; data: RiskDecisionRecord[]; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/risk/decisions`, {
        headers: getAuthHeaders(staff),
      });
      const json = await res.json();
      if (res.ok && json.success && Array.isArray(json.data)) {
        return { success: true, data: json.data };
      }
      return { success: false, data: [], message: json.message || `HTTP ${res.status}` };
    } catch (e: any) {
      return { success: false, data: [], message: e.message || 'Lỗi tải quyết định rủi ro' };
    }
  },

  async evaluateRiskShadow(
    staff: LoggedInStaff,
    payload: {
      transactionId: string;
      userId: string;
      amountVnd: number;
      transactionType: string;
      channel: string;
      kycTier: string;
      deviceTrusted: boolean;
      shadowMode: boolean;
    }
  ): Promise<{ success: boolean; data?: any; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/risk/evaluate`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await res.json();
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi giả lập đánh giá rủi ro' };
    }
  },

  // --- PROMOTIONAL BANNER CMS ---
  async fetchAdminBanners(
    staff: LoggedInStaff | null,
    params?: { status?: BannerStatusFilter; placement?: string; search?: string }
  ): Promise<{ success: boolean; data: PromoBannerCampaign[]; message?: string }> {
    try {
      const qs = new URLSearchParams();
      if (params?.status) qs.set('status', params.status);
      if (params?.placement && params.placement !== 'ALL_FILTER') qs.set('placement', params.placement);
      if (params?.search?.trim()) qs.set('search', params.search.trim());
      const query = qs.toString() ? `?${qs.toString()}` : '';
      const res = await authFetch(`${API_BASE}/api/v1/promotions/admin/campaigns${query}`, {
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      if (res.ok && json.success && Array.isArray(json.data)) {
        return { success: true, data: json.data };
      }
      return { success: false, data: [], message: json.message || `HTTP ${res.status}` };
    } catch (e: any) {
      return { success: false, data: [], message: e.message || 'Không thể tải danh sách banner' };
    }
  },

  async fetchBannerPresets(
    staff: LoggedInStaff | null
  ): Promise<{ success: boolean; data?: BannerPresetsResponse; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/promotions/admin/banner-presets`, {
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      if (res.ok && json.success && json.data) {
        return { success: true, data: json.data };
      }
      return { success: false, message: json.message || `HTTP ${res.status}` };
    } catch (e: any) {
      return { success: false, message: e.message || 'Không thể tải danh mục preset banner' };
    }
  },

  async createAdminBanner(
    staff: LoggedInStaff,
    payload: PromoBannerPayload
  ): Promise<{ success: boolean; data?: PromoBannerCampaign; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/promotions/admin/campaigns`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await parseJsonSafe(res);
      return {
        success: res.ok && json.success,
        data: json.data,
        message: json.message || (!res.ok ? `HTTP ${res.status}` : undefined),
      };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi tạo banner mới' };
    }
  },

  async updateAdminBanner(
    staff: LoggedInStaff,
    id: string,
    payload: PromoBannerPayload
  ): Promise<{ success: boolean; data?: PromoBannerCampaign; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/promotions/admin/campaigns/${encodeURIComponent(id)}`, {
        method: 'PUT',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await parseJsonSafe(res);
      return {
        success: res.ok && json.success,
        data: json.data,
        message: json.message || (!res.ok ? `HTTP ${res.status}` : undefined),
      };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi cập nhật banner' };
    }
  },

  async toggleAdminBannerStatus(
    staff: LoggedInStaff,
    id: string,
    active: boolean
  ): Promise<{ success: boolean; data?: PromoBannerCampaign; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/promotions/admin/campaigns/${encodeURIComponent(id)}/status`, {
        method: 'PATCH',
        headers: getAuthHeaders(staff),
        body: JSON.stringify({ active }),
      });
      const json = await parseJsonSafe(res);
      return {
        success: res.ok && json.success,
        data: json.data,
        message: json.message || (!res.ok ? `HTTP ${res.status}` : undefined),
      };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi cập nhật trạng thái banner' };
    }
  },

  async reorderAdminBanners(
    staff: LoggedInStaff,
    items: Array<{ id: string; displayOrder: number }>
  ): Promise<{ success: boolean; data?: PromoBannerCampaign[]; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/promotions/admin/campaigns/reorder`, {
        method: 'PATCH',
        headers: getAuthHeaders(staff),
        body: JSON.stringify({ items }),
      });
      const json = await parseJsonSafe(res);
      return {
        success: res.ok && json.success,
        data: json.data,
        message: json.message || (!res.ok ? `HTTP ${res.status}` : undefined),
      };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi sắp xếp thứ tự banner' };
    }
  },

  async deleteAdminBanner(
    staff: LoggedInStaff,
    id: string
  ): Promise<{ success: boolean; data?: PromoBannerCampaign; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/promotions/admin/campaigns/${encodeURIComponent(id)}`, {
        method: 'DELETE',
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      return {
        success: res.ok && json.success,
        data: json.data,
        message: json.message || (!res.ok ? `HTTP ${res.status}` : undefined),
      };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi xóa banner' };
    }
  },

  async restoreAdminBanner(
    staff: LoggedInStaff,
    id: string
  ): Promise<{ success: boolean; data?: PromoBannerCampaign; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/promotions/admin/campaigns/${encodeURIComponent(id)}/restore`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      return {
        success: res.ok && json.success,
        data: json.data,
        message: json.message || (!res.ok ? `HTTP ${res.status}` : undefined),
      };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi khôi phục banner' };
    }
  },

  async uploadBannerMedia(
    staff: LoggedInStaff,
    file: File
  ): Promise<{ success: boolean; data?: BannerMediaUploadResult; message?: string }> {
    try {
      const formData = new FormData();
      formData.append('file', file);
      const res = await authFetch(`${API_BASE}/api/v1/promotions/admin/media`, {
        method: 'POST',
        headers: getMultipartAuthHeaders(staff),
        body: formData,
      });
      const json = await parseJsonSafe(res);
      return {
        success: res.ok && json.success,
        data: json.data,
        message: json.message || (!res.ok ? `HTTP ${res.status}` : undefined),
      };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi tải ảnh banner lên máy chủ' };
    }
  },

  async fetchOverdueAmlCases(staff: LoggedInStaff | null): Promise<AmlCase[]> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/aml/cases/overdue`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await res.json();
        if (Array.isArray(json.data)) {
          return json.data;
        }
      }
      return [];
    } catch (e) {
      console.error('fetchOverdueAmlCases error:', e);
      return [];
    }
  },

  // --- FX & SWIFT Remittance (fx-remittance-service TS :8094) ---
  async fetchFxRates(): Promise<import('./types').FxRate[]> {
    try {
      const res = await fetch(`${API_BASE}/api/v1/fx/rates`);
      if (res.ok) {
        const json = await parseJsonSafe(res);
        if (Array.isArray(json.data)) return json.data;
      }
      return [];
    } catch (e) {
      console.error('fetchFxRates error:', e);
      return [];
    }
  },

  async fetchAdminSwiftTransfers(
    staff: LoggedInStaff | null,
    status?: string
  ): Promise<{ success: boolean; data: import('./types').SwiftTransfer[]; message?: string }> {
    try {
      const params = new URLSearchParams({ all: 'true' });
      if (status && status !== 'ALL') params.set('status', status);
      const res = await authFetch(`${API_BASE}/api/v1/remittance/swift?${params.toString()}`, {
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      return {
        success: res.ok && json.success,
        data: Array.isArray(json.data) ? json.data : [],
        message: json.message || (!res.ok ? `HTTP ${res.status}` : undefined),
      };
    } catch (e: any) {
      return { success: false, data: [], message: e.message || 'Lỗi kết nối fx-remittance-service' };
    }
  },

  async settleSwiftTransfer(
    staff: LoggedInStaff,
    transferId: string,
    reason: string
  ): Promise<{ success: boolean; data?: import('./types').SwiftTransfer; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/remittance/admin/swift/${encodeURIComponent(transferId)}/settle`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify({ reason }),
      });
      const json = await parseJsonSafe(res);
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi tất toán điện SWIFT' };
    }
  },

  async rejectSwiftTransfer(
    staff: LoggedInStaff,
    transferId: string,
    reason: string
  ): Promise<{ success: boolean; data?: import('./types').SwiftTransfer; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/remittance/admin/swift/${encodeURIComponent(transferId)}/reject`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify({ reason }),
      });
      const json = await parseJsonSafe(res);
      return { success: res.ok && json.success, data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi từ chối/hoàn tiền SWIFT' };
    }
  },

  // --- Lifestyle & Partner VAS (lifestyle-vas-service PHP :8096) ---
  async fetchVasProviders(): Promise<import('./types').VasProvider[]> {
    try {
      const res = await fetch(`${API_BASE}/api/v1/lifestyle/providers`);
      if (res.ok) {
        const json = await parseJsonSafe(res);
        if (Array.isArray(json.data)) return json.data;
      }
      return [];
    } catch (e) {
      console.error('fetchVasProviders error:', e);
      return [];
    }
  },

  async fetchVasProducts(): Promise<import('./types').VasProduct[]> {
    try {
      const res = await fetch(`${API_BASE}/api/v1/lifestyle/products`);
      if (res.ok) {
        const json = await parseJsonSafe(res);
        if (Array.isArray(json.data)) return json.data;
      }
      return [];
    } catch (e) {
      console.error('fetchVasProducts error:', e);
      return [];
    }
  },

  async fetchAdminVasOrders(
    staff: LoggedInStaff | null,
    status?: string,
    category?: string
  ): Promise<{ success: boolean; data: import('./types').VasOrder[]; message?: string }> {
    try {
      const params = new URLSearchParams({ all: 'true' });
      if (status && status !== 'ALL') params.set('status', status);
      if (category && category !== 'ALL') params.set('category', category);
      const res = await authFetch(`${API_BASE}/api/v1/lifestyle/orders?${params.toString()}`, {
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      return {
        success: res.ok && json.success,
        data: Array.isArray(json.data) ? json.data : [],
        message: json.message || (!res.ok ? `HTTP ${res.status}` : undefined),
      };
    } catch (e: any) {
      return { success: false, data: [], message: e.message || 'Lỗi kết nối lifestyle-vas-service' };
    }
  },

  // --- Elixir Realtime Chat & Presence (:8097) ---
  async fetchLiveChatPresence(staff?: LoggedInStaff | null): Promise<{ onlineCount: number; users: any[] }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/live-chat/presence`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await parseJsonSafe(res);
        if (Array.isArray(json.data)) {
          return {
            onlineCount: json.data.length,
            users: json.data,
          };
        }
        if (json.data) {
          return {
            onlineCount: Number(json.data.onlineCount || 0),
            users: Array.isArray(json.data.users) ? json.data.users : [],
          };
        }
      }
      return { onlineCount: 0, users: [] };
    } catch {
      return { onlineCount: 0, users: [] };
    }
  },

  async assignSupportAgent(
    staff: LoggedInStaff | null,
    ticketId: string,
    agentId?: string
  ): Promise<{ success: boolean; data?: SupportTicket; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/support/tickets/${encodeURIComponent(ticketId)}/assign`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify({ agentId: agentId || staff?.id }),
      });
      const json = await parseJsonSafe(res);
      return {
        success: res.ok && json.success,
        data: json.data,
        message: json.message || (res.ok ? 'Đã tiếp nhận phiên CSKH' : `HTTP ${res.status}`),
      };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi tiếp nhận phiên CSKH' };
    }
  },

  // --- Kotlin Savings & Wealth (:8099) ---
  async accrueDailySavings(
    staff: LoggedInStaff | null
  ): Promise<{ success: boolean; data?: any; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/savings/admin/accrue-daily`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      return {
        success: res.ok && json.success,
        data: json.data,
        message: json.message || (!res.ok ? `HTTP ${res.status}` : 'Đã chạy dự thu lãi tiết kiệm'),
      };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi dự thu lãi savings-wealth-service' };
    }
  },

  // --- Rust Crypto Signing & PKI Verification (:8098) ---
  async fetchCryptoStatus(staff: LoggedInStaff | null): Promise<SmartOtpStatus | null> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/crypto/smart-otp/status`, {
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      if (res.ok && json.success && json.data) {
        return json.data as SmartOtpStatus;
      }
      return null;
    } catch {
      return null;
    }
  },

  async activateSmartOtp(
    staff: LoggedInStaff | null,
    payload: { smartOtpPin: string; deviceId?: string; deviceName?: string; biometricBinding?: boolean; signerName?: string }
  ): Promise<{ success: boolean; data?: SmartOtpStatus; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/crypto/smart-otp/activate`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await parseJsonSafe(res);
      return {
        success: Boolean(res.ok && json.success),
        data: json.data as SmartOtpStatus | undefined,
        message: json.message || (!res.ok ? `HTTP ${res.status}` : undefined),
      };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi kích hoạt Smart OTP & PKI' };
    }
  },

  async changeSmartOtpPin(
    staff: LoggedInStaff | null,
    payload: { oldPin: string; newPin: string }
  ): Promise<{ success: boolean; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/crypto/smart-otp/change-pin`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await parseJsonSafe(res);
      return {
        success: Boolean(res.ok && json.success),
        message: json.message || (!res.ok ? `HTTP ${res.status}` : undefined),
      };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi đổi mã PIN Smart OTP' };
    }
  },

  async toggleSmartOtpSettings(
    staff: LoggedInStaff | null,
    payload: { smartOtpEnabled?: boolean; biometricBinding?: boolean }
  ): Promise<{ success: boolean; data?: SmartOtpStatus; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/crypto/smart-otp/toggle-settings`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await parseJsonSafe(res);
      return {
        success: Boolean(res.ok && json.success),
        data: json.data as SmartOtpStatus | undefined,
        message: json.message || (!res.ok ? `HTTP ${res.status}` : undefined),
      };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi cập nhật cấu hình Smart OTP' };
    }
  },

  async syncSmartOtpTime(
    staff: LoggedInStaff | null
  ): Promise<{ success: boolean; data?: SmartOtpTimeSync; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/crypto/smart-otp/sync`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      return {
        success: Boolean(res.ok && json.success),
        data: json.data as SmartOtpTimeSync | undefined,
        message: json.message || (!res.ok ? `HTTP ${res.status}` : undefined),
      };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi đồng bộ thời gian Smart OTP' };
    }
  },

  async generateSmartOtp(
    staff: LoggedInStaff | null,
    payload: { smartOtpPin?: string; transactionChallenge?: string; biometricVerified?: boolean }
  ): Promise<{ success: boolean; data?: SmartOtpGenerateResult; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/crypto/smart-otp/generate`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await parseJsonSafe(res);
      return {
        success: Boolean(res.ok && json.success),
        data: json.data as SmartOtpGenerateResult | undefined,
        message: json.message || (!res.ok ? `HTTP ${res.status}` : undefined),
      };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi sinh mã Smart OTP OCRA' };
    }
  },

  async verifySmartOtp(
    staff: LoggedInStaff | null,
    payload: { otpCode: string; transactionChallenge?: string }
  ): Promise<{ success: boolean; data?: SmartOtpVerifyResult; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/crypto/smart-otp/verify`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await parseJsonSafe(res);
      return {
        success: Boolean(res.ok && json.success),
        data: json.data as SmartOtpVerifyResult | undefined,
        message: json.message || (!res.ok ? `HTTP ${res.status}` : undefined),
      };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi xác thực mã Smart OTP' };
    }
  },

  async signCryptoPayload(
    staff: LoggedInStaff | null,
    payload: { payloadText: string; entityType?: string; entityId?: string; title?: string; amountVnd?: number }
  ): Promise<{ success: boolean; data?: CryptoSigningLog; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/crypto/pki/sign`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await parseJsonSafe(res);
      return {
        success: Boolean(res.ok && json.success),
        data: json.data as CryptoSigningLog | undefined,
        message: json.message || (!res.ok ? `HTTP ${res.status}` : undefined),
      };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi ký số dữ liệu PKI' };
    }
  },

  async verifyCryptoSignature(
    staff: LoggedInStaff | null,
    payload: { payloadText: string; signatureBase64: string; publicKeyBase64: string }
  ): Promise<{ success: boolean; valid?: boolean; payloadSha256?: string; algorithm?: string; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/crypto/pki/verify`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await parseJsonSafe(res);
      return {
        success: res.ok && json.success,
        valid: Boolean(json.data?.valid),
        payloadSha256: json.data?.payloadSha256,
        algorithm: json.data?.algorithm,
        message: json.message,
      };
    } catch (e: any) {
      return { success: false, valid: false, message: e.message || 'Lỗi xác thực chữ ký PKI' };
    }
  },

  async listCryptoSigningLogs(staff: LoggedInStaff | null): Promise<CryptoSigningLog[]> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/crypto/pki/logs`, {
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      if (res.ok && json.success && Array.isArray(json.data)) {
        return json.data as CryptoSigningLog[];
      }
      return [];
    } catch {
      return [];
    }
  },

  async signCryptoReceipt(
    staff: LoggedInStaff | null,
    transactionId: string,
    payload?: {
      transactionCode?: string;
      amountVnd?: number;
      currency?: string;
      txType?: string;
      sourceWalletId?: string;
      targetWalletId?: string;
      note?: string;
      occurredAt?: string;
      signerName?: string;
    }
  ): Promise<{ success: boolean; data?: SignedReceiptResult; message?: string }> {
    try {
      const res = await authFetch(
        `${API_BASE}/api/v1/crypto/receipts/${encodeURIComponent(transactionId.trim())}/sign`,
        {
          method: 'POST',
          headers: getAuthHeaders(staff),
          body: JSON.stringify(payload ?? {}),
        }
      );
      const json = await parseJsonSafe(res);
      return {
        success: Boolean(res.ok && json.success),
        data: json.data as SignedReceiptResult | undefined,
        message: json.message || (!res.ok ? `HTTP ${res.status}` : undefined),
      };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi ký số biên lai PDF' };
    }
  },

  async downloadSignedReceiptPdf(
    staff: LoggedInStaff | null,
    transactionId: string
  ): Promise<{ success: boolean; blob?: Blob; message?: string }> {
    try {
      const res = await authFetch(
        `${API_BASE}/api/v1/crypto/receipts/${encodeURIComponent(transactionId.trim())}/signed.pdf`,
        {
          headers: getAuthHeaders(staff),
        }
      );
      if (!res.ok) {
        const json = await parseJsonSafe(res);
        return { success: false, message: json.message || `Không thể tải PDF (HTTP ${res.status})` };
      }
      const blob = await res.blob();
      return { success: true, blob };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi tải biên lai PDF đã ký số' };
    }
  },

  // --- AI Chatbot & RAG Knowledge Base (:8000) ---
  async fetchChatbotHealth(staff?: LoggedInStaff | null): Promise<ChatbotHealth | null> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/chat/health`, {
        headers: staff ? getAuthHeaders(staff) : undefined,
      });
      if (!res.ok) return null;
      const json = await parseJsonSafe(res);
      if (json && typeof json.status === 'string') {
        return json as ChatbotHealth;
      }
      return null;
    } catch {
      return null;
    }
  },

  async sendChatbotQuery(
    staff: LoggedInStaff | null,
    payload: { question: string; history?: ChatHistoryMessage[]; user_id?: string; session_id?: string; client_context?: Record<string, unknown> }
  ): Promise<{ success: boolean; data?: ChatbotQueryResponse; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/chat`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await parseJsonSafe(res);
      if (res.ok && typeof json.answer === 'string') {
        return { success: true, data: json as ChatbotQueryResponse };
      }
      return {
        success: false,
        message: json.detail || json.message || `Chatbot không phản hồi (HTTP ${res.status})`,
      };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi kết nối chatbot-service' };
    }
  },

  async sendChatbotFeedback(
    staff: LoggedInStaff | null,
    payload: { interaction_id: string; feedback?: 1 | -1; clicked_source?: string; comment?: string }
  ): Promise<boolean> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/chat/feedback`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      return res.ok;
    } catch {
      return false;
    }
  },

  async fetchChatbotWeaknesses(staff: LoggedInStaff | null): Promise<{ status: string; report: any | null }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/chat/admin/weaknesses`, {
        headers: getAuthHeaders(staff),
      });
      if (!res.ok) return { status: 'ERROR', report: null };
      return await parseJsonSafe(res);
    } catch {
      return { status: 'ERROR', report: null };
    }
  },

  async draftChatbotKbFromWeaknesses(
    staff: LoggedInStaff | null,
    maxQuestions = 8
  ): Promise<{ success: boolean; data?: { filename: string; content: string; candidate_count?: number; excluded_count?: number }; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/chat/admin/weaknesses/draft-kb?max_questions=${maxQuestions}`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      if (res.ok && (json.status === 'DRAFT_READY' || json.status === 'NO_WEAKNESSES')) {
        return { success: true, data: json };
      }
      return { success: false, message: json.detail || 'AI tạo bản nháp KB thất bại' };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi kết nối chatbot-service' };
    }
  },

  async triggerDailyLearn(staff: LoggedInStaff | null): Promise<{ success: boolean; data?: any; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/chat/admin/daily-learn`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      if (res.ok && json.status === 'OK') {
        return { success: true, data: json };
      }
      return { success: false, message: json.detail || json.message || 'Chạy daily-learn thất bại' };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi kết nối chatbot-service' };
    }
  },

  async triggerSeedSynthetic(
    staff: LoggedInStaff | null,
    count = 450,
    mode: 'offline' | 'live' = 'offline'
  ): Promise<{ success: boolean; data?: any; message?: string }> {
    try {
      const res = await authFetch(
        `${API_BASE}/api/v1/chat/admin/seed-synthetic?count=${count}&mode=${mode}`,
        {
          method: 'POST',
          headers: getAuthHeaders(staff),
        }
      );
      const json = await parseJsonSafe(res);
      if (res.ok && json.status === 'OK') {
        return { success: true, data: json };
      }
      return { success: false, message: json.detail || json.message || 'Sinh dữ liệu mẫu thất bại' };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi kết nối chatbot-service' };
    }
  },

  async fetchChatbotAnalytics(staff: LoggedInStaff | null, days = 14): Promise<{ ok: boolean; data?: any; error?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/chat/admin/analytics?days=${days}`, {
        headers: getAuthHeaders(staff),
      });
      if (!res.ok) {
        return { ok: false, error: `HTTP ${res.status} — Cần rebuild/restart chatbot-service & api-gateway nếu mới cập nhật API.` };
      }
      const data = await parseJsonSafe(res);
      return { ok: true, data };
    } catch (e: any) {
      return { ok: false, error: e.message || 'Không thể kết nối API phân tích chatbot' };
    }
  },

  async fetchChatbotLogs(
    staff: LoggedInStaff | null,
    params: { limit?: number; feedback?: number; failure_category?: string; only_weak?: boolean; only_quarantined?: boolean; search?: string } = {}
  ): Promise<any[]> {
    try {
      const q = new URLSearchParams();
      if (params.limit) q.set('limit', String(params.limit));
      if (params.feedback !== undefined) q.set('feedback', String(params.feedback));
      if (params.failure_category && params.failure_category !== 'ALL') q.set('failure_category', params.failure_category);
      if (params.only_weak) q.set('only_weak', 'true');
      if (params.only_quarantined) q.set('only_quarantined', 'true');
      if (params.search) q.set('search', params.search);
      const res = await authFetch(`${API_BASE}/api/v1/chat/admin/logs?${q.toString()}`, {
        headers: getAuthHeaders(staff),
      });
      if (!res.ok) return [];
      const json = await parseJsonSafe(res);
      return Array.isArray(json.items) ? json.items : [];
    } catch {
      return [];
    }
  },

  async fetchSemanticCache(staff: LoggedInStaff | null, limit = 50): Promise<any[]> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/chat/admin/cache?limit=${limit}`, {
        headers: getAuthHeaders(staff),
      });
      if (!res.ok) return [];
      const json = await parseJsonSafe(res);
      return Array.isArray(json.items) ? json.items : [];
    } catch {
      return [];
    }
  },

  async deleteSemanticCacheItem(staff: LoggedInStaff | null, cacheId: number): Promise<boolean> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/chat/admin/cache/${cacheId}`, {
        method: 'DELETE',
        headers: getAuthHeaders(staff),
      });
      return res.ok;
    } catch {
      return false;
    }
  },

  async fetchRuntimeConfig(staff: LoggedInStaff | null): Promise<any | null> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/chat/admin/runtime-config`, {
        headers: getAuthHeaders(staff),
      });
      if (!res.ok) return null;
      const json = await parseJsonSafe(res);
      return json.config || null;
    } catch {
      return null;
    }
  },

  async updateRuntimeConfig(
    staff: LoggedInStaff | null,
    payload: { top_k?: number; crag_distinctive_max_freq?: number; rerank_min_score?: number }
  ): Promise<{ success: boolean; config?: any; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/chat/admin/runtime-config`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await parseJsonSafe(res);
      if (res.ok && json.status === 'OK') {
        return { success: true, config: json.config };
      }
      return { success: false, message: json.detail || 'Cập nhật tham số thất bại' };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi kết nối' };
    }
  },

  async fetchKbDocs(staff: LoggedInStaff | null): Promise<any[]> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/chat/admin/kb-docs`, {
        headers: getAuthHeaders(staff),
      });
      if (!res.ok) return [];
      const json = await parseJsonSafe(res);
      return Array.isArray(json.docs) ? json.docs : [];
    } catch {
      return [];
    }
  },

  async fetchKbDocContent(
    staff: LoggedInStaff | null,
    filename: string
  ): Promise<{ success: boolean; content?: string; filename?: string; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/chat/admin/kb-docs/${encodeURIComponent(filename)}`, {
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      if (res.ok && json.status === 'OK') {
        return { success: true, content: json.content ?? '', filename: json.filename || filename };
      }
      return { success: false, message: json.detail || 'Không đọc được nội dung tài liệu' };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi kết nối' };
    }
  },

  async upsertKbDoc(
    staff: LoggedInStaff | null,
    payload: { filename: string; content: string; auto_ingest?: boolean }
  ): Promise<{ success: boolean; data?: any; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/chat/admin/kb-docs`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await parseJsonSafe(res);
      if (res.ok && json.status === 'OK') {
        return { success: true, data: json };
      }
      return { success: false, message: json.detail || 'Lưu tài liệu KB thất bại' };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi kết nối' };
    }
  },

  async deleteKbDoc(
    staff: LoggedInStaff | null,
    filename: string
  ): Promise<{ success: boolean; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/chat/admin/kb-docs/${encodeURIComponent(filename)}`, {
        method: 'DELETE',
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      if (res.ok && json.status === 'OK') {
        return { success: true };
      }
      return { success: false, message: json.detail || 'Xóa tài liệu KB thất bại' };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi kết nối' };
    }
  },

  async triggerWeeklyTrain(staff: LoggedInStaff | null, dryRun = true): Promise<{ success: boolean; data?: any; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/chat/admin/weekly-train?dry_run=${dryRun ? 'true' : 'false'}`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      if (res.ok) {
        return { success: true, data: json };
      }
      return { success: false, message: json.detail || 'Chạy Weekly Train thất bại' };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi kết nối' };
    }
  },

  async approveWeaknessReport(staff: LoggedInStaff | null, reportId: string): Promise<{ success: boolean; approved_by?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/chat/admin/weaknesses/${reportId}/approve`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      return { success: res.ok && Boolean(json.approved), approved_by: json.approved_by };
    } catch {
      return { success: false };
    }
  },

  async triggerAutoTrain(staff: LoggedInStaff | null): Promise<{ success: boolean; data?: any; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/chat/admin/auto-train`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      if (res.ok && json.status === 'OK') {
        return { success: true, data: json };
      }
      return { success: false, message: json.detail || 'Tự động training thất bại' };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi kết nối' };
    }
  },

  async triggerChatbotIngest(
    staff: LoggedInStaff | null,
    force = false
  ): Promise<{ success: boolean; data?: ChatbotIngestResult; message?: string }> {
    try {
      const res = await authFetch(
        `${API_BASE}/api/v1/chat/admin/ingest?force=${force ? 'true' : 'false'}`,
        {
          method: 'POST',
          headers: getAuthHeaders(staff),
        }
      );
      const json = await parseJsonSafe(res);
      if (res.ok && json.status) {
        return { success: true, data: json as ChatbotIngestResult, message: `Nạp ${json.chunks_created ?? 0} chunks` };
      }
      return {
        success: false,
        message: json.detail || json.message || `Không thể nạp tri thức KB (HTTP ${res.status})`,
      };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi nạp tri thức RAG' };
    }
  },

  // --- eKYC AI Engine Health & Metrics (:8091) ---
  async fetchEkycAiHealth(staff?: LoggedInStaff | null): Promise<EkycAiHealth | null> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/ekyc/ai/health`, {
        headers: staff ? getAuthHeaders(staff) : undefined,
      });
      if (!res.ok) return null;
      const json = await parseJsonSafe(res);
      const payload = json?.data ?? json;
      if (payload && payload.service === 'ekyc-service') {
        return payload as EkycAiHealth;
      }
      return null;
    } catch {
      return null;
    }
  },

  async fetchEkycAiMetrics(staff?: LoggedInStaff | null): Promise<EkycAiMetrics | null> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/ekyc/ai/metrics`, {
        headers: getAuthHeaders(staff),
      });
      if (!res.ok) return null;
      const json = await parseJsonSafe(res);
      const payload = json?.data ?? json;
      if (payload && typeof payload.windowSize === 'number') {
        return payload as EkycAiMetrics;
      }
      return null;
    } catch {
      return null;
    }
  },

  // --- Batch Payroll Transfer (:8083) ---
  async executeBatchTransfer(
    staff: LoggedInStaff | null,
    payload: BatchTransferPayload
  ): Promise<{ success: boolean; data?: BatchTransferResponseData; message?: string }> {
    try {
      let resolvedSourceWalletId = payload.sourceWalletId?.trim();
      if (!resolvedSourceWalletId && payload.sourcePhone?.trim()) {
        const info = await this.lookupRecipientInfo(staff as LoggedInStaff, payload.sourcePhone.trim(), 'PHONE');
        if (info?.ownerId) {
          resolvedSourceWalletId = info.ownerId;
        }
      }
      if (!resolvedSourceWalletId) {
        return { success: false, message: 'Không xác định được tài khoản ví nguồn hợp lệ để chi theo lô.' };
      }

      const idemKey = `batch_fe_${Date.now()}_${Math.floor(Math.random() * 10000)}`;
      const res = await authFetch(`${API_BASE}/api/v1/payments/transfer/batch`, {
        method: 'POST',
        headers: {
          ...getAuthHeaders(staff),
          'Idempotency-Key': idemKey,
        },
        body: JSON.stringify({
          sourceWalletId: resolvedSourceWalletId,
          batchName: payload.batchName,
          pinToken: payload.pinToken,
          items: payload.items,
        }),
      });
      const json = await parseJsonSafe(res);
      if (res.ok && json.success && json.data) {
        return {
          success: true,
          data: json.data as BatchTransferResponseData,
          message: json.message || 'Thực thi chuyển tiền theo lô thành công',
        };
      }
      return {
        success: false,
        message: json.message || (!res.ok ? `Lỗi chuyển tiền theo lô (HTTP ${res.status})` : 'Chuyển tiền theo lô thất bại'),
      };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi mạng khi thực hiện chi hộ lương theo lô' };
    }
  },

  // --- Section 2 Operational Extensions ---
  async createVaultTransfer(
    staff: LoggedInStaff,
    payload: CreateVaultTransferPayload
  ): Promise<{ success: boolean; data?: VaultTransferRecord; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/cash/vault/transfer`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await parseJsonSafe(res);
      return { success: Boolean(res.ok && json.success), data: json.data, message: json.message || (!res.ok ? `HTTP ${res.status}` : undefined) };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi tạo lệnh điều chuyển két quỹ' };
    }
  },

  async executeDueBillSubscriptions(
    staff: LoggedInStaff
  ): Promise<{ success: boolean; data?: Record<string, any>; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/bills/subscriptions/execute-due`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      return { success: Boolean(res.ok && json.success), data: json.data, message: json.message || (!res.ok ? `HTTP ${res.status}` : undefined) };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi chạy batch hóa đơn đến hạn' };
    }
  },

  async fetchStaffByBranch(staff: LoggedInStaff, branchId: string): Promise<StaffMember[]> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/staff/branch/${encodeURIComponent(branchId.trim())}`, {
        headers: getAuthHeaders(staff),
      });
      if (res.ok) {
        const json = await parseJsonSafe(res);
        return Array.isArray(json.data) ? json.data : [];
      }
      return [];
    } catch {
      return [];
    }
  },

  async fetchLedgerCashSummary(staff?: LoggedInStaff | null): Promise<LedgerCashSummary | null> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/ledger/cash-summary`, {
        headers: staff ? getAuthHeaders(staff) : undefined,
      });
      if (!res.ok) return null;
      const json = await parseJsonSafe(res);
      if (json.success && json.data) {
        return {
          totalDebit1011: Number(json.data.totalDebit1011 ?? json.data.debit1011 ?? 0),
          totalCredit4211: Number(json.data.totalCredit4211 ?? json.data.credit4211 ?? 0),
          debit1011: Number(json.data.debit1011 ?? json.data.totalDebit1011 ?? 0),
          credit4211: Number(json.data.credit4211 ?? json.data.totalCredit4211 ?? 0),
          delta: Number(json.data.delta ?? 0),
          balanced: Boolean(json.data.balanced ?? true),
          currency: json.data.currency || 'VND',
          totalEntries: Number(json.data.totalEntries ?? 0),
          totalPostings: Number(json.data.totalPostings ?? 0),
          timestamp: json.data.timestamp,
        };
      }
      return null;
    } catch {
      return null;
    }
  },

  async fetchLedgerAccounts(staff: LoggedInStaff): Promise<LedgerAccountRecord[]> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/ledger/accounts`, {
        headers: getAuthHeaders(staff),
      });
      if (!res.ok) return [];
      const json = await parseJsonSafe(res);
      return Array.isArray(json.data) ? json.data : [];
    } catch {
      return [];
    }
  },

  async fetchEodHistory(staff: LoggedInStaff, limit = 20): Promise<EodBatchRecord[]> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/ledger/admin/eod/history?limit=${limit}`, {
        headers: getAuthHeaders(staff),
      });
      if (!res.ok) return [];
      const json = await parseJsonSafe(res);
      return Array.isArray(json.data) ? json.data : [];
    } catch {
      return [];
    }
  },

  async fetchWalletLedgerStatement(staff: LoggedInStaff, walletId: string): Promise<LedgerStatementPosting[]> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/ledger/statement/${encodeURIComponent(walletId.trim())}`, {
        headers: getAuthHeaders(staff),
      });
      if (!res.ok) return [];
      const json = await parseJsonSafe(res);
      return Array.isArray(json.data) ? json.data : [];
    } catch {
      return [];
    }
  },

  async fetchTransactionLedgerEntries(staff: LoggedInStaff, transactionId: string): Promise<LedgerJournalEntry[]> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/ledger/transactions/${encodeURIComponent(transactionId.trim())}`, {
        headers: getAuthHeaders(staff),
      });
      if (!res.ok) return [];
      const json = await parseJsonSafe(res);
      return Array.isArray(json.data) ? json.data : [];
    } catch {
      return [];
    }
  },

  async fetchCicReport(staff: LoggedInStaff): Promise<{ success: boolean; data?: CicDebtReport; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/loans/admin/cic-report`, {
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      return { success: Boolean(res.ok && json.success), data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi tải báo cáo CIC' };
    }
  },

  async fetchLoanDetail(staff: LoggedInStaff, loanId: string): Promise<{ success: boolean; data?: LoanApplication; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/loans/${encodeURIComponent(loanId.trim())}`, {
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      return { success: Boolean(res.ok && json.success), data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi lấy chi tiết hợp đồng vay' };
    }
  },

  async fetchLoanSchedule(staff: LoggedInStaff, loanId: string): Promise<{ success: boolean; data?: LoanScheduleDetail; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/loans/${encodeURIComponent(loanId.trim())}/schedule`, {
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      return { success: Boolean(res.ok && json.success), data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi lấy lịch trả nợ' };
    }
  },

  async fetchReconciliationRunReport(
    staff: LoggedInStaff,
    runId: string,
    format: 'json' | 'csv' = 'json'
  ): Promise<{ success: boolean; data?: ReconciliationRunReport; message?: string }> {
    try {
      const res = await authFetch(
        `${API_BASE}/api/v1/reconciliation/runs/${encodeURIComponent(runId.trim())}/report?format=${format}`,
        { headers: getAuthHeaders(staff) }
      );
      const json = await parseJsonSafe(res);
      return { success: Boolean(res.ok && json.success), data: json.data, message: json.message || (!res.ok ? `HTTP ${res.status}` : undefined) };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi tải báo cáo batch đối soát' };
    }
  },

  async issueCard(
    staff: LoggedInStaff,
    payload: CardIssuePayload
  ): Promise<{ success: boolean; data?: AdminCardRecord; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/cards/issue`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await parseJsonSafe(res);
      return { success: Boolean(res.ok && json.success), data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi phát hành thẻ mới' };
    }
  },

  async updateCardSettings(
    staff: LoggedInStaff,
    cardId: string,
    payload: CardSettingsPayload
  ): Promise<{ success: boolean; data?: AdminCardRecord; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/cards/${encodeURIComponent(cardId)}/settings`, {
        method: 'PUT',
        headers: getAuthHeaders(staff),
        body: JSON.stringify(payload),
      });
      const json = await parseJsonSafe(res);
      return { success: Boolean(res.ok && json.success), data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi cập nhật tính năng & hạn mức thẻ' };
    }
  },

  async authorizeCardIso8583(
    staff: LoggedInStaff,
    cardId: string,
    payload: CardAuthorizePayload
  ): Promise<{ success: boolean; data?: CardAuthorizeResult; message?: string }> {
    try {
      const idemKey = `iso_fe_${Date.now()}_${Math.floor(Math.random() * 10000)}`;
      const res = await authFetch(`${API_BASE}/api/v1/cards/${encodeURIComponent(cardId)}/authorize`, {
        method: 'POST',
        headers: {
          ...getAuthHeaders(staff),
          'X-Idempotency-Key': idemKey,
        },
        body: JSON.stringify(payload),
      });
      const json = await parseJsonSafe(res);
      return { success: Boolean(res.ok && json.success), data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi kiểm thử chuẩn chi ISO 8583' };
    }
  },

  async fetchLiveChatAdminRooms(staff?: LoggedInStaff | null): Promise<SupportTicket[]> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/live-chat/admin/rooms`, {
        headers: getAuthHeaders(staff),
      });
      if (!res.ok) return [];
      const json = await parseJsonSafe(res);
      return Array.isArray(json.data) ? json.data : [];
    } catch {
      return [];
    }
  },

  async fetchSwiftTransferDetail(
    staff: LoggedInStaff,
    transferId: string
  ): Promise<{ success: boolean; data?: import('./types').SwiftTransfer; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/remittance/swift/${encodeURIComponent(transferId.trim())}`, {
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      return { success: Boolean(res.ok && json.success), data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi lấy chi tiết điện SWIFT' };
    }
  },

  async createFxQuote(
    staff: LoggedInStaff,
    currency: string,
    foreignAmount: number
  ): Promise<{ success: boolean; data?: FxQuoteResult; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/fx/quotes`, {
        method: 'POST',
        headers: getAuthHeaders(staff),
        body: JSON.stringify({ currency, foreignAmount }),
      });
      const json = await parseJsonSafe(res);
      return { success: Boolean(res.ok && json.success), data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi tạo báo giá ngoại tệ' };
    }
  },

  async fetchVasOrderDetail(
    staff: LoggedInStaff,
    orderId: string
  ): Promise<{ success: boolean; data?: import('./types').VasOrder; message?: string }> {
    try {
      const res = await authFetch(`${API_BASE}/api/v1/lifestyle/orders/${encodeURIComponent(orderId.trim())}`, {
        headers: getAuthHeaders(staff),
      });
      const json = await parseJsonSafe(res);
      return { success: Boolean(res.ok && json.success), data: json.data, message: json.message };
    } catch (e: any) {
      return { success: false, message: e.message || 'Lỗi lấy chi tiết đơn VAS' };
    }
  },
};

