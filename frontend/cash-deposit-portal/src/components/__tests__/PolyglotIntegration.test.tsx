import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest';
import { render, screen, fireEvent, waitFor, cleanup } from '@testing-library/react';
import { CardManagement } from '../CardManagement';
import { ReconciliationManagement } from '../ReconciliationManagement';
import { RiskLimitManagement } from '../RiskLimitManagement';
import { LoanManagement } from '../LoanManagement';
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
});
