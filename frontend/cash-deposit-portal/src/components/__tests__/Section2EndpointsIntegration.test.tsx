import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest';
import { render, screen, fireEvent, waitFor, cleanup } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { CardManagement } from '../CardManagement';
import { LoanManagement } from '../LoanManagement';
import { ReconciliationManagement } from '../ReconciliationManagement';
import { SavingsManagement } from '../SavingsManagement';
import { RemittanceManagement } from '../RemittanceManagement';
import { LifestyleVasManagement } from '../LifestyleVasManagement';
import { TransactionHistory } from '../TransactionHistory';
import { LedgerManagement } from '../LedgerManagement';
import { SupportDeskManagement } from '../SupportDeskManagement';
import { AdminOperations } from '../AdminOperations';
import { ApiService } from '../../api';
import type { LoggedInStaff } from '../../types';

vi.mock('../../api', () => ({
  ApiService: {
    fetchAdminCards: vi.fn(),
    updateAdminCardStatus: vi.fn(),
    issueCard: vi.fn(),
    updateCardSettings: vi.fn(),
    authorizeCardIso8583: vi.fn(),
    classifyCicDebt: vi.fn(),
    fetchCicReport: vi.fn(),
    fetchLoanDetail: vi.fn(),
    fetchLoanSchedule: vi.fn(),
    approveLoan: vi.fn(),
    rejectLoan: vi.fn(),
    fetchReconciliationRuns: vi.fn(),
    fetchReconciliationBreaks: vi.fn(),
    importReconciliationStatement: vi.fn(),
    triggerReconciliationRun: vi.fn(),
    applyReconciliationBreakAction: vi.fn(),
    fetchReconciliationRunReport: vi.fn(),
    fetchAdminSavings: vi.fn(),
    accrueDailySavings: vi.fn(),
    withdrawSavingsPartial: vi.fn(),
    fetchFxRates: vi.fn(),
    fetchAdminSwiftTransfers: vi.fn(),
    createFxQuote: vi.fn(),
    fetchSwiftTransferDetail: vi.fn(),
    settleSwiftTransfer: vi.fn(),
    rejectSwiftTransfer: vi.fn(),
    fetchVasProviders: vi.fn(),
    fetchVasProducts: vi.fn(),
    fetchAdminVasOrders: vi.fn(),
    fetchVasOrderDetail: vi.fn(),
    downloadReceiptPdf: vi.fn(),
    signCryptoReceipt: vi.fn(),
    downloadSignedReceiptPdf: vi.fn(),
    fetchAmlLargeTransactions: vi.fn(),
    exportTransactionsCsv: vi.fn(),
    fetchLedgerBalanceCheck: vi.fn(),
    fetchJournalEntries: vi.fn(),
    fetchLedgerAccounts: vi.fn(),
    fetchEodHistory: vi.fn(),
    fetchEodChecksum: vi.fn(),
    fetchPaymentEodGate: vi.fn(),
    fetchWalletLedgerStatement: vi.fn(),
    fetchTransactionLedgerEntries: vi.fn(),
    fetchSupportTickets: vi.fn(),
    fetchTicketDetail: vi.fn(),
    sendTicketReply: vi.fn(),
    resolveSupportTicket: vi.fn(),
    closeSupportTicket: vi.fn(),
    assignSupportAgent: vi.fn(),
    fetchLiveChatPresence: vi.fn(),
    fetchLiveChatAdminRooms: vi.fn(),
    fetchStaffMembers: vi.fn(),
    fetchStaffByBranch: vi.fn(),
    updateStaffMember: vi.fn(),
    createVaultTransfer: vi.fn(),
    executeDueBillSubscriptions: vi.fn(),
    fetchNotificationDlqStats: vi.fn(),
    fetchNotificationProviderHealth: vi.fn(),
    fetchEodReadiness: vi.fn(),
    fetchResilienceDashboard: vi.fn(),
    fetchEkycAiHealth: vi.fn(),
    fetchEkycAiMetrics: vi.fn(),
    fetchChatbotHealth: vi.fn(),
    assignDispute: vi.fn(),
    fetchDisputeDetail: vi.fn(),
    fetchDisputeEvents: vi.fn(),
  },
}));

const staffManager: LoggedInStaff = {
  id: 'mgr-1',
  username: 'manager1',
  fullName: 'Manager One',
  role: 'MANAGER',
  branchId: 'BR_Q1',
  branchName: 'CN Q1',
  token: 'tok-mgr',
};

