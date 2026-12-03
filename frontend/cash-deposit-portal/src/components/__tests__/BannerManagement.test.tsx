import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest';
import { render, screen, fireEvent, waitFor, cleanup } from '@testing-library/react';
import { BannerManagement } from '../BannerManagement';
import { ApiService } from '../../api';
import type { LoggedInStaff, PromoBannerCampaign } from '../../types';

vi.mock('../../api', () => ({
  ApiService: {
    fetchAdminBanners: vi.fn(),
    fetchBannerPresets: vi.fn(),
    createAdminBanner: vi.fn(),
    updateAdminBanner: vi.fn(),
    toggleAdminBannerStatus: vi.fn(),
    reorderAdminBanners: vi.fn(),
    deleteAdminBanner: vi.fn(),
    restoreAdminBanner: vi.fn(),
    uploadBannerMedia: vi.fn(),
  },
}));

const staffManager: LoggedInStaff = {
  id: 'mgr-1',
  username: 'manager1',
  fullName: 'Manager Lê Hoàng C',
  role: 'MANAGER',
  branchId: 'BR_Q1',
  branchName: 'CN Q1',
  token: 'jwt-mgr-token',
};

const staffTeller: LoggedInStaff = {
  id: 'tel-1',
  username: 'teller1',
  fullName: 'Teller Nguyễn Văn A',
  role: 'TELLER',
  branchId: 'BR_Q1',
  branchName: 'CN Q1',
  token: 'jwt-tel-token',
};

const sampleBanners: PromoBannerCampaign[] = [
  {
    id: 'b-1',
    name: 'Giới Thiệu Bạn Bè — Nhận 100K',
    description: 'Mời bạn bè mở ví nhận 100K',
    type: 'REFERRAL',
    category: 'referral',
    placement: 'ALL',
    displayOrder: 1,
    badgeText: 'MỜI BẠN NHẬN QUÀ',
    highlightText: 'TỪ SEN HỒNG BANK',
    buttonText: 'Mời bạn bè',
    targetRoute: '/referral',
    imageUrl: 'assets/images/banners/vietnam_halong_bay.jpg',
    targetAmount: 1,
    rewardAmount: 100000,
    maxRewardPerUser: 100000,
    totalRewardBudget: 100000000,
    rewardClaimed: 0,
    participantLimit: 5,
    participantsCount: 12,
    startDate: '2026-01-01T00:00:00Z',
    endDate: '2028-12-31T23:59:59Z',
    active: true,
    deleted: false,
  },
  {
    id: 'b-2',
    name: 'Gửi Tiết Kiệm Nhận Thưởng',
    description: 'Mở sổ tiết kiệm nhận 200K',
    type: 'SAVINGS',
    category: 'savings',
    placement: 'HOME_CAROUSEL',
    displayOrder: 2,
    badgeText: 'TIẾT KIỆM',
    highlightText: 'TỪ SEN HỒNG BANK',
    buttonText: 'Mở sổ ngay',
    targetRoute: '/savings',
    imageUrl: 'assets/images/banners/clean_stellar_banner.png',
    targetAmount: 1000000,
    rewardAmount: 200000,
    maxRewardPerUser: 200000,
    totalRewardBudget: 200000000,
    rewardClaimed: 0,
    participantLimit: 1,
    participantsCount: 4,
    startDate: '2026-01-01T00:00:00Z',
    endDate: '2028-12-31T23:59:59Z',
    active: false,
    deleted: false,
  },
];

