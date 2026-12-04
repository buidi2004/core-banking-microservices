import { cleanup, render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it } from 'vitest';
import { AdminChartsSection } from '../AdminChartsSection';

afterEach(() => {
  cleanup();
});

describe('AdminChartsSection', () => {
  it('hiển thị dải KPI, 2 biểu đồ tròn và 2 biểu đồ cột với dữ liệu thật', () => {
    render(
      <AdminChartsSection
        transactions={[
          { id: 'tx-1', transactionType: 'P2P_TRANSFER', status: 'COMPLETED', amount: 1_500_000 },
          { id: 'tx-2', transactionType: 'CASH_DEPOSIT', status: 'COMPLETED', amount: 5_000_000 },
          { id: 'tx-3', transactionType: 'P2P_TRANSFER', status: 'FAILED', amount: 250_000 },
        ]}
        transactionTotalCount={3}
        amlAlerts={[{ id: 'aml-1' }]}
        scheduledTransfers={[{ id: 'sch-1' }]}
        disputes={[
          {
            id: 'disp-1',
            transactionId: 'tx-3',
            customerId: 'cust-1',
            disputeType: 'FAILED_TRANSFER',
            status: 'OPEN',
            refundAmount: 250_000,
            reason: 'Timeout',
            createdBy: 'teller1',
            createdAt: '2026-12-04T00:00:00Z',
            updatedAt: '2026-12-04T00:00:00Z',
          },
        ]}
        supportTickets={[{ id: 't-1', status: 'RESOLVED' }]}
        vaultTransfers={[{ id: 'v-1', fromBranchId: 'BR_Q1' }]}
        staffMembers={[
          {
            id: 'st-1',
            username: 'teller1',
            fullName: 'Teller One',
            phoneNumber: '0901',
            email: 't1@senhong.vn',
            role: 'TELLER',
            branchId: 'BR_Q1',
            status: 'ACTIVE',
          },
          {
            id: 'st-2',
            username: 'mgr1',
            fullName: 'Manager One',
            phoneNumber: '0902',
            email: 'm1@senhong.vn',
            role: 'MANAGER',
            branchId: 'BR_HK',
            status: 'ACTIVE',
          },
        ]}
        eodBalanced={true}
        eodReadyToClose={true}
        eodMakerCheckerPending={0}
        eodOutboxPending={0}
        ekycMetrics={{
          service: 'ekyc-service',
          uptimeSeconds: 1200,
          windowSize: 50,
          latencyMs: { p50: 120, p95: 310, max: 480, slaTargetMs: 1000, slaBreaches: 0 },
          decisions: { approved: 40, autoApproved: 35, manualReview: 7, rejected: 3 },
          errorCodes: {},
        }}
        notificationDlq={{
          exchange: 'wallet.transaction.events',
          dlqQueueName: 'notification.events.dlq',
          dlqRoutingKey: 'notification.dlq',
          mainQueueName: 'notification.events.queue',
          messageCount: 1,
          mainQueueMessageCount: 4,
        }}
      />
    );

    expect(screen.getByText('Tổng giao dịch hệ thống')).toBeInTheDocument();
    expect(screen.getByText('Cơ cấu giao dịch theo loại nghiệp vụ')).toBeInTheDocument();
    expect(screen.getByText('Khối lượng giao dịch theo nghiệp vụ')).toBeInTheDocument();
    expect(screen.getByText('Tỷ trọng Vận hành & Kiểm soát')).toBeInTheDocument();
    expect(screen.getByText('Phân bổ Chi nhánh & Hiệu năng SLA')).toBeInTheDocument();
    expect(screen.getByText('3 giao dịch')).toBeInTheDocument();
    expect(screen.getAllByText('Chuyển tiền P2P').length).toBeGreaterThanOrEqual(1);
    expect(screen.getAllByText('Nạp tiền quầy').length).toBeGreaterThanOrEqual(1);
  });

  it('chuyển đổi chế độ biểu đồ tròn và biểu đồ cột và hiển thị trạng thái rỗng hợp lệ', async () => {
    const user = userEvent.setup();
    render(
      <AdminChartsSection
        transactions={[]}
        transactionTotalCount={0}
        amlAlerts={[]}
        scheduledTransfers={[]}
        disputes={[]}
        supportTickets={[]}
        vaultTransfers={[]}
        staffMembers={[]}
        ekycMetrics={{
          service: 'ekyc-service',
          uptimeSeconds: 100,
          windowSize: 10,
          latencyMs: { p50: 85, p95: 190, max: 250, slaTargetMs: 1000, slaBreaches: 0 },
          decisions: { approved: 8, autoApproved: 6, manualReview: 1, rejected: 1 },
          errorCodes: {},
        }}
      />
    );

    expect(screen.getByText('Chưa có dữ liệu giao dịch để vẽ biểu đồ tròn.')).toBeInTheDocument();
    expect(screen.getByText('Chưa có dữ liệu giao dịch để vẽ biểu đồ cột.')).toBeInTheDocument();

    await user.click(screen.getByRole('button', { name: 'AI eKYC' }));
    expect(screen.getByText('Duyệt tự động')).toBeInTheDocument();
    expect(screen.getAllByText('Chờ hậu kiểm').length).toBeGreaterThanOrEqual(1);

    await user.click(screen.getByRole('button', { name: 'SLA & Queue' }));
    expect(screen.queryByText('Chưa có dữ liệu chi nhánh hoặc chỉ số SLA.')).not.toBeInTheDocument();
  });

  it('hiển thị biểu đồ nhận diện khuôn mặt eKYC (tỷ lệ giống, độ sống thực) và biểu đồ từng tài khoản bằng tiếng Việt', async () => {
    const user = userEvent.setup();
    render(
      <AdminChartsSection
        transactions={[
          { id: 'tx-1', sourceWalletId: 'w-1', type: 'TRANSFER_OUT', status: 'SUCCESS', amount: 12_000_000 },
          { id: 'tx-2', sourceWalletId: 'w-2', type: 'CASH_DEPOSIT', status: 'COMPLETED', amount: 8_000_000 },
        ]}
        transactionTotalCount={2}
        amlAlerts={[]}
        scheduledTransfers={[]}
        disputes={[]}
        supportTickets={[]}
        vaultTransfers={[]}
        staffMembers={[]}
        ekycHealth={{
          service: 'ekyc-service',
          status: 'UP',
          redisBacked: true,
          aiStatus: 'SERVING',
          provider: 'insightface',
          loadedModels: ['buffalo_l'],
          faceMatchThreshold: 0.65,
          sessionTtlSeconds: 600,
        }}
        kycApplications={[
          {
            id: 'kyc-1',
            userId: 'u-1',
            documentType: 'CHIP_ID_CARD',
            documentNumber: '079204001111',
            verificationStatus: 'APPROVED',
            faceSimilarity: 0.92,
            livenessScore: 0.98,
            ocrExtractedData: { fullName: 'Nguyễn Văn An' },
            createdAt: '2026-12-04T00:00:00Z',
          },
          {
            id: 'kyc-2',
            userId: 'u-2',
            documentType: 'CHIP_ID_CARD',
            documentNumber: '079204002222',
            verificationStatus: 'PENDING',
            faceSimilarity: 0.58,
            livenessScore: 0.88,
            ocrExtractedData: { fullName: 'Trần Thị Bình' },
            createdAt: '2026-12-04T00:00:00Z',
          },
        ]}
        adminAccounts={[
          {
            id: 'w-1',
            walletId: 'w-1',
            accountNumber: '190011112222',
            userId: 'u-1',
            customerName: 'Nguyễn Văn An',
            phoneNumber: '0901111222',
            citizenId: '079204001111',
            balance: 45_000_000,
            overdraftLimit: 0,
            currency: 'VND',
            status: 'ACTIVE',
            kycTier: 'VERIFIED_BIOMETRIC',
          },
          {
            id: 'w-2',
            walletId: 'w-2',
            accountNumber: '190033334444',
            userId: 'u-2',
            customerName: 'Trần Thị Bình',
            phoneNumber: '0903333444',
            citizenId: '079204002222',
            balance: 15_000_000,
            overdraftLimit: 0,
            currency: 'VND',
            status: 'BLOCKED',
            kycTier: 'BASIC',
          },
        ]}
      />
    );

    // Biểu đồ nhận diện khuôn mặt
    expect(screen.getByText('Nhận diện khuôn mặt: Tỷ lệ giống & Độ sống thực')).toBeInTheDocument();
    expect(screen.getByText('Kết quả xét duyệt nhận diện khuôn mặt')).toBeInTheDocument();
    expect(screen.getByText('Tỷ lệ giống TB')).toBeInTheDocument();
    expect(screen.getAllByText('75%').length).toBeGreaterThanOrEqual(1);
    expect(screen.getAllByText('93%').length).toBeGreaterThanOrEqual(1);
    expect(screen.getByText('1/2 hồ sơ')).toBeInTheDocument();

    // Biểu đồ từng tài khoản
    expect(screen.getByText('Phân tích từng tài khoản khách hàng')).toBeInTheDocument();
    expect(screen.getByText('Cơ cấu tài khoản theo Hạng KYC & Trạng thái')).toBeInTheDocument();
    expect(screen.getByText('2 tài khoản')).toBeInTheDocument();

    await user.click(screen.getByRole('button', { name: 'Giao dịch phát sinh' }));
    await user.click(screen.getByRole('button', { name: 'Trạng thái TK' }));
    expect(screen.getByText('Đang hoạt động')).toBeInTheDocument();
    expect(screen.getAllByText(/khóa/i).length).toBeGreaterThanOrEqual(1);
  });
});
