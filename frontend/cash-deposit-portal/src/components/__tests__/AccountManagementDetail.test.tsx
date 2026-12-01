import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest';
import { render, screen, fireEvent, waitFor, cleanup } from '@testing-library/react';
import { AccountManagement } from '../AccountManagement';
import { ApiService } from '../../api';
import type { LoggedInStaff, AdminAccount } from '../../types';

vi.mock('../../api', () => ({
  ApiService: {
    fetchAdminAccounts: vi.fn(),
    fetchCustomerDetail: vi.fn(),
    fetchCustomerEkycStatus: vi.fn(),
    fetchKycImage: vi.fn(),
    createCustomerAccount: vi.fn(),
    updateWalletStatus: vi.fn(),
    setOverdraftLimit: vi.fn(),
    deleteCustomerAccount: vi.fn(),
  },
}));

const mockStaffTeller: LoggedInStaff = {
  id: 'staff-teller-1',
  username: 'teller01',
  fullName: 'Nguyen Van Teller',
  role: 'TELLER',
  branchId: 'BR_Q1',
  branchName: 'Chi nhánh Quận 1 (TP.HCM)',
  token: 'fake-teller-token',
};

const mockStaffManager: LoggedInStaff = {
  id: 'staff-mgr-1',
  username: 'mgr01',
  fullName: 'Tran Thi Manager',
  role: 'MANAGER',
  branchId: 'BR_Q1',
  branchName: 'Chi nhánh Quận 1 (TP.HCM)',
  token: 'fake-manager-token',
};

const mockAccounts: AdminAccount[] = [
  {
    id: 'acc-001',
    walletId: 'wallet-001',
    accountNumber: '1234567890',
    userId: 'user-001',
    customerName: 'Nguyen Van A',
    phoneNumber: '0901234567',
    citizenId: '079099000123',
    balance: 10000000,
    status: 'ACTIVE',
    kycTier: 'VERIFIED_BIOMETRIC',
    overdraftLimit: 5000000,
    currency: 'VND',
    createdAt: '2026-01-15T08:00:00Z',
    updatedAt: '2026-11-27T14:30:00Z',
    branchName: 'Chi nhánh Quận 1',
  },
  {
    id: 'acc-002',
    walletId: 'wallet-002',
    accountNumber: '1234567891',
    userId: 'user-002',
    customerName: 'Tran Thi B',
    phoneNumber: '0912345678',
    citizenId: '079099000456',
    balance: 25000000,
    status: 'BLOCKED',
    kycTier: 'VERIFIED',
    overdraftLimit: 0,
    currency: 'VND',
    createdAt: '2026-02-20T10:30:00Z',
    updatedAt: '2026-11-27T14:30:00Z',
    branchName: 'Chi nhánh Quận 1',
  },
];

const mockCustomerDetail = {
  userId: 'user-001',
  phoneNumber: '0901234567',
  fullName: 'Nguyen Van A',
  email: 'nguyenvana@example.com',
  role: 'ROLE_USER',
  status: 'ACTIVE',
  kycTier: 'VERIFIED_BIOMETRIC',
  dateOfBirth: '1985-05-20',
  address: '123 Nguyen Hue, Q1, TP.HCM',
  gender: 'Nam',
  identityCardNumber: '079099000123',
  identityCardIssuedDate: '2015-05-20',
  identityCardIssuedPlace: 'Cuc CSQL Danh Sach Dan Thuong TP.HCM',
  walletId: 'wallet-001',
  accountNumber: '1234567890',
  balance: 10000000,
  overdraftLimit: 5000000,
  branchName: 'Chi nhánh Quận 1',
  createdAt: '2026-01-15T08:00:00Z',
  updatedAt: '2026-11-27T14:30:00Z',
};