describe('BannerManagement Web Portal CRUD', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    vi.mocked(ApiService.fetchAdminBanners).mockResolvedValue({
      success: true,
      data: sampleBanners,
    });
    vi.mocked(ApiService.fetchBannerPresets).mockResolvedValue({
      success: true,
      data: undefined,
    });
  });

  afterEach(() => {
    cleanup();
  });

  it('hiển thị danh sách banner và cho Manager tải ảnh banner mới không cần nhập chữ', async () => {
    vi.mocked(ApiService.uploadBannerMedia).mockResolvedValue({
      success: true,
      data: {
        id: 'media-1',
        url: '/promotions/media/11111111-1111-1111-1111-111111111111',
        fileName: 'tet-2027.png',
        contentType: 'image/png',
        byteSize: 1024,
        sha256: 'abc',
        createdAt: '2026-12-03T00:00:00Z',
      },
    });
    vi.mocked(ApiService.createAdminBanner).mockResolvedValue({
      success: true,
      data: { ...sampleBanners[0], id: 'b-3', name: 'Banner: tet-2027' },
    });

    render(<BannerManagement currentStaff={staffManager} />);
    await waitFor(() =>
      expect(screen.getByText('Giới Thiệu Bạn Bè — Nhận 100K')).toBeInTheDocument()
    );

    fireEvent.click(screen.getByRole('button', { name: /Thêm Banner Mới/i }));

    // Không còn ô nhập chữ banner hay thanh chỉnh lớp phủ mờ
    expect(screen.queryByLabelText(/Tiêu đề chính Banner/i)).not.toBeInTheDocument();
    expect(screen.queryByLabelText(/Độ phủ mờ nền/i)).not.toBeInTheDocument();

    const fileInput = screen.getByLabelText(/Tải lên ảnh banner/i);
    const pngFile = new File(['png-bytes'], 'tet-2027.png', { type: 'image/png' });
    fireEvent.change(fileInput, { target: { files: [pngFile] } });

    await waitFor(() =>
      expect(ApiService.uploadBannerMedia).toHaveBeenCalledWith(staffManager, pngFile)
    );

    fireEvent.change(screen.getByLabelText(/Đường dẫn route/i), {
      target: { value: '/referral' },
    });
    fireEvent.click(screen.getByRole('button', { name: /Tạo Banner$/i }));

    await waitFor(() =>
      expect(ApiService.createAdminBanner).toHaveBeenCalledWith(
        staffManager,
        expect.objectContaining({
          name: 'Banner: tet-2027',
          imageUrl: '/promotions/media/11111111-1111-1111-1111-111111111111',
          targetRoute: '/referral',
          overlayOpacity: 0,
        })
      )
    );
  });

  it('cho Manager bật/tắt, đổi thứ tự và xóa mềm banner', async () => {
    vi.mocked(ApiService.toggleAdminBannerStatus).mockResolvedValue({
      success: true,
      data: { ...sampleBanners[0], active: false },
    });
    vi.mocked(ApiService.reorderAdminBanners).mockResolvedValue({
      success: true,
      data: sampleBanners,
    });
    vi.mocked(ApiService.deleteAdminBanner).mockResolvedValue({
      success: true,
      data: { ...sampleBanners[0], deleted: true, active: false },
    });

    render(<BannerManagement currentStaff={staffManager} />);
    await waitFor(() =>
      expect(screen.getByText('Giới Thiệu Bạn Bè — Nhận 100K')).toBeInTheDocument()
    );

    fireEvent.click(screen.getByRole('button', { name: /Đẩy banner Giới Thiệu Bạn Bè — Nhận 100K xuống/i }));
    await waitFor(() =>
      expect(ApiService.reorderAdminBanners).toHaveBeenCalledWith(staffManager, [
        { id: 'b-2', displayOrder: 1 },
        { id: 'b-1', displayOrder: 2 },
      ])
    );

    fireEvent.click(screen.getByRole('button', { name: /Xóa banner Giới Thiệu Bạn Bè — Nhận 100K/i }));
    fireEvent.click(screen.getByRole('button', { name: /^Xóa Banner$/i }));
    await waitFor(() =>
      expect(ApiService.deleteAdminBanner).toHaveBeenCalledWith(staffManager, 'b-1')
    );
  });

  it('khóa thao tác Thêm/Sửa/Xóa khi đăng nhập bằng quyền TELLER', async () => {
    render(<BannerManagement currentStaff={staffTeller} />);
    await waitFor(() =>
      expect(screen.getByText('Giới Thiệu Bạn Bè — Nhận 100K')).toBeInTheDocument()
    );

    expect(screen.getByText(/chỉ có quyền xem/i)).toBeInTheDocument();
    expect(screen.getByRole('button', { name: /Thêm Banner Mới/i })).toBeDisabled();
    expect(screen.getByRole('button', { name: /Xóa banner Giới Thiệu Bạn Bè — Nhận 100K/i })).toBeDisabled();
  });
});