describe('Section 2 Operational Endpoints Web Integration', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    if (!window.URL.createObjectURL) {
      window.URL.createObjectURL = vi.fn(() => 'blob:mock');
    }
    if (!window.URL.revokeObjectURL) {
      window.URL.revokeObjectURL = vi.fn();
    }
  });

  afterEach(() => {
    cleanup();
  });

  it('CardManagement hỗ trợ phát hành thẻ, cấu hình kênh và test ISO 8583', async () => {
    const user = userEvent.setup();
    vi.mocked(ApiService.fetchAdminCards).mockResolvedValue({
      success: true,
      data: [{
        id: 'card-1',
        userId: 'cust-1',
        type: 'debit',
        title: 'SEN HỒNG NAPAS',
        tier: 'DEBIT',
        scheme: 'NAPAS',
        maskedNumber: '9704 **** **** 1234',
        holder: 'ALICE NGUYEN',
        expiry: '12/30',
        limit: 50_000_000,
        available: 50_000_000,
        status: 'ACTIVE',
        onlinePayment: true,
        intlPayment: false,
        contactless: true,
        atmWithdraw: true,
        physical: true,
      }],
    });
    vi.mocked(ApiService.issueCard).mockResolvedValue({
      success: true,
      data: {
        id: 'card-new',
        userId: 'cust-2',
        type: 'virtual',
        title: 'VIRTUAL',
        tier: 'VIRTUAL',
        scheme: 'VISA',
        maskedNumber: '4791 **** **** 9999',
        holder: 'BOB TRAN',
        expiry: '12/31',
        limit: 20_000_000,
        available: 20_000_000,
        status: 'ACTIVE',
        onlinePayment: true,
        intlPayment: true,
        contactless: true,
        atmWithdraw: false,
        physical: false,
      },
    });
    vi.mocked(ApiService.updateCardSettings).mockResolvedValue({
      success: true,
      data: {
        id: 'card-1',
        userId: 'cust-1',
        type: 'debit',
        title: 'SEN HỒNG NAPAS',
        tier: 'DEBIT',
        scheme: 'NAPAS',
        maskedNumber: '9704 **** **** 1234',
        holder: 'ALICE NGUYEN',
        expiry: '12/30',
        limit: 80_000_000,
        available: 80_000_000,
        status: 'ACTIVE',
        onlinePayment: true,
        intlPayment: false,
        contactless: true,
        atmWithdraw: true,
        physical: true,
      },
    });
    vi.mocked(ApiService.authorizeCardIso8583).mockResolvedValue({
      success: true,
      data: { approved: true, isoResponseCode: '00', authCode: 'AUTH0099' },
    });

    render(<CardManagement currentStaff={staffManager} />);
    await waitFor(() => expect(screen.getByText('9704 **** **** 1234')).toBeInTheDocument());

    await user.click(screen.getByRole('button', { name: /Phát hành thẻ/i }));
    await user.click(screen.getByRole('button', { name: /Xác nhận phát hành/i }));
    await waitFor(() => expect(ApiService.issueCard).toHaveBeenCalled());

    await user.click(screen.getAllByRole('button', { name: /Cấu hình/i })[1]);
    await user.click(screen.getByRole('button', { name: /Lưu cấu hình/i }));
    await waitFor(() => expect(ApiService.updateCardSettings).toHaveBeenCalledWith(staffManager, 'card-1', expect.any(Object)));

    await user.click(screen.getAllByRole('button', { name: /Test ISO 8583/i })[1]);
    await user.click(screen.getByRole('button', { name: /Gửi chuẩn chi 0100/i }));
    await waitFor(() => expect(screen.getByText(/AUTH0099/)).toBeInTheDocument());
  });

  it('LoanManagement xem báo cáo CIC và chi tiết hợp đồng + lịch trả nợ', async () => {
    const user = userEvent.setup();
    vi.mocked(ApiService.fetchCicReport).mockResolvedValue({
      success: true,
      data: {
        totalLoans: 1,
        totalPrincipalOutstanding: 20_000_000,
        totalRiskProvision: 100_000,
        group1Count: 1,
        group1Amount: 20_000_000,
        group2Count: 0,
        group2Amount: 0,
        group3Count: 0,
        group3Amount: 0,
        group4Count: 0,
        group4Amount: 0,
        group5Count: 0,
        group5Amount: 0,
        contracts: [{
          id: 'loan-99',
          contractNumber: 'LN-2026-0099',
          userId: 'u-1',
          amount: 20_000_000,
          principalAmount: 20_000_000,
          termMonths: 6,
          purpose: 'Kinh doanh',
          status: 'APPROVED',
          cicGroup: 1,
          cicGroupName: 'Nợ đủ tiêu chuẩn',
          createdAt: '2026-12-01T00:00:00Z',
        }],
      },
    });
    vi.mocked(ApiService.fetchLoanDetail).mockResolvedValue({
      success: true,
      data: {
        id: 'loan-99',
        contractNumber: 'LN-2026-0099',
        userId: 'u-1',
        amount: 20_000_000,
        principalAmount: 20_000_000,
        termMonths: 6,
        purpose: 'Kinh doanh',
        status: 'APPROVED',
        createdAt: '2026-12-01T00:00:00Z',
      },
    });
    vi.mocked(ApiService.fetchLoanSchedule).mockResolvedValue({
      success: true,
      data: {
        contractNumber: 'LN-2026-0099',
        principalAmount: 20_000_000,
        termMonths: 6,
        schedule: [{
          termNumber: 1,
          dueDate: '2027-01-01',
          principalAmount: 3_333_333,
          interestAmount: 150_000,
          totalAmount: 3_483_333,
          remainingBalance: 16_666_667,
          status: 'UPCOMING',
        }],
      },
    });

    render(<LoanManagement currentStaff={staffManager} loans={[]} onRefresh={vi.fn()} />);
    await user.click(screen.getByRole('button', { name: /Xem báo cáo CIC/i }));
    await waitFor(() => expect(screen.getByText('LN-2026-0099')).toBeInTheDocument());

    await user.click(screen.getByRole('button', { name: /^Lịch trả nợ$/i }));
    await waitFor(() => expect(screen.getByText('Kỳ 1')).toBeInTheDocument());
  });

  it('ReconciliationManagement xem JSON report và hỗ trợ thao tác WAIVE break', async () => {
    const user = userEvent.setup();
    vi.mocked(ApiService.fetchReconciliationRuns).mockResolvedValue({
      success: true,
      data: [{
        runId: 'RUN-001',
        businessDate: '2026-12-04',
        partnerCode: 'NAPAS_MOCK',
        dryRun: true,
        totalInternalCount: 10,
        totalExternalCount: 10,
        matchedCount: 9,
        breakCount: 1,
        totalMatchedAmountVnd: 9_000_000,
        reportSha256: 'abc123def456abc123',
        executedBy: 'manager1',
        completedAt: '2026-12-04T05:00:00Z',
      }],
    });
    vi.mocked(ApiService.fetchReconciliationBreaks).mockResolvedValue({
      success: true,
      data: [{
        breakId: 'BRK-001',
        runId: 'RUN-001',
        businessDate: '2026-12-04',
        partnerCode: 'NAPAS_MOCK',
        transactionId: 'TXN-001',
        breakType: 'AMOUNT_MISMATCH',
        severity: 'MEDIUM',
        status: 'OPEN',
        slaDueAt: '2026-12-05T05:00:00Z',
        internalAmountVnd: 500_000,
        externalAmountVnd: 450_000,
      }],
    });
    vi.mocked(ApiService.fetchReconciliationRunReport).mockResolvedValue({
      success: true,
      data: {
        runId: 'RUN-001',
        businessDate: '2026-12-04',
        partnerCode: 'NAPAS_MOCK',
        dryRun: true,
        format: 'json',
        reportSha256: 'abc123def456',
        report: { matchedCount: 9, breakCount: 1 },
      },
    });
    vi.mocked(ApiService.applyReconciliationBreakAction).mockResolvedValue({ success: true });

    render(<ReconciliationManagement currentStaff={staffManager} />);
    await waitFor(() => expect(screen.getByText('RUN-001')).toBeInTheDocument());

    await user.click(screen.getByRole('button', { name: /JSON/i }));
    await waitFor(() => expect(screen.getByText(/Báo cáo Đối soát RUN-001/)).toBeInTheDocument());
    await user.click(screen.getByRole('button', { name: /^Đóng$/i }));

    await user.click(screen.getByRole('button', { name: /Waive/i }));
    await user.click(screen.getByRole('button', { name: /Thực hiện/i }));
    await waitFor(() =>
      expect(ApiService.applyReconciliationBreakAction).toHaveBeenCalledWith(
        staffManager,
        'BRK-001',
        'WAIVE',
        expect.any(String),
        undefined
      )
    );
  });

  it('LedgerManagement hiển thị Hệ thống TK, Lịch sử EOD và Sao kê theo ví', async () => {
    const user = userEvent.setup();
    vi.mocked(ApiService.fetchLedgerBalanceCheck).mockResolvedValue({ totalDebit: 1000, totalCredit: 1000, delta: 0, balanced: true });
    vi.mocked(ApiService.fetchJournalEntries).mockResolvedValue([]);
    vi.mocked(ApiService.fetchLedgerAccounts).mockResolvedValue([
      { id: 'acc-1', code: '1011', name: 'Quỹ tiền mặt', type: 'ASSET', balance: 5_000_000, currency: 'VND' },
    ]);
    vi.mocked(ApiService.fetchEodHistory).mockResolvedValue([
      {
        id: 'e1',
        batchId: 'EOD-2026-12-04',
        valueDate: '2026-12-04',
        nextValueDate: '2026-12-05',
        totalDebit: 1000,
        totalCredit: 1000,
        delta: 0,
        totalEntries: 1,
        totalPostings: 2,
        checksumPassed: true,
        corruptedAccounts: 0,
        makerCheckerPending: 0,
        outboxPending: 0,
        status: 'COMPLETED',
        executedBy: 'manager1',
      },
    ]);
    vi.mocked(ApiService.fetchEodChecksum).mockResolvedValue({
      totalAccountsChecked: 1,
      validAccountsCount: 1,
      corruptedAccountsCount: 0,
      mismatchedAccountCodes: [],
      allChecksumsValid: true,
    });
    vi.mocked(ApiService.fetchPaymentEodGate).mockResolvedValue({ overallStatus: 'READY', readyToClose: true });
    vi.mocked(ApiService.fetchWalletLedgerStatement).mockResolvedValue([
      { id: 'p1', accountId: 'acc-w1', type: 'CREDIT', amount: 500_000, currency: 'VND', description: 'Nạp quầy' },
    ]);

    render(<LedgerManagement staff={staffManager} />);
    await waitFor(() => expect(screen.getByText(/Checksum TK \(1\/1 hợp lệ\)/)).toBeInTheDocument());

    await user.click(screen.getByRole('tab', { name: /Hệ thống tài khoản/i }));
    expect(screen.getByText('1011')).toBeInTheDocument();

    await user.click(screen.getByRole('tab', { name: /Lịch sử EOD/i }));
    expect(screen.getByText('EOD-2026-12-04')).toBeInTheDocument();

    await user.click(screen.getByRole('tab', { name: /Sao kê Ví/i }));
    fireEvent.change(screen.getByPlaceholderText(/Nhập UUID ví/i), { target: { value: 'wallet-123' } });
    await user.click(screen.getByRole('button', { name: /Truy xuất sổ cái/i }));
    await waitFor(() => expect(screen.getByText('Nạp quầy')).toBeInTheDocument());
  });

  it('Savings, Remittance FX Quote, VAS Detail và Transaction PDF hoạt động', async () => {
    const user = userEvent.setup();
    vi.mocked(ApiService.fetchAdminSavings).mockResolvedValue([{
      id: 'sav-1',
      userId: 'cust-1',
      walletId: 'w-1',
      accountNumber: 'STK-001',
      productType: 'TERM_6M',
      productName: 'Tiết kiệm 6 tháng',
      principal: 10_000_000,
      interestRate: 5.8,
      termMonths: 6,
      expectedInterest: 290_000,
      rolloverType: 'AUTO_ROLLOVER_ALL',
      status: 'ACTIVE',
      startDate: '2026-11-01',
      maturityDate: '2027-05-01',
    }]);
    vi.mocked(ApiService.withdrawSavingsPartial).mockResolvedValue({ success: true, message: 'Rút gốc từng phần ok' });

    const { unmount } = render(<SavingsManagement currentStaff={staffManager} />);
    await waitFor(() => expect(screen.getByText('STK-001')).toBeInTheDocument());
    await user.click(screen.getByRole('button', { name: /Rút gốc 1 phần/i }));
    await user.click(screen.getByRole('button', { name: /Xác nhận rút từng phần/i }));
    await waitFor(() => expect(ApiService.withdrawSavingsPartial).toHaveBeenCalledWith(staffManager, 'sav-1', 1_000_000));
    unmount();

    // FX Quote & SWIFT Detail
    vi.mocked(ApiService.fetchFxRates).mockResolvedValue([]);
    vi.mocked(ApiService.fetchAdminSwiftTransfers).mockResolvedValue({ success: true, data: [] });
    vi.mocked(ApiService.createFxQuote).mockResolvedValue({
      success: true,
      data: {
        id: 'q1',
        currency: 'USD',
        foreignAmount: 1000,
        appliedRateVnd: 25450,
        vndAmount: 25_450_000,
        feeVnd: 220_000,
        totalVnd: 25_670_000,
        expiresAt: '2026-12-04T06:00:00Z',
      },
    });
    const r2 = render(<RemittanceManagement currentStaff={staffManager} />);
    await user.click(screen.getByRole('button', { name: /Khóa tỷ giá FX/i }));
    await waitFor(() => expect(screen.getByText(/25\.670\.000 VND/)).toBeInTheDocument());
    r2.unmount();

    // VAS Detail
    vi.mocked(ApiService.fetchVasProviders).mockResolvedValue([]);
    vi.mocked(ApiService.fetchVasProducts).mockResolvedValue([]);
    vi.mocked(ApiService.fetchAdminVasOrders).mockResolvedValue({
      success: true,
      data: [{
        id: 'vas-1',
        orderCode: 'VAS-2026-1',
        userId: 'u-1',
        providerCode: 'IMEDIA',
        productSku: 'VT50',
        category: 'TELCO_TOPUP',
        amountVnd: 50_000,
        commissionVnd: 1_500,
        status: 'FULFILLED',
        idempotencyKey: 'idem-1',
        createdAt: '2026-12-04T05:00:00Z',
        updatedAt: '2026-12-04T05:00:00Z',
      }],
    });
    vi.mocked(ApiService.fetchVasOrderDetail).mockResolvedValue({
      success: true,
      data: {
        id: 'vas-1',
        orderCode: 'VAS-2026-1',
        userId: 'u-1',
        providerCode: 'IMEDIA',
        productSku: 'VT50',
        category: 'TELCO_TOPUP',
        amountVnd: 50_000,
        commissionVnd: 1_500,
        status: 'FULFILLED',
        idempotencyKey: 'idem-1',
        providerRef: 'IMEDIA-REF-777',
        createdAt: '2026-12-04T05:00:00Z',
        updatedAt: '2026-12-04T05:00:00Z',
      },
    });
    const r3 = render(<LifestyleVasManagement currentStaff={staffManager} />);
    await waitFor(() => expect(screen.getByText('VAS-2026-1')).toBeInTheDocument());
    await user.click(screen.getByRole('button', { name: /Chi tiết/i }));
    await waitFor(() => expect(screen.getByText('IMEDIA-REF-777')).toBeInTheDocument());
    r3.unmount();

    // Transaction PDF Chuẩn
    vi.mocked(ApiService.downloadReceiptPdf).mockResolvedValue(new Blob(['%PDF-1.4'], { type: 'application/pdf' }));
    render(
      <TransactionHistory
        deposits={[{
          id: 'tx-hist-1',
          code: 'DEP-100',
          customerName: 'ALICE',
          accountNumber: 'W-1',
          amount: 1_000_000,
          makerName: 'Teller',
          makerId: 'tel-1',
          status: 'COMPLETED',
          timestamp: '2026-12-04T05:00:00Z',
        }]}
        onReceipt={vi.fn()}
        staff={staffManager}
      />
    );
    await user.click(screen.getByRole('button', { name: /PDF Chuẩn/i }));
    await waitFor(() => expect(ApiService.downloadReceiptPdf).toHaveBeenCalledWith(staffManager, 'tx-hist-1'));
  });

  it('SupportDeskManagement đóng ticket & tải Live Chat rooms', async () => {
    const user = userEvent.setup();
    vi.mocked(ApiService.fetchSupportTickets).mockResolvedValue([{
      id: 'tkt-1',
      userId: 'cust-1',
      subject: 'Hỗ trợ nạp tiền',
      description: 'Cần hỗ trợ',
      category: 'PAYMENT',
      status: 'OPEN',
      priority: 'HIGH',
      createdAt: '2026-12-04T05:00:00Z',
      updatedAt: '2026-12-04T05:00:00Z',
    }]);
    vi.mocked(ApiService.fetchTicketDetail).mockResolvedValue({
      ticket: {
        id: 'tkt-1',
        userId: 'cust-1',
        subject: 'Hỗ trợ nạp tiền',
        description: 'Cần hỗ trợ',
        category: 'PAYMENT',
        status: 'OPEN',
        priority: 'HIGH',
        createdAt: '2026-12-04T05:00:00Z',
        updatedAt: '2026-12-04T05:00:00Z',
      },
      messages: [],
    });
    vi.mocked(ApiService.fetchLiveChatPresence).mockResolvedValue({ onlineCount: 2, users: [] });
    vi.mocked(ApiService.fetchLiveChatAdminRooms).mockResolvedValue([]);
    vi.mocked(ApiService.closeSupportTicket).mockResolvedValue({ success: true, message: 'Đã đóng' });

    render(<SupportDeskManagement currentStaff={staffManager} />);
    await waitFor(() => expect(screen.getByRole('button', { name: /^Đóng Ticket$/i })).toBeInTheDocument());

    await user.click(screen.getByRole('button', { name: 'Đóng Ticket' }));
    await user.click(screen.getByRole('button', { name: 'Đóng ticket' }));
    await waitFor(() => expect(ApiService.closeSupportTicket).toHaveBeenCalledWith(staffManager, 'tkt-1'));

    await user.click(screen.getByRole('button', { name: /Live Chat Rooms/i }));
    await waitFor(() => expect(ApiService.fetchLiveChatAdminRooms).toHaveBeenCalledWith(staffManager));
  });

  it('AdminOperations lập lệnh điều chuyển két quỹ, chạy hóa đơn đến hạn và sửa cán bộ', async () => {
    const user = userEvent.setup();
    const fetchSpy = vi.fn(async () => new Response(JSON.stringify({ success: true, data: [] }), { status: 200 }));
    vi.stubGlobal('fetch', fetchSpy);
    vi.mocked(ApiService.fetchStaffMembers).mockResolvedValue([{
      id: 'st-2',
      username: 'teller2',
      fullName: 'Teller Two',
      phoneNumber: '0902000222',
      email: 'teller2@senhong.vn',
      role: 'TELLER',
      branchId: 'BR_Q1',
      status: 'ACTIVE',
    }]);
    vi.mocked(ApiService.fetchNotificationDlqStats).mockResolvedValue(null);
    vi.mocked(ApiService.fetchNotificationProviderHealth).mockResolvedValue(null);
    vi.mocked(ApiService.fetchEodReadiness).mockResolvedValue(null);
    vi.mocked(ApiService.fetchEodChecksum).mockResolvedValue(null);
    vi.mocked(ApiService.fetchPaymentEodGate).mockResolvedValue(null);
    vi.mocked(ApiService.fetchResilienceDashboard).mockResolvedValue(null);
    vi.mocked(ApiService.fetchEkycAiHealth).mockResolvedValue(null);
    vi.mocked(ApiService.fetchEkycAiMetrics).mockResolvedValue(null);
    vi.mocked(ApiService.fetchChatbotHealth).mockResolvedValue(null);
    vi.mocked(ApiService.executeDueBillSubscriptions).mockResolvedValue({ success: true, data: { processed: 1 } });
    vi.mocked(ApiService.createVaultTransfer).mockResolvedValue({ success: true, message: 'CIT ok' });
    vi.mocked(ApiService.updateStaffMember).mockResolvedValue({ success: true });

    try {
      render(<AdminOperations staff={staffManager} />);
      await waitFor(() => expect(screen.getByText(/Teller Two/)).toBeInTheDocument());

      await user.click(screen.getByRole('button', { name: /Chạy hóa đơn đến hạn/i }));
      await waitFor(() => expect(ApiService.executeDueBillSubscriptions).toHaveBeenCalledWith(staffManager));

      await user.click(screen.getByRole('button', { name: /\+ Lập lệnh CIT/i }));
      await user.click(screen.getByRole('button', { name: /Tạo lệnh điều chuyển CIT/i }));
      await waitFor(() => expect(ApiService.createVaultTransfer).toHaveBeenCalled());

      await user.click(screen.getByRole('button', { name: /^Sửa$/i }));
      await user.click(screen.getByRole('button', { name: /Lưu thay đổi/i }));
      await waitFor(() => expect(ApiService.updateStaffMember).toHaveBeenCalledWith(staffManager, 'st-2', expect.any(Object)));
    } finally {
      vi.unstubAllGlobals();
    }
  });
});
