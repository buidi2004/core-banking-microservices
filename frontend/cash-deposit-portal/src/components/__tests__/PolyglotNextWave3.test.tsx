import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest';
import { render, screen, fireEvent, waitFor, cleanup, act } from '@testing-library/react';
import { SupportDeskManagement } from '../SupportDeskManagement';
import { SavingsManagement } from '../SavingsManagement';
import { LedgerAuditLogManagement } from '../LedgerAuditLogManagement';
import { ApiService } from '../../api';
import type { LoggedInStaff } from '../../types';

let realtimeCallback: ((payload: any) => void) | null = null;

vi.mock('../../realtime', () => ({
  realtimeNotificationManager: {
    subscribe: vi.fn((cb: (payload: any) => void) => {
      realtimeCallback = cb;
      return () => {
        realtimeCallback = null;
      };
    }),
  },
}));

vi.mock('../../api', () => ({
  ApiService: {
    fetchSupportTickets: vi.fn(),
    fetchTicketDetail: vi.fn(),
    fetchLiveChatPresence: vi.fn(),
    assignSupportAgent: vi.fn(),
    sendTicketReply: vi.fn(),
    resolveSupportTicket: vi.fn(),
    fetchAdminSavings: vi.fn(),
    accrueDailySavings: vi.fn(),
    fetchLedgerAuditLogs: vi.fn(),
    verifyCryptoSignature: vi.fn(),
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

describe('Polyglot Wave 4 (Elixir Realtime Chat + Kotlin Savings + Rust Crypto)', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    realtimeCallback = null;
  });

  afterEach(() => {
    cleanup();
  });

  it('SupportDeskManagement hiển thị online presence, nhận Live Chat realtime STOMP và tiếp nhận CSKH', async () => {
    vi.mocked(ApiService.fetchSupportTickets).mockResolvedValue([
      {
        id: 'tkt-live-1',
        userId: 'user-mobile-1',
        subject: 'Cần hỗ trợ mở khóa thẻ',
        description: 'Handover from AI',
        category: 'LIVE_CHAT',
        status: 'OPEN',
        priority: 'HIGH',
        createdAt: '2026-12-04T09:00:00Z',
        updatedAt: '2026-12-04T09:00:00Z',
      },
    ]);
    vi.mocked(ApiService.fetchLiveChatPresence).mockResolvedValue({ onlineCount: 7, users: [] });
    vi.mocked(ApiService.fetchTicketDetail)
      .mockResolvedValueOnce({
        ticket: {
          id: 'tkt-live-1',
          userId: 'user-mobile-1',
          subject: 'Cần hỗ trợ mở khóa thẻ',
          description: 'Handover from AI',
          category: 'LIVE_CHAT',
          status: 'OPEN',
          priority: 'HIGH',
          createdAt: '2026-12-04T09:00:00Z',
          updatedAt: '2026-12-04T09:00:00Z',
        },
        messages: [
          {
            id: 'msg-1',
            ticketId: 'tkt-live-1',
            senderId: 'user-mobile-1',
            senderType: 'USER',
            content: 'Em cần gặp chuyên viên CSKH',
            sentAt: '2026-12-04T09:00:05Z',
          },
          {
            id: 'msg-1b',
            ticketId: 'tkt-live-1',
            senderId: 'senhong-ai',
            senderType: 'AI_BOT',
            content: 'Em đã ghi nhận yêu cầu và đang nối máy với CSKH.',
            sentAt: '2026-12-04T09:00:06Z',
          },
        ],
      })
      .mockResolvedValue({
        ticket: {
          id: 'tkt-live-1',
          userId: 'user-mobile-1',
          subject: 'Cần hỗ trợ mở khóa thẻ',
          description: 'Handover from AI',
          category: 'LIVE_CHAT',
          status: 'IN_PROGRESS',
          priority: 'HIGH',
          createdAt: '2026-12-04T09:00:00Z',
          updatedAt: '2026-12-04T09:01:00Z',
        },
        messages: [
          {
            id: 'msg-1',
            ticketId: 'tkt-live-1',
            senderId: 'user-mobile-1',
            senderType: 'USER',
            content: 'Em cần gặp chuyên viên CSKH',
            sentAt: '2026-12-04T09:00:05Z',
          },
          {
            id: 'msg-1b',
            ticketId: 'tkt-live-1',
            senderId: 'senhong-ai',
            senderType: 'AI_BOT',
            content: 'Em đã ghi nhận yêu cầu và đang nối máy với CSKH.',
            sentAt: '2026-12-04T09:00:06Z',
          },
          {
            id: 'msg-2',
            ticketId: 'tkt-live-1',
            senderId: 'user-mobile-1',
            senderType: 'USER',
            content: 'Khách vừa nhắn thêm realtime qua Elixir!',
            sentAt: '2026-12-04T09:01:00Z',
          },
        ],
      });
    vi.mocked(ApiService.assignSupportAgent).mockResolvedValue({ success: true, message: 'Đã tiếp nhận phiên CSKH' });

    render(<SupportDeskManagement currentStaff={staffManager} />);
    await waitFor(() => expect(screen.getByText('7 trực tuyến')).toBeInTheDocument());
    await waitFor(() => expect(screen.getByText('Em cần gặp chuyên viên CSKH')).toBeInTheDocument());
    expect(screen.getByText(/Trợ lý AI Sen Hồng/)).toBeInTheDocument();

    // Push incoming Elixir STOMP message
    await act(async () => {
      realtimeCallback?.({ type: 'LIVE_CHAT_MESSAGE', ticketId: 'tkt-live-1', body: 'Khách vừa nhắn thêm realtime qua Elixir!' });
    });
    await waitFor(() => expect(screen.getByText('Khách vừa nhắn thêm realtime qua Elixir!')).toBeInTheDocument());

    fireEvent.click(screen.getByText('Tiếp nhận CSKH'));
    await waitFor(() => expect(ApiService.assignSupportAgent).toHaveBeenCalledWith(staffManager, 'tkt-live-1'));
  });

  it('SavingsManagement tải danh mục từ savings-wealth-service và cho Manager chạy Dự thu lãi EOD', async () => {
    vi.mocked(ApiService.fetchAdminSavings).mockResolvedValue([
      {
        id: 'sav-1',
        userId: 'user-1',
        walletId: 'wal-1',
        accountNumber: '8866001122',
        productType: 'TERM_DEPOSIT',
        productName: 'Tiết kiệm Phát Lộc 6T',
        principal: 50000000,
        interestRate: 5.5,
        termMonths: 6,
        expectedInterest: 1375000,
        accruedInterest: 7534,
        rolloverType: 'AUTO_ROLLOVER_ALL',
        status: 'ACTIVE',
        startDate: '2026-11-01',
        maturityDate: '2027-05-01',
      },
    ]);
    vi.mocked(ApiService.accrueDailySavings).mockResolvedValue({
      success: true,
      data: { processedAccounts: 1, totalDailyAccrualVnd: 7534 },
    });

    render(<SavingsManagement currentStaff={staffManager} />);
    await waitFor(() => expect(screen.getByText('8866001122')).toBeInTheDocument());

    fireEvent.click(screen.getByText('Dự thu lãi EOD'));
    await waitFor(() => expect(ApiService.accrueDailySavings).toHaveBeenCalledWith(staffManager));
    await waitFor(() => expect(screen.getByText(/Đã chạy dự thu lãi ngày EOD cho 1 sổ tiết kiệm/)).toBeInTheDocument());
  });

  it('LedgerAuditLogManagement xác thực chữ ký số PKI Ed25519 qua crypto-signing-otp-service', async () => {
    vi.mocked(ApiService.fetchLedgerAuditLogs).mockResolvedValue([]);
    vi.mocked(ApiService.verifyCryptoSignature).mockResolvedValue({
      success: true,
      valid: true,
      message: 'Chữ ký số PKI hợp lệ',
    });

    render(<LedgerAuditLogManagement currentStaff={staffManager} />);
    await waitFor(() => expect(screen.getByPlaceholderText('Chuỗi dữ liệu gốc (canonical payload)')).toBeInTheDocument());

    fireEvent.change(screen.getByPlaceholderText('Chuỗi dữ liệu gốc (canonical payload)'), {
      target: { value: 'SHB_RECEIPT_V1|tx-1|100000' },
    });
    fireEvent.change(screen.getByPlaceholderText('Chữ ký Ed25519 (Base64)'), {
      target: { value: 'sig-base64-abc' },
    });
    fireEvent.change(screen.getByPlaceholderText('Public Key (Base64)'), {
      target: { value: 'pk-base64-xyz' },
    });
    fireEvent.click(screen.getByText('Xác thực PKI'));

    await waitFor(() =>
      expect(ApiService.verifyCryptoSignature).toHaveBeenCalledWith(staffManager, {
        payloadText: 'SHB_RECEIPT_V1|tx-1|100000',
        signatureBase64: 'sig-base64-abc',
        publicKeyBase64: 'pk-base64-xyz',
      })
    );
    await waitFor(() => expect(screen.getByText(/HỢP LỆ: Chữ ký số PKI hợp lệ/)).toBeInTheDocument());
  });

  it('SupportDeskManagement hiển thị thông báo lỗi rõ ràng khi tiếp nhận CSKH thất bại', async () => {
    vi.mocked(ApiService.fetchSupportTickets).mockResolvedValue([
      {
        id: 'tkt-err-1',
        userId: 'user-mobile-2',
        subject: 'Kiểm tra giao dịch QR',
        description: 'Handover',
        category: 'LIVE_CHAT',
        status: 'OPEN',
        priority: 'NORMAL',
        createdAt: '2026-12-04T09:10:00Z',
        updatedAt: '2026-12-04T09:10:00Z',
      },
    ]);
    vi.mocked(ApiService.fetchLiveChatPresence).mockResolvedValue({ onlineCount: 3, users: [] });
    vi.mocked(ApiService.fetchTicketDetail).mockResolvedValue({
      ticket: {
        id: 'tkt-err-1',
        userId: 'user-mobile-2',
        subject: 'Kiểm tra giao dịch QR',
        description: 'Handover',
        category: 'LIVE_CHAT',
        status: 'OPEN',
        priority: 'NORMAL',
        createdAt: '2026-12-04T09:10:00Z',
        updatedAt: '2026-12-04T09:10:00Z',
      },
      messages: [],
    });
    vi.mocked(ApiService.assignSupportAgent).mockResolvedValue({
      success: false,
      message: 'Ticket đã được chuyên viên khác tiếp nhận',
    });

    render(<SupportDeskManagement currentStaff={staffManager} />);
    await waitFor(() => expect(screen.getByText('Tiếp nhận CSKH')).toBeInTheDocument());
    fireEvent.click(screen.getByText('Tiếp nhận CSKH'));

    await waitFor(() =>
      expect(screen.getByText('Ticket đã được chuyên viên khác tiếp nhận')).toBeInTheDocument()
    );
  });
});
