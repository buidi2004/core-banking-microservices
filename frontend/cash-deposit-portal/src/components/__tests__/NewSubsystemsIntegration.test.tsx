import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest';
import { render, screen, fireEvent, waitFor, cleanup } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { CryptoSigningManagement } from '../CryptoSigningManagement';
import { ChatbotManagement } from '../ChatbotManagement';
import { KycManagement } from '../KycManagement';
import { TransferForm } from '../TransferForm';
import { ApiService } from '../../api';
import type { CustomerAccount, LoggedInStaff } from '../../types';

vi.mock('../../api', () => ({
  ApiService: {
    fetchCryptoStatus: vi.fn(),
    activateSmartOtp: vi.fn(),
    changeSmartOtpPin: vi.fn(),
    toggleSmartOtpSettings: vi.fn(),
    syncSmartOtpTime: vi.fn(),
    generateSmartOtp: vi.fn(),
    verifySmartOtp: vi.fn(),
    signCryptoPayload: vi.fn(),
    verifyCryptoSignature: vi.fn(),
    listCryptoSigningLogs: vi.fn(),
    signCryptoReceipt: vi.fn(),
    downloadSignedReceiptPdf: vi.fn(),
    fetchChatbotHealth: vi.fn(),
    sendChatbotQuery: vi.fn(),
    triggerChatbotIngest: vi.fn(),
    fetchChatbotWeaknesses: vi.fn().mockResolvedValue({}),
    fetchChatbotAnalytics: vi.fn().mockResolvedValue({}),
    fetchRuntimeConfig: vi.fn().mockResolvedValue({}),
    fetchKbDocs: vi.fn().mockResolvedValue([]),
    fetchKbDocContent: vi.fn().mockResolvedValue({ success: true, content: '# Demo' }),
    upsertKbDoc: vi.fn().mockResolvedValue({ success: true, data: { filename: 'demo.md' } }),
    deleteKbDoc: vi.fn().mockResolvedValue({ success: true }),
    fetchSemanticCache: vi.fn().mockResolvedValue([]),
    fetchChatbotLogs: vi.fn().mockResolvedValue([]),
    fetchKycApplications: vi.fn(),
    fetchEkycAiHealth: vi.fn(),
    fetchEkycAiMetrics: vi.fn(),
    lookupRecipientInfo: vi.fn(),
    executeBatchTransfer: vi.fn(),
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

const sampleAccounts: CustomerAccount[] = [
  {
    userId: 'user-sender-1',
    accountNumber: 'W-SENDER-01',
    phoneNumber: '0909876543',
    citizenId: '079090000111',
    customerName: 'TRAN VAN GUI',
    balance: 50_000_000,
    status: 'ACTIVE',
    kycTier: 'VERIFIED_BIOMETRIC',
    branchName: 'CN Q1',
  },
  {
    userId: 'user-alice-1',
    accountNumber: 'W-ALICE-01',
    phoneNumber: '0901234567',
    citizenId: '079090123456',
    customerName: 'ALICE NGUYEN',
    balance: 10_000_000,
    status: 'ACTIVE',
    kycTier: 'VERIFIED_BIOMETRIC',
    branchName: 'CN Q1',
  },
];

describe('4 Newly Wired Portal Subsystems', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  afterEach(() => {
    cleanup();
  });

  it('CryptoSigningManagement sinh Smart OTP, xác thực và ký biên lai PDF', async () => {
    const user = userEvent.setup();

    vi.mocked(ApiService.fetchCryptoStatus).mockResolvedValue({
      activated: true,
      userId: 'mgr-1',
      smartOtpEnabled: true,
      biometricBinding: true,
      deviceId: 'portal-BR_Q1',
      deviceName: 'Quầy Q1',
      signerName: 'Manager One',
      caProvider: 'Sen Hồng CA',
      algorithm: 'Ed25519 / SHA-256 HSM',
      certificateSerial: 'SHB-PKI-9988',
      publicKeyBase64: 'pk-b64-001',
      validFrom: '2026-01-01T00:00:00Z',
      validUntil: '2027-01-01T00:00:00Z',
      serverEpochMs: 1796361200000,
      remainingSeconds: 22,
      signingLogs: [],
    });
    vi.mocked(ApiService.listCryptoSigningLogs).mockResolvedValue([
      {
        id: 'log-1',
        userId: 'mgr-1',
        entityType: 'RECEIPT_PDF',
        entityId: 'tx-seed-1',
        title: 'Biên lai GD-SEED-1',
        payloadSha256: 'abc123sha256',
        signatureBase64: 'sig-1',
        publicKeyBase64: 'pk-b64-001',
        certificateSerial: 'SHB-PKI-9988',
        amountVnd: 5000000,
        algorithm: 'Ed25519-SHA256',
        status: 'SIGNED',
        signedAt: '2026-12-04T05:00:00Z',
      },
    ]);
    vi.mocked(ApiService.generateSmartOtp).mockResolvedValue({
      success: true,
      data: {
        otpCode: '654321',
        remainingSeconds: 25,
        step: 1001,
        serverEpochMs: 1796361200000,
        challengeId: 'ch-1',
        deviceId: 'portal-BR_Q1',
        algorithm: 'OCRA-HMAC-SHA256-6D',
      },
    });
    vi.mocked(ApiService.verifySmartOtp).mockResolvedValue({
      success: true,
      data: {
        valid: true,
        step: 1001,
        verifiedAt: '2026-12-04T05:00:05Z',
        verifiedToken: 'sotp_verified_abc',
      },
    });
    vi.mocked(ApiService.signCryptoReceipt).mockResolvedValue({
      success: true,
      data: {
        log: {
          id: 'log-2',
          userId: 'mgr-1',
          entityType: 'RECEIPT_PDF',
          entityId: 'TX-SENHONG-DEMO-001',
          title: 'Biên lai điện tử GD-DEMO-001',
          payloadSha256: 'deadbeefsha256',
          signatureBase64: 'sig-receipt-2',
          publicKeyBase64: 'pk-b64-001',
          certificateSerial: 'SHB-PKI-9988',
          amountVnd: 5000000,
          algorithm: 'Ed25519-SHA256',
          status: 'SIGNED',
          signedAt: '2026-12-04T05:01:00Z',
        },
        pdfSizeBytes: 2048,
        pdfBase64: 'JVBERi0xLjQK',
      },
    });

    render(<CryptoSigningManagement currentStaff={staffManager} />);
    await waitFor(() => expect(screen.getByText('SHB-PKI-9988')).toBeInTheDocument());

    // 1. Generate & verify Smart OTP
    await user.click(screen.getByRole('button', { name: /Sinh mã Smart OTP/i }));
    await waitFor(() => expect(screen.getByText('654321')).toBeInTheDocument());

    await user.click(screen.getByRole('button', { name: /Kiểm tra OTP/i }));
    await waitFor(() => expect(screen.getByText(/sotp_verified_abc/)).toBeInTheDocument());

    // 2. Switch to Biên lai PDF tab and sign receipt
    await user.click(screen.getByRole('tab', { name: /Biên lai PDF/i }));
    await user.click(screen.getByRole('button', { name: /Ký số Biên lai/i }));
    await waitFor(() =>
      expect(ApiService.signCryptoReceipt).toHaveBeenCalledWith(
        staffManager,
        'TX-SENHONG-DEMO-001',
        expect.objectContaining({ transactionCode: 'GD-DEMO-001', amountVnd: 5000000 })
      )
    );
    await waitFor(() => expect(screen.getByText(/SHA-256: deadbeefsha256/)).toBeInTheDocument());
  });

  it('ChatbotManagement hiển thị RAG health, gửi chat và kiểm soát quyền ingest KB', async () => {
    vi.mocked(ApiService.fetchChatbotHealth).mockResolvedValue({
      status: 'UP',
      vector_db_ready: true,
      embedding_model: 'intfloat/multilingual-e5-small',
      llm_configured: true,
      total_vectors: 845,
      configured_keys_count: 2,
    });
    vi.mocked(ApiService.sendChatbotQuery).mockResolvedValue({
      success: true,
      data: {
        answer: 'Hạn mức QĐ 2345 là từ 10.000.000 VND trở lên.',
        sources: ['chinh-sach-chuyen-tien.md'],
        quick_replies: ['Phí chuyển tiền P2P?'],
        latency_ms: 142,
        confidence_score: 0.96,
        grounding_warnings: [],
        reasoning_steps: ['Tra cứu pgvector về QĐ 2345'],
      },
    });
    vi.mocked(ApiService.triggerChatbotIngest).mockResolvedValue({
      success: true,
      data: {
        status: 'SUCCESS',
        documents_indexed: 12,
        chunks_created: 850,
        details: [],
      },
    });

    const { unmount } = render(<ChatbotManagement currentStaff={staffManager} />);
    await waitFor(() => expect(screen.getByText('845')).toBeInTheDocument());

    fireEvent.change(screen.getByLabelText('Câu hỏi kiểm thử AI Chatbot'), {
      target: { value: 'Hạn mức sinh trắc học?' },
    });
    fireEvent.click(screen.getByRole('button', { name: /^Gửi$/i }));

    await waitFor(() =>
      expect(screen.getByText('Hạn mức QĐ 2345 là từ 10.000.000 VND trở lên.')).toBeInTheDocument()
    );
    expect(screen.getByText('chinh-sach-chuyen-tien.md')).toBeInTheDocument();

    fireEvent.click(screen.getByRole('button', { name: /^Nạp tăng dần KB$/i }));
    await waitFor(() => expect(ApiService.triggerChatbotIngest).toHaveBeenCalledWith(staffManager, false));
    unmount();

    // Verify TELLER does not get ingest button
    render(<ChatbotManagement currentStaff={staffTeller} />);
    await waitFor(() => expect(screen.getByText(/Quyền Giao dịch viên/)).toBeInTheDocument());
    expect(screen.queryByRole('button', { name: /Nạp tăng dần KB/i })).toBeNull();
  });

  it('KycManagement hiển thị sức khỏe engine AI eKYC & metrics SLA', async () => {
    vi.mocked(ApiService.fetchKycApplications).mockResolvedValue([]);
    vi.mocked(ApiService.fetchEkycAiHealth).mockResolvedValue({
      service: 'ekyc-service',
      status: 'UP',
      redisBacked: true,
      aiStatus: 'SERVING',
      provider: 'CUDAExecutionProvider',
      loadedModels: ['ArcFace-ResNet50', 'MiniFASNetV2'],
      faceMatchThreshold: 0.68,
      sessionTtlSeconds: 600,
    });
    vi.mocked(ApiService.fetchEkycAiMetrics).mockResolvedValue({
      service: 'ekyc-service',
      windowSize: 42,
      uptimeSeconds: 1234,
      decisions: { approved: 35, manualReview: 5, rejected: 2, autoApproved: 30 },
      latencyMs: { p50: 180, p95: 420, max: 710, slaTargetMs: 1500, slaBreaches: 0 },
      errorCodes: {},
    });

    render(<KycManagement currentStaff={staffManager} />);
    await waitFor(() => expect(screen.getByText(/AI: SERVING/)).toBeInTheDocument());
    expect(screen.getByText('CUDAExecutionProvider')).toBeInTheDocument();
    expect(screen.getByText('ArcFace-ResNet50')).toBeInTheDocument();
    expect(screen.getByText(/180 \/ 420 \/ 710 ms/)).toBeInTheDocument();
  });

  it('TransferForm chuyển sang tab Chi theo lô và gọi /api/v1/payments/transfer/batch', async () => {
    const user = userEvent.setup();
    const onBatchSuccess = vi.fn();

    vi.mocked(ApiService.executeBatchTransfer).mockResolvedValue({
      success: true,
      data: {
        batchId: 'BATCH_A1B2C3D4',
        batchName: 'Chi lương tháng 12',
        totalCount: 2,
        successCount: 2,
        failedCount: 0,
        totalAmount: 5500000,
        successAmount: 5500000,
        items: [
          {
            accountNumber: '0901234567',
            recipientName: 'Alice Nguyen',
            amount: 2500000,
            status: 'SUCCESS',
            transactionId: 'tx-b-1',
          },
          {
            accountNumber: '0987654322',
            recipientName: 'Bui Van Di',
            amount: 3000000,
            status: 'SUCCESS',
            transactionId: 'tx-b-2',
          },
        ],
      },
    });

    render(
      <TransferForm
        onTransfer={vi.fn()}
        accounts={sampleAccounts}
        currentStaff={staffTeller}
        onBatchSuccess={onBatchSuccess}
      />
    );

    await user.click(screen.getByRole('tab', { name: /Chi theo lô/i }));
    await waitFor(() => expect(screen.getByLabelText('Tên đợt chi / Diễn giải lô')).toBeInTheDocument());

    await user.click(screen.getByRole('button', { name: /Nhập nhanh CSV/i }));
    await user.click(screen.getByRole('button', { name: /Áp dụng vào danh sách/i }));

    await user.click(screen.getByRole('button', { name: /Thực thi chi theo lô/i }));
    await waitFor(() =>
      expect(ApiService.executeBatchTransfer).toHaveBeenCalledWith(
        staffTeller,
        expect.objectContaining({
          sourceWalletId: 'user-sender-1',
          sourcePhone: '0909876543',
          items: [
            expect.objectContaining({ accountNumber: '0901234567', amount: 2500000 }),
            expect.objectContaining({ accountNumber: '0987654322', amount: 3000000 }),
          ],
        })
      )
    );
    await waitFor(() => expect(screen.getByText('BATCH_A1B2C3D4')).toBeInTheDocument());
    expect(screen.getByText('tx-b-1')).toBeInTheDocument();
    expect(onBatchSuccess).toHaveBeenCalledTimes(1);
  });
});
