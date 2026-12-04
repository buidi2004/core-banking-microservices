import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest';
import { render, screen, fireEvent, waitFor, cleanup } from '@testing-library/react';
import { CardManagement } from '../CardManagement';
import { ReconciliationManagement } from '../ReconciliationManagement';
import { RiskLimitManagement } from '../RiskLimitManagement';
import { LoanManagement } from '../LoanManagement';
import { AmlCaseManagement } from '../AmlCaseManagement';
import { RemittanceManagement } from '../RemittanceManagement';
import { LifestyleVasManagement } from '../LifestyleVasManagement';
import { ApiService } from '../../api';
import type { LoggedInStaff } from '../../types';

vi.mock('../../api', () => ({
  ApiService: {
    fetchAdminCards: vi.fn(),
    updateAdminCardStatus: vi.fn(),
    fetchReconciliationRuns: vi.fn(),
    fetchReconciliationBreaks: vi.fn(),
    importReconciliationStatement: vi.fn(),
    triggerReconciliationRun: vi.fn(),
    applyReconciliationBreakAction: vi.fn(),
    fetchRiskRules: vi.fn(),
    createAndPublishRiskRule: vi.fn(),
    fetchRiskLimits: vi.fn(),
    upsertRiskLimit: vi.fn(),
    fetchRiskDecisions: vi.fn(),
    evaluateRiskShadow: vi.fn(),
    classifyCicDebt: vi.fn(),
    fetchAmlCases: vi.fn(),
    fetchOverdueAmlCases: vi.fn(),
    updateAmlCaseStatus: vi.fn(),
    fetchFxRates: vi.fn(),
    fetchAdminSwiftTransfers: vi.fn(),
    settleSwiftTransfer: vi.fn(),
    rejectSwiftTransfer: vi.fn(),
    fetchVasProviders: vi.fn(),
    fetchVasProducts: vi.fn(),
    fetchAdminVasOrders: vi.fn(),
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

const staffTeller: LoggedInStaff = {
  id: 'tel-1',
  username: 'teller1',
  fullName: 'Teller One',
  role: 'TELLER',
  branchId: 'BR_Q1',
  branchName: 'CN Q1',
  token: 'tok-tel',
};

describe('Polyglot 4-Service Web Portal Integration', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  afterEach(() => {
    cleanup();
  });

  it('CardManagement tải thẻ từ card-service và khóa thẻ', async () => {
    vi.mocked(ApiService.fetchAdminCards).mockResolvedValue({
      success: true,
      data: [{
        id: 'card-1',
        userId: 'u-1',
        type: 'credit',
        title: 'SEN HỒNG VISA SIGNATURE',
        tier: 'THẺ TÍN DỤNG QUỐC TẾ',
        scheme: 'VISA',
        maskedNumber: '•••• •••• •••• 5671',
        holder: 'NGUYEN VAN A',
        expiry: '11/31',
        limit: 150000000,
        available: 112500000,
        status: 'ACTIVE',
        onlinePayment: true,
        intlPayment: true,
        contactless: true,
        atmWithdraw: true,
        physical: true,
      }],
    });
    vi.mocked(ApiService.updateAdminCardStatus).mockResolvedValue({
      success: true,
      data: {
        id: 'card-1',
        userId: 'u-1',
        type: 'credit',
        title: 'SEN HỒNG VISA SIGNATURE',
        tier: 'THẺ TÍN DỤNG QUỐC TẾ',
        scheme: 'VISA',
        maskedNumber: '•••• •••• •••• 5671',
        holder: 'NGUYEN VAN A',
        expiry: '11/31',
        limit: 150000000,
        available: 112500000,
        status: 'LOCKED',
        onlinePayment: true,
        intlPayment: true,
        contactless: true,
        atmWithdraw: true,
        physical: true,
      },
    });

    render(<CardManagement currentStaff={staffTeller} />);
    await waitFor(() => expect(screen.getByText('•••• •••• •••• 5671')).toBeInTheDocument());

    fireEvent.click(screen.getByText('Khóa tạm'));
    await waitFor(() => expect(ApiService.updateAdminCardStatus).toHaveBeenCalledWith(staffTeller, 'card-1', 'LOCKED'));
  });

  it('ReconciliationManagement hiển thị runs/breaks và cho Manager chạy Dry Run', async () => {
    vi.mocked(ApiService.fetchReconciliationRuns).mockResolvedValue({
      success: true,
      data: [{
        runId: 'RUN-01',
        businessDate: '2026-11-30',
        partnerCode: 'NAPAS_MOCK',
        dryRun: true,
        totalInternalCount: 10,
        totalExternalCount: 10,
        matchedCount: 9,
        breakCount: 1,
        totalMatchedAmountVnd: 9000000,
        reportSha256: 'abc123def4567890',
        executedBy: 'manager1',
        completedAt: '2026-11-30T10:00:00Z',
      }],
    });
    vi.mocked(ApiService.fetchReconciliationBreaks).mockResolvedValue({
      success: true,
      data: [],
    });
    vi.mocked(ApiService.triggerReconciliationRun).mockResolvedValue({
      success: true,
      data: {
        runId: 'RUN-02',
        businessDate: '2026-11-30',
        partnerCode: 'NAPAS_MOCK',
        dryRun: true,
        totalInternalCount: 10,
        totalExternalCount: 10,
        matchedCount: 10,
        breakCount: 0,
        totalMatchedAmountVnd: 10000000,
        reportSha256: 'fedcba9876543210',
        executedBy: 'manager1',
        completedAt: '2026-11-30T10:05:00Z',
      },
    });

    render(<ReconciliationManagement currentStaff={staffManager} />);
    await waitFor(() => expect(screen.getByText('RUN-01')).toBeInTheDocument());

    fireEvent.click(screen.getByText('Dry Run'));
    await waitFor(() => expect(ApiService.triggerReconciliationRun).toHaveBeenCalled());
  });

  it('RiskLimitManagement tải hạn mức/rules và chạy Shadow Check', async () => {
    vi.mocked(ApiService.fetchRiskRules).mockResolvedValue({
      success: true,
      data: [{
        id: 'r-1',
        code: 'VELOCITY_5M_EXCEEDED',
        name: 'Velocity check',
        version: 1,
        priority: 10,
        action: 'REVIEW',
        scoreDelta: 55,
        enabled: true,
        published: true,
      }],
    });
    vi.mocked(ApiService.fetchRiskLimits).mockResolvedValue({
      success: true,
      data: [{
        id: 'lim-1',
        targetType: 'KYC_TIER',
        targetId: 'TIER_2',
        perTransactionLimitVnd: 50000000,
        dailyLimitVnd: 50000000,
        monthlyLimitVnd: 300000000,
      }],
    });
    vi.mocked(ApiService.fetchRiskDecisions).mockResolvedValue({ success: true, data: [] });
    vi.mocked(ApiService.evaluateRiskShadow).mockResolvedValue({
      success: true,
      data: { decision: 'APPROVE', score: 0, reasonCodes: [] },
    });

    render(<RiskLimitManagement currentStaff={staffManager} />);
    await waitFor(() => expect(screen.getByText('VELOCITY_5M_EXCEEDED')).toBeInTheDocument());

    fireEvent.click(screen.getByText('Đánh giá'));
    await waitFor(() => expect(screen.getByText(/APPROVE \| score=0/)).toBeInTheDocument());
  });

  it('LoanManagement gọi classifyCicDebt từ lending-service', async () => {
    vi.mocked(ApiService.classifyCicDebt).mockResolvedValue({
      success: true,
      data: {
        totalLoans: 5,
        totalPrincipalOutstanding: 45000000,
        totalRiskProvision: 500000,
        group1Count: 4,
        group1Amount: 35000000,
        group2Count: 1,
        group2Amount: 10000000,
        group3Count: 0,
        group3Amount: 0,
        group4Count: 0,
        group4Amount: 0,
        group5Count: 0,
        group5Amount: 0,
      },
    });

    render(<LoanManagement currentStaff={staffManager} loans={[]} onRefresh={vi.fn()} />);
    fireEvent.click(screen.getByText('Phân loại nợ CIC (TT11)'));
    await waitFor(() => expect(screen.getByText(/TỔNG 5 HỢP ĐỒNG/)).toBeInTheDocument());
  });

  it('AmlCaseManagement tải hồ sơ từ aml-compliance-service (Ruby + MongoDB) và hiển thị Risk Score', async () => {
    vi.mocked(ApiService.fetchAmlCases).mockResolvedValue([
      {
        id: 'aml-1',
        transactionId: 'MT103-TEST-01',
        customerId: 'user-1',
        status: 'OPEN',
        reason: 'PEP Watchlist Hit',
        riskScore: 70,
        sourceChannel: 'SWIFT_REMITTANCE',
      },
    ]);

    render(<AmlCaseManagement currentStaff={staffManager} />);
    await waitFor(() => expect(screen.getByText('MT103-TEST-01')).toBeInTheDocument());
    expect(screen.getByText('SWIFT_REMITTANCE')).toBeInTheDocument();
    expect(screen.getByText('Risk: 70')).toBeInTheDocument();
  });

  it('RemittanceManagement tải tỷ giá FX & điện SWIFT từ CockroachDB và cho Manager từ chối hoàn tiền', async () => {
    vi.mocked(ApiService.fetchFxRates).mockResolvedValue([
      {
        currency: 'USD',
        countryName: 'Hoa Kỳ (Mỹ)',
        buyRateVnd: '25200.0000',
        sellRateVnd: '25450.0000',
        defaultSwift: 'CHASUS33',
        defaultBankName: 'JPMorgan Chase',
        source: 'SBV_INTERBANK',
        updatedAt: '2026-12-04T00:00:00Z',
      },
    ]);
    vi.mocked(ApiService.fetchAdminSwiftTransfers).mockResolvedValue({
      success: true,
      data: [
        {
          id: 'swift-1',
          uetr: 'uetr-1',
          mt103Ref: 'MT103-E2E-888',
          userId: 'user-1',
          currency: 'USD',
          foreignAmount: '100.00',
          appliedRateVnd: '25450.0000',
          vndAmount: 2545000,
          feeVnd: 120000,
          totalVnd: 2665000,
          beneficiaryName: 'NGUYEN VAN A',
          beneficiaryAccount: 'DE89370400440532013000',
          swiftCode: 'DEUTDEFF',
          bankName: 'Deutsche Bank',
          countryCode: 'DE',
          purpose: 'STUDY',
          amlScreeningStatus: 'CLEAR',
          status: 'DEBITED',
          createdAt: '2026-12-04T00:00:00Z',
          updatedAt: '2026-12-04T00:00:00Z',
        },
      ],
    });
    vi.mocked(ApiService.rejectSwiftTransfer).mockResolvedValue({ success: true });

    render(<RemittanceManagement currentStaff={staffManager} />);
    await waitFor(() => expect(screen.getByText('MT103-E2E-888')).toBeInTheDocument());
    expect(screen.getByText('CHASUS33')).toBeInTheDocument();

    fireEvent.click(screen.getByText('Từ chối & Hoàn tiền'));
    await waitFor(() => expect(screen.getByText('Từ chối điện SWIFT & Hoàn tiền VND')).toBeInTheDocument());
  });

  it('LifestyleVasManagement tải đối tác và đơn hàng VAS từ MariaDB', async () => {
    vi.mocked(ApiService.fetchVasProviders).mockResolvedValue([
      {
        id: 'prov-imedia',
        code: 'IMEDIA_FLIGHT',
        name: 'iMedia Air Ticketing Partner',
        category: 'FLIGHT',
        commissionBps: 250,
        active: true,
      },
    ]);
    vi.mocked(ApiService.fetchVasProducts).mockResolvedValue([]);
    vi.mocked(ApiService.fetchAdminVasOrders).mockResolvedValue({
      success: true,
      data: [
        {
          id: 'ord-1',
          orderCode: 'FLT-ABC999',
          userId: 'user-1',
          providerCode: 'IMEDIA_FLIGHT',
          productSku: 'VN-1823',
          category: 'FLIGHT',
          amountVnd: 945000,
          commissionVnd: 23625,
          status: 'FULFILLED',
          idempotencyKey: 'idem-1',
          createdAt: '2026-12-04T00:00:00Z',
          updatedAt: '2026-12-04T00:00:00Z',
        },
      ],
    });

    render(<LifestyleVasManagement currentStaff={staffManager} />);
    await waitFor(() => expect(screen.getByText('FLT-ABC999')).toBeInTheDocument());
    expect(screen.getByText('VN-1823')).toBeInTheDocument();
  });
});