describe('AccountManagement — Tính năng Xem chi tiết khách hàng', () => {
  afterEach(() => {
    cleanup();
  });

  it('hiển thị nút "Xem chi tiết" trên mỗi dòng khách hàng', async () => {
    (ApiService.fetchAdminAccounts as any).mockResolvedValue(mockAccounts);
    render(<AccountManagement staff={mockStaffTeller} />);
    await waitFor(() => {
      const buttons = screen.getAllByRole('button', { name: /Xem chi tiết/i });
      expect(buttons.length).toBeGreaterThanOrEqual(mockAccounts.length);
    });
  });

  it('mở modal chi tiết khi nhấn nút "Xem chi tiết" (TELLER)', async () => {
    (ApiService.fetchAdminAccounts as any).mockResolvedValue(mockAccounts);
    (ApiService.fetchCustomerDetail as any).mockResolvedValue({
      success: true,
      data: mockCustomerDetail,
    });

    render(<AccountManagement staff={mockStaffTeller} />);
    await waitFor(() => {
      const buttons = screen.getAllByRole('button', { name: /Xem chi tiết/i });
      expect(buttons.length).toBeGreaterThanOrEqual(mockAccounts.length);
    });
    const btn = screen.getAllByRole('button', { name: /Xem chi tiết/i })[0];
    fireEvent.click(btn);

    await waitFor(() => {
      expect(screen.getByText(/Chi Tiết Khách Hàng/i)).toBeInTheDocument();
    });
  });

  it('hiển thị đầy đủ thông tin khách hàng trong modal', async () => {
    (ApiService.fetchAdminAccounts as any).mockResolvedValue(mockAccounts);
    (ApiService.fetchCustomerDetail as any).mockResolvedValue({
      success: true,
      data: mockCustomerDetail,
    });

    render(<AccountManagement staff={mockStaffTeller} />);
    await waitFor(() => {
      const buttons = screen.getAllByRole('button', { name: /Xem chi tiết/i });
      expect(buttons.length).toBeGreaterThanOrEqual(mockAccounts.length);
    });
    
    // Kiểm tra modal mở ra
    const btn = screen.getAllByRole('button', { name: /Xem chi tiết/i })[0];
    expect(btn).toBeInTheDocument();
    fireEvent.click(btn);
    
    // Đợi một chút để React render
    await new Promise(resolve => setTimeout(resolve, 100));
    
    // Kiểm tra modal header
    const modalHeader = screen.getByText(/Chi Tiết Khách Hàng/i);
    expect(modalHeader).toBeInTheDocument();
    
    // Kiểm tra nội dung khách hàng (có thể xuất hiện cả trong bảng và modal)
    const nameEls = screen.getAllByText('Nguyen Van A');
    expect(nameEls.length).toBeGreaterThanOrEqual(1);
    expect(screen.getAllByText('0901234567').length).toBeGreaterThanOrEqual(1);
    expect(screen.getAllByText('1985-05-20').length).toBeGreaterThanOrEqual(1);
    expect(screen.getAllByText('123 Nguyen Hue, Q1, TP.HCM').length).toBeGreaterThanOrEqual(1);
    expect(screen.getAllByText('wallet-001').length).toBeGreaterThanOrEqual(1);
    expect(screen.getAllByText('10.000.000 VND').length).toBeGreaterThanOrEqual(1);
    expect(screen.getAllByText('HOẠT ĐỘNG').length).toBeGreaterThanOrEqual(1);
  });

  it('mask CCCD cho vai trò TELLER', async () => {
    (ApiService.fetchAdminAccounts as any).mockResolvedValue(mockAccounts);
    (ApiService.fetchCustomerDetail as any).mockResolvedValue({
      success: true,
      data: { ...mockCustomerDetail, identityCardNumber: '****0123' },
    });

    render(<AccountManagement staff={mockStaffTeller} />);
    await waitFor(() => {
      const buttons = screen.getAllByRole('button', { name: /Xem chi tiết/i });
      expect(buttons.length).toBeGreaterThanOrEqual(mockAccounts.length);
    });
    fireEvent.click(screen.getAllByRole('button', { name: /Xem chi tiết/i })[0]);

    await waitFor(() => {
      expect(screen.getByText(/Chi Tiết Khách Hàng/i)).toBeInTheDocument();
    });

    // TELLER thấy CCCD đã mask
    expect(screen.getByText('****0123')).toBeInTheDocument();
    // TELLER không thấy email
    expect(screen.queryByText('nguyenvana@example.com')).not.toBeInTheDocument();
    expect(screen.getByText('< không được phép xem >')).toBeInTheDocument();
  });

  it('hiển thị CCCD đầy đủ cho vai trò MANAGER', async () => {
    (ApiService.fetchAdminAccounts as any).mockResolvedValue(mockAccounts);
    (ApiService.fetchCustomerDetail as any).mockResolvedValue({
      success: true,
      data: { ...mockCustomerDetail, identityCardNumber: '079099000123' },
    });

    render(<AccountManagement staff={mockStaffManager} />);
    await waitFor(() => {
      const buttons = screen.getAllByRole('button', { name: /Xem chi tiết/i });
      expect(buttons.length).toBeGreaterThanOrEqual(mockAccounts.length);
    });
    fireEvent.click(screen.getAllByRole('button', { name: /Xem chi tiết/i })[0]);

    await waitFor(() => {
      expect(screen.getByText(/Chi Tiết Khách Hàng/i)).toBeInTheDocument();
    });

    // MANAGER thấy CCCD đầy đủ
    expect(screen.getByText('079099000123')).toBeInTheDocument();
    // MANAGER thấy email
    expect(screen.getByText('nguyenvana@example.com')).toBeInTheDocument();
  });

  it('hiển thị lỗi khi API lấy chi tiết khách hàng thất bại', async () => {
    (ApiService.fetchAdminAccounts as any).mockResolvedValue(mockAccounts);
    (ApiService.fetchCustomerDetail as any).mockResolvedValue({
      success: false,
      message: 'Bạn không có quyền xem chi tiết khách hàng này',
    });

    render(<AccountManagement staff={mockStaffTeller} />);
    await waitFor(() => {
      const buttons = screen.getAllByRole('button', { name: /Xem chi tiết/i });
      expect(buttons.length).toBeGreaterThanOrEqual(mockAccounts.length);
    });
    fireEvent.click(screen.getAllByRole('button', { name: /Xem chi tiết/i })[0]);

    await waitFor(() => {
      expect(screen.getByText(/Bạn không có quyền xem chi tiết khách hàng này/i)).toBeInTheDocument();
    });
  });

  it('không hiển thị nút "Xem chi tiết" khi danh sách trống', () => {
    (ApiService.fetchAdminAccounts as any).mockResolvedValueOnce([]);

    render(<AccountManagement staff={mockStaffTeller} />);
    expect(screen.getByText(/Không tìm thấy tài khoản nào phù hợp/i)).toBeInTheDocument();
  });

  it('đóng modal khi nhấn nút Đóng', async () => {
    (ApiService.fetchAdminAccounts as any).mockResolvedValue(mockAccounts);
    (ApiService.fetchCustomerDetail as any).mockResolvedValue({
      success: true,
      data: mockCustomerDetail,
    });

    render(<AccountManagement staff={mockStaffTeller} />);
    await waitFor(() => {
      const buttons = screen.getAllByRole('button', { name: /Xem chi tiết/i });
      expect(buttons.length).toBeGreaterThanOrEqual(mockAccounts.length);
    });
    fireEvent.click(screen.getAllByRole('button', { name: /Xem chi tiết/i })[0]);

    await waitFor(() => {
      expect(screen.getByText(/Chi Tiết Khách Hàng/i)).toBeInTheDocument();
    });

    const closeBtn = screen.getByRole('button', { name: /Đóng/i });
    fireEvent.click(closeBtn);

    await waitFor(() => {
      expect(screen.queryByText(/Chi Tiết Khách Hàng/i)).not.toBeInTheDocument();
    });
  });

  it('hiển thị thông tin eKYC và 4 ảnh CCCD trong modal khi có hồ sơ', async () => {
    (ApiService.fetchAdminAccounts as any).mockResolvedValue(mockAccounts);
    (ApiService.fetchCustomerDetail as any).mockResolvedValue({
      success: true,
      data: mockCustomerDetail,
    });
    (ApiService.fetchCustomerEkycStatus as any).mockResolvedValue({
      id: 'ekyc-1',
      userId: 'user-001',
      documentType: 'CHIP_ID_CARD',
      documentNumber: '079099000123',
      verificationStatus: 'APPROVED',
      decision: 'APPROVED',
      livenessScore: 0.99,
      faceSimilarity: 0.72,
      ocrExtractedData: { source: 'NFC_CHIP', chipAuthMethod: 'BAC (MRZ)' },
      createdAt: '2026-11-28T10:00:00Z',
    });
    (ApiService.fetchKycImage as any).mockResolvedValue('blob:mock-image-url');

    render(<AccountManagement staff={mockStaffManager} />);
    await waitFor(() => {
      expect(screen.getAllByRole('button', { name: /Xem chi tiết/i }).length).toBeGreaterThanOrEqual(1);
    });
    fireEvent.click(screen.getAllByRole('button', { name: /Xem chi tiết/i })[0]);

    await waitFor(() => {
      expect(screen.getByText(/Liveness 99.0% • Khớp 72.0%/i)).toBeInTheDocument();
      expect(screen.getByAltText('Mặt Trước CCCD')).toBeInTheDocument();
      expect(screen.getByAltText('Mặt Sau CCCD')).toBeInTheDocument();
      expect(screen.getByAltText('Chân Dung Selfie')).toBeInTheDocument();
      expect(screen.getByAltText('Ảnh Chip (DG2)')).toBeInTheDocument();
    });
  });

  it('mở modal tạo tài khoản khách hàng và gọi createCustomerAccount', async () => {
    (ApiService.fetchAdminAccounts as any).mockResolvedValue(mockAccounts);
    (ApiService.createCustomerAccount as any).mockResolvedValue({
      success: true,
      data: {
        userId: 'new-user-1',
        fullName: 'Le Thi Moi',
        phoneNumber: '0909998887',
      },
    });

    render(<AccountManagement staff={mockStaffTeller} />);
    await waitFor(() => {
      expect(screen.getByRole('button', { name: /Tạo tài khoản/i })).toBeInTheDocument();
    });
    fireEvent.click(screen.getByRole('button', { name: /Tạo tài khoản/i }));

    expect(screen.getByText(/Tạo Tài Khoản Khách Hàng Mới/i)).toBeInTheDocument();

    fireEvent.change(screen.getByPlaceholderText(/VD: Nguyễn Văn An/i), { target: { value: 'Le Thi Moi' } });
    fireEvent.change(screen.getByPlaceholderText(/VD: 0901234568/i), { target: { value: '0909998887' } });
    fireEvent.change(screen.getByPlaceholderText(/khachhang@gmail.com/i), { target: { value: 'lethimoi@gmail.com' } });

    fireEvent.click(screen.getByRole('button', { name: /Tạo Tài Khoản & Ví/i }));

    await waitFor(() => {
      expect(ApiService.createCustomerAccount).toHaveBeenCalledTimes(1);
      expect(screen.getByText(/Tạo tài khoản & ví khách hàng thành công/i)).toBeInTheDocument();
    });
  });
});
