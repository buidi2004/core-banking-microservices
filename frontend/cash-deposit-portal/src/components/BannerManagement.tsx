import React, { useCallback, useEffect, useMemo, useState } from 'react';
import {
  ArrowDown,
  ArrowUp,
  CheckCircle2,
  Eye,
  EyeOff,
  Image as ImageIcon,
  Megaphone,
  Pencil,
  Plus,
  RefreshCw,
  RotateCcw,
  Trash2,
  Upload,
  Users,
} from 'lucide-react';
import {
  BannerImagePreset,
  BannerPresetsResponse,
  BannerStatusFilter,
  LoggedInStaff,
  PromoBannerCampaign,
  PromoBannerPayload,
} from '../types';
import { ApiService } from '../api';
import { Alert, AlertDescription } from '@/components/ui/alert';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from '@/components/ui/dialog';
import { Input } from '@/components/ui/input';
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from '@/components/ui/select';
import { Skeleton } from '@/components/ui/skeleton';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from '@/components/ui/table';
import { Tabs, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { ConfirmDialog } from '@/components/shared/ConfirmDialog';
import { SectionCard } from '@/components/shared/SectionCard';
import { StatCard, StatCardTone } from '@/components/shared/StatCard';
import { StatusBadge } from '@/components/shared/StatusBadge';
import { EmptyState, ErrorAlert, Field, SearchInput, Spinner } from '@/components/shared/form';

interface BannerManagementProps {
  currentStaff: LoggedInStaff;
}

const DEFAULT_PRESETS: BannerPresetsResponse = {
  imagePresets: [
    { id: 'halong_bay', label: 'Vịnh Hạ Long (Giới thiệu / Du lịch)', mobileAssetPath: 'assets/images/banners/vietnam_halong_bay.jpg', webPreviewPath: '/banners/vietnam_halong_bay.jpg' },
    { id: 'clean_visa', label: 'Thẻ Visa & Nạp tiền', mobileAssetPath: 'assets/images/banners/clean_visa_banner.png', webPreviewPath: '/banners/clean_visa_banner.png' },
    { id: 'clean_stellar', label: 'Tiết kiệm & Thẻ Stellar', mobileAssetPath: 'assets/images/banners/clean_stellar_banner.png', webPreviewPath: '/banners/clean_stellar_banner.png' },
    { id: 'clean_jcb', label: 'Ưu đãi Hóa đơn & JCB', mobileAssetPath: 'assets/images/banners/clean_jcb_banner.png', webPreviewPath: '/banners/clean_jcb_banner.png' },
    { id: 'phu_quoc', label: 'Đảo Ngọc Phú Quốc (P2P)', mobileAssetPath: 'assets/images/banners/vietnam_phu_quoc.jpg', webPreviewPath: '/banners/vietnam_phu_quoc.jpg' },
    { id: 'trang_an', label: 'Non nước Tràng An', mobileAssetPath: 'assets/images/banners/vietnam_trang_an.jpg', webPreviewPath: '/banners/vietnam_trang_an.jpg' },
    { id: 'golden_bridge', label: 'Cầu Vàng Bà Nà Hills', mobileAssetPath: 'assets/images/banners/vietnam_danang_golden_bridge.jpg', webPreviewPath: '/banners/vietnam_danang_golden_bridge.jpg' },
    { id: 'clean_thailand', label: 'Du lịch Quốc tế', mobileAssetPath: 'assets/images/banners/clean_thailand_banner.png', webPreviewPath: '/banners/clean_thailand_banner.png' },
    { id: 'luxury_car', label: 'Vay mua xe / Trả góp', mobileAssetPath: 'assets/images/banners/banner_luxury_car.jpg', webPreviewPath: '/banners/banner_luxury_car.jpg' },
    { id: 'tropical_travel', label: 'Du lịch hè rực rỡ', mobileAssetPath: 'assets/images/banners/banner_tropical_travel.jpg', webPreviewPath: '/banners/banner_tropical_travel.jpg' },
    { id: 'smartphone_tech', label: 'Công nghệ & Ví số', mobileAssetPath: 'assets/images/banners/banner_smartphone_tech.jpg', webPreviewPath: '/banners/banner_smartphone_tech.jpg' },
    { id: 'highlands_drip', label: 'Ẩm thực & Cà phê', mobileAssetPath: 'assets/images/banners/highlands_drip.webp', webPreviewPath: '/banners/highlands_drip.webp' },
    { id: 'slanted_travel', label: 'Ảnh ghép chéo Du lịch hè', mobileAssetPath: 'assets/images/banners/slanted_travel_photo.jpg', webPreviewPath: '/banners/slanted_travel_photo.jpg' },
  ],
  routeOptions: [
    { route: '/referral', label: 'Giới thiệu bạn bè (/referral)' },
    { route: '/deposit', label: 'Nạp tiền vào ví (/deposit)' },
    { route: '/savings', label: 'Mở sổ tiết kiệm (/savings)' },
    { route: '/bills', label: 'Thanh toán hóa đơn (/bills)' },
    { route: '/transfer', label: 'Chuyển tiền P2P (/transfer)' },
    { route: '/promotions', label: 'Trung tâm Ưu đãi (/promotions)' },
    { route: '/cards', label: 'Quản lý thẻ (/cards)' },
    { route: '/bills/quick-loan', label: 'Vay nhanh (/bills/quick-loan)' },
    { route: '/imedia-flight', label: 'Đặt vé máy bay (/imedia-flight)' },
    { route: '/bills/lottery', label: 'Xổ số Vietlott (/bills/lottery)' },
    { route: '/scan-qr', label: 'Quét mã QR (/scan-qr)' },
    { route: '/all-services', label: 'Tất cả dịch vụ (/all-services)' },
  ],
  placementOptions: [
    { value: 'ALL', label: 'Tất cả vị trí (Trang chủ + Trung tâm Ưu đãi)' },
    { value: 'HOME_CAROUSEL', label: 'Carousel Banner Trang chủ' },
    { value: 'HOME_SLANTED', label: 'Banner Chéo thứ 2 Trang chủ' },
    { value: 'PROMO_HUB', label: 'Trung tâm Ưu đãi (Tab Ưu đãi)' },
  ],
  categoryOptions: [
    { value: 'referral', label: 'Giới thiệu bạn bè (referral)' },
    { value: 'deposit', label: 'Nạp tiền / Chào bạn mới (deposit)' },
    { value: 'savings', label: 'Tiết kiệm (savings)' },
    { value: 'bills', label: 'Hóa đơn & Tiện ích (bills)' },
    { value: 'p2p', label: 'Chuyển tiền P2P (p2p)' },
    { value: 'car', label: 'Vay mua xe / Trả góp (car)' },
    { value: 'travel', label: 'Du lịch & Vé máy bay (travel)' },
    { value: 'custom', label: 'Chiến dịch khác (custom)' },
  ],
};

function parseRulesJson(raw?: string | null): Record<string, any> {
  if (!raw) return {};
  try {
    const parsed = JSON.parse(raw);
    return parsed && typeof parsed === 'object' ? parsed : {};
  } catch {
    return {};
  }
}

function resolveWebPreviewImage(rawImageUrl: string | undefined, presets: BannerImagePreset[]): string {
  const value = (rawImageUrl || '').trim();
  if (!value) return '/banners/clean_visa_banner.png';
  const matchedPreset = presets.find((p) => p.mobileAssetPath === value);
  if (matchedPreset) return matchedPreset.webPreviewPath;
  if (value.startsWith('assets/images/banners/')) {
    return `/banners/${value.slice('assets/images/banners/'.length)}`;
  }
  if (value.startsWith('/promotions/media/')) {
    return `/api/v1${value}`;
  }
  return value;
}

function toLocalDateTimeInput(iso?: string): string {
  const date = iso ? new Date(iso) : new Date();
  if (Number.isNaN(date.getTime())) return '';
  const pad = (n: number) => String(n).padStart(2, '0');
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}T${pad(date.getHours())}:${pad(date.getMinutes())}`;
}

function computeBannerState(b: PromoBannerCampaign): { code: string; label: string } {
  if (b.deleted) return { code: 'DELETED', label: 'Đã xóa' };
  if (!b.active) return { code: 'INACTIVE', label: 'Tạm ẩn' };
  const now = Date.now();
  const start = b.startDate ? new Date(b.startDate).getTime() : 0;
  const end = b.endDate ? new Date(b.endDate).getTime() : Number.MAX_SAFE_INTEGER;
  if (start > now) return { code: 'SCHEDULED', label: 'Chờ chạy' };
  if (end < now) return { code: 'EXPIRED', label: 'Hết hạn' };
  return { code: 'ACTIVE', label: 'Đang hiển thị' };
}

interface BannerFormState {
  placement: string;
  displayOrder: string;
  targetRoute: string;
  imageUrl: string;
  uploadedFileName: string;
  startDateLocal: string;
  endDateLocal: string;
  active: boolean;
}

function normalizeFormCategory(raw?: string | null): string {
  const clean = (raw || '').trim().toLowerCase();
  if (!clean) return 'custom';
  if (clean === 'bill') return 'bills';
  if (clean === 'transaction_count') return 'p2p';
  return clean;
}

function inferCategoryFromRoute(route: string): string {
  const clean = route.trim().toLowerCase();
  if (clean.startsWith('/referral')) return 'referral';
  if (clean.startsWith('/deposit')) return 'deposit';
  if (clean.startsWith('/savings')) return 'savings';
  if (clean.startsWith('/bills/quick-loan')) return 'car';
  if (clean.startsWith('/bills')) return 'bills';
  if (clean.startsWith('/transfer')) return 'p2p';
  if (clean.startsWith('/cards')) return 'car';
  if (clean.startsWith('/imedia-flight')) return 'travel';
  return 'custom';
}

function deriveBannerName(params: {
  uploadedFileName?: string;
  imageUrl: string;
  targetRoute: string;
  presets: BannerPresetsResponse;
}): string {
  const file = (params.uploadedFileName || '').trim();
  if (file) {
    const cleanFile = file.replace(/\.[^.]+$/, '');
    if (cleanFile) return `Banner: ${cleanFile}`;
  }
  const matchedPreset = params.presets.imagePresets.find(
    (p) => p.mobileAssetPath === params.imageUrl.trim()
  );
  if (matchedPreset) {
    return `Banner: ${matchedPreset.label}`;
  }
  const matchedRoute = params.presets.routeOptions.find(
    (r) => r.route === params.targetRoute.trim()
  );
  if (matchedRoute) {
    return `Banner: ${matchedRoute.label}`;
  }
  return `Banner ${params.targetRoute.trim() || '/promotions'}`;
}

function describeImageSource(rawImageUrl?: string | null, presets: BannerImagePreset[] = []): string {
  const value = (rawImageUrl || '').trim();
  if (!value) return 'Chưa có ảnh';
  if (value.startsWith('/promotions/media/')) return 'Ảnh tải lên CMS';
  const matchedPreset = presets.find((p) => p.mobileAssetPath === value);
  if (matchedPreset) return `Mẫu: ${matchedPreset.label}`;
  if (value.startsWith('http://') || value.startsWith('https://')) return 'Ảnh URL ngoài';
  return value;
}

function buildInitialForm(campaign?: PromoBannerCampaign | null, nextOrder = 1): BannerFormState {
  const now = new Date();
  const plus60 = new Date(now.getTime() + 60 * 24 * 60 * 60 * 1000);
  if (!campaign) {
    return {
      placement: 'ALL',
      displayOrder: String(nextOrder),
      targetRoute: '/promotions',
      imageUrl: '',
      uploadedFileName: '',
      startDateLocal: toLocalDateTimeInput(now.toISOString()),
      endDateLocal: toLocalDateTimeInput(plus60.toISOString()),
      active: true,
    };
  }
  const rules = parseRulesJson(campaign.rulesJson);
  return {
    placement: (campaign.placement || 'ALL').toUpperCase(),
    displayOrder: String(campaign.displayOrder ?? 1),
    targetRoute: campaign.targetRoute || rules.route || '/promotions',
    imageUrl: campaign.imageUrl || rules.imagePath || '',
    uploadedFileName: '',
    startDateLocal: toLocalDateTimeInput(campaign.startDate),
    endDateLocal: toLocalDateTimeInput(campaign.endDate),
    active: Boolean(campaign.active),
  };
}

export function BannerManagement({ currentStaff }: BannerManagementProps) {
  const [banners, setBanners] = useState<PromoBannerCampaign[]>([]);
  const [presets, setPresets] = useState<BannerPresetsResponse>(DEFAULT_PRESETS);
  const [loading, setLoading] = useState(false);
  const [saving, setSaving] = useState(false);
  const [uploading, setUploading] = useState(false);
  const [statusFilter, setStatusFilter] = useState<BannerStatusFilter>('NON_DELETED');
  const [placementFilter, setPlacementFilter] = useState<string>('ALL_FILTER');
  const [searchTerm, setSearchTerm] = useState('');
  const [notice, setNotice] = useState<{ type: 'success' | 'error'; text: string } | null>(null);

  const [editorOpen, setEditorOpen] = useState(false);
  const [editingBanner, setEditingBanner] = useState<PromoBannerCampaign | null>(null);
  const [form, setForm] = useState<BannerFormState>(() => buildInitialForm(null, 1));
  const [imageTab, setImageTab] = useState<'PRESET' | 'UPLOAD' | 'URL'>('UPLOAD');
  const [formError, setFormError] = useState<string | null>(null);

  const [deleteTarget, setDeleteTarget] = useState<PromoBannerCampaign | null>(null);

  const isManager = currentStaff.role === 'MANAGER' || (currentStaff.role as string) === 'ADMIN';
  const hasJwtToken = Boolean(currentStaff.token && currentStaff.token.trim().length > 0);
  const canMutate = isManager && hasJwtToken;

  const loadData = useCallback(async () => {
    setLoading(true);
    const [listRes, presetRes] = await Promise.all([
      ApiService.fetchAdminBanners(currentStaff, { status: statusFilter }),
      ApiService.fetchBannerPresets(currentStaff),
    ]);
    setLoading(false);
    if (listRes.success) {
      setBanners(listRes.data);
    } else {
      setNotice({ type: 'error', text: listRes.message || 'Không tải được danh sách banner' });
    }
    if (presetRes.success && presetRes.data && presetRes.data.imagePresets.length > 0) {
      setPresets(presetRes.data);
    }
  }, [currentStaff, statusFilter]);

  useEffect(() => {
    loadData();
  }, [loadData]);

  const filteredBanners = useMemo(() => {
    const q = searchTerm.trim().toLowerCase();
    return banners.filter((b) => {
      if (placementFilter !== 'ALL_FILTER' && (b.placement || 'ALL').toUpperCase() !== placementFilter) {
        return false;
      }
      if (!q) return true;
      const rules = parseRulesJson(b.rulesJson);
      return (
        (b.name || '').toLowerCase().includes(q) ||
        (b.targetRoute || rules.route || '').toLowerCase().includes(q) ||
        (b.placement || '').toLowerCase().includes(q) ||
        (b.imageUrl || rules.imagePath || '').toLowerCase().includes(q) ||
        (b.category || rules.category || '').toLowerCase().includes(q)
      );
    });
  }, [banners, placementFilter, searchTerm]);

  const stats = useMemo(() => {
    const nonDeleted = banners.filter((b) => !b.deleted);
    const liveCount = nonDeleted.filter((b) => computeBannerState(b).code === 'ACTIVE').length;
    const pausedOrExpired = nonDeleted.length - liveCount;
    const totalParticipants = nonDeleted.reduce((sum, b) => sum + (b.participantsCount || 0), 0);
    return {
      total: nonDeleted.length,
      live: liveCount,
      pausedOrExpired,
      participants: totalParticipants,
    };
  }, [banners]);

  const openCreateModal = () => {
    const nextOrder = banners.reduce((max, b) => Math.max(max, b.displayOrder || 0), 0) + 1;
    setEditingBanner(null);
    setForm(buildInitialForm(null, nextOrder));
    setImageTab('UPLOAD');
    setFormError(null);
    setEditorOpen(true);
  };

  const openEditModal = (banner: PromoBannerCampaign) => {
    const nextForm = buildInitialForm(banner);
    setEditingBanner(banner);
    setForm(nextForm);
    if (nextForm.imageUrl.startsWith('/promotions/media/')) {
      setImageTab('UPLOAD');
    } else if (nextForm.imageUrl.startsWith('http://') || nextForm.imageUrl.startsWith('https://')) {
      setImageTab('URL');
    } else {
      setImageTab('PRESET');
    }
    setFormError(null);
    setEditorOpen(true);
  };

  const handleImageFileUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    e.target.value = '';
    if (!file) return;
    if (!['image/png', 'image/jpeg', 'image/webp'].includes(file.type)) {
      setFormError('Chỉ hỗ trợ ảnh định dạng PNG, JPEG hoặc WEBP.');
      return;
    }
    if (file.size > 2 * 1024 * 1024) {
      setFormError('Kích thước ảnh tối đa 2MB.');
      return;
    }
    setFormError(null);
    setUploading(true);
    const res = await ApiService.uploadBannerMedia(currentStaff, file);
    setUploading(false);
    if (res.success && res.data?.url) {
      setForm((prev) => ({
        ...prev,
        imageUrl: res.data!.url,
        uploadedFileName: res.data!.fileName || '',
      }));
      setNotice({ type: 'success', text: `Đã tải ảnh "${res.data.fileName}" lên máy chủ.` });
    } else {
      setFormError(res.message || 'Không thể tải ảnh lên máy chủ.');
    }
  };

  const handleSaveBanner = async (e: React.FormEvent) => {
    e.preventDefault();
    setFormError(null);

    if (!form.imageUrl.trim()) {
      setFormError('Vui lòng tải lên hoặc chọn một ảnh banner.');
      return;
    }
    if (!form.targetRoute.trim().startsWith('/')) {
      setFormError('Đường dẫn điều hướng phải bắt đầu bằng "/" (ví dụ: /referral).');
      return;
    }
    const startMs = new Date(form.startDateLocal).getTime();
    const endMs = new Date(form.endDateLocal).getTime();
    if (!Number.isFinite(startMs) || !Number.isFinite(endMs)) {
      setFormError('Vui lòng chọn ngày bắt đầu và ngày kết thúc hợp lệ.');
      return;
    }
    if (endMs <= startMs) {
      setFormError('Ngày kết thúc phải sau ngày bắt đầu.');
      return;
    }

    const editingRules = editingBanner ? parseRulesJson(editingBanner.rulesJson) : {};
    const category = editingBanner
      ? normalizeFormCategory(editingBanner.category || editingRules.category || editingBanner.type)
      : inferCategoryFromRoute(form.targetRoute);
    const derivedName =
      (editingBanner?.name || '').trim() ||
      deriveBannerName({
        uploadedFileName: form.uploadedFileName,
        imageUrl: form.imageUrl,
        targetRoute: form.targetRoute,
        presets,
      });

    const payload: PromoBannerPayload = {
      name: derivedName,
      description: editingBanner?.description || '',
      category,
      type: (editingBanner?.type || category || 'CUSTOM').toUpperCase(),
      placement: form.placement || 'ALL',
      displayOrder: Math.max(0, Number(form.displayOrder) || 0),
      targetRoute: form.targetRoute.trim(),
      imageUrl: form.imageUrl.trim(),
      overlayOpacity: 0,
      overlayColor: '',
      textTone: 'AUTO',
      targetAmount: editingBanner?.targetAmount ?? 0,
      rewardAmount: editingBanner?.rewardAmount ?? 0,
      maxRewardPerUser: editingBanner?.maxRewardPerUser ?? editingBanner?.rewardAmount ?? 0,
      totalRewardBudget: editingBanner?.totalRewardBudget ?? 0,
      participantLimit: editingBanner?.participantLimit ?? 0,
      startDate: new Date(startMs).toISOString(),
      endDate: new Date(endMs).toISOString(),
      active: form.active,
    };

    setSaving(true);
    const res = editingBanner
      ? await ApiService.updateAdminBanner(currentStaff, editingBanner.id, payload)
      : await ApiService.createAdminBanner(currentStaff, payload);
    setSaving(false);

    if (res.success) {
      setEditorOpen(false);
      setNotice({
        type: 'success',
        text: editingBanner
          ? `Đã cập nhật banner "${payload.name}".`
          : `Đã tạo banner mới "${payload.name}".`,
      });
      loadData();
    } else {
      setFormError(res.message || 'Lưu banner thất bại.');
    }
  };

  const handleToggleActive = async (banner: PromoBannerCampaign) => {
    setSaving(true);
    const res = await ApiService.toggleAdminBannerStatus(currentStaff, banner.id, !banner.active);
    setSaving(false);
    if (res.success) {
      setNotice({
        type: 'success',
        text: `${!banner.active ? 'Đã bật hiển thị' : 'Đã tạm ẩn'} banner "${banner.name}".`,
      });
      loadData();
    } else {
      setNotice({ type: 'error', text: res.message || 'Không cập nhật được trạng thái banner' });
    }
  };

  const canReorder =
    canMutate &&
    statusFilter === 'NON_DELETED' &&
    placementFilter === 'ALL_FILTER' &&
    searchTerm.trim() === '';

  const handleMoveOrder = async (index: number, direction: -1 | 1) => {
    if (!canReorder) return;
    const targetIdx = index + direction;
    if (targetIdx < 0 || targetIdx >= filteredBanners.length) return;
    const reordered = [...filteredBanners];
    const [moved] = reordered.splice(index, 1);
    reordered.splice(targetIdx, 0, moved);
    const items = reordered.map((item, idx) => ({
      id: item.id,
      displayOrder: idx + 1,
    }));

    setSaving(true);
    const res = await ApiService.reorderAdminBanners(currentStaff, items);
    setSaving(false);
    if (res.success) {
      setNotice({ type: 'success', text: 'Đã cập nhật thứ tự hiển thị banner.' });
      loadData();
    } else {
      setNotice({ type: 'error', text: res.message || 'Không sắp xếp được thứ tự banner' });
    }
  };

  const handleConfirmDelete = async () => {
    if (!deleteTarget) return;
    const res = await ApiService.deleteAdminBanner(currentStaff, deleteTarget.id);
    if (res.success) {
      setNotice({ type: 'success', text: `Đã xóa mềm banner "${deleteTarget.name}".` });
      loadData();
    } else {
      setNotice({ type: 'error', text: res.message || 'Xóa banner thất bại' });
    }
  };

  const handleRestore = async (banner: PromoBannerCampaign) => {
    setSaving(true);
    const res = await ApiService.restoreAdminBanner(currentStaff, banner.id);
    setSaving(false);
    if (res.success) {
      setNotice({ type: 'success', text: `Đã khôi phục banner "${banner.name}".` });
      loadData();
    } else {
      setNotice({ type: 'error', text: res.message || 'Khôi phục banner thất bại' });
    }
  };

  const hasPreviewImage = form.imageUrl.trim().length > 0;
  const previewImgSrc = resolveWebPreviewImage(form.imageUrl, presets.imagePresets);

  return (
    <SectionCard
      title="Quản lý Banner Quảng Cáo & Ưu Đãi Mobile"
      description="Thêm, chỉnh sửa, sắp xếp thứ tự, bật/tắt hoặc xóa banner hiển thị trực tiếp trên màn hình Trang chủ và Tab Ưu đãi của ứng dụng Sen Hồng Bank"
      icon={<Megaphone />}
      actions={
        <>
          <Button type="button" variant="outline" size="sm" onClick={loadData} disabled={loading}>
            <RefreshCw className={loading ? 'animate-spin' : ''} />
            Làm mới
          </Button>
          <Button
            type="button"
            size="sm"
            onClick={openCreateModal}
            disabled={!canMutate || saving}
            title={!canMutate ? 'Cần đăng nhập Kiểm soát viên (MANAGER) có JWT hợp lệ' : undefined}
          >
            <Plus />
            Thêm Banner Mới
          </Button>
        </>
      }
    >
      {!hasJwtToken ? (
        <Alert>
          <AlertDescription>
            Bạn đang ở chế độ demo offline (chưa có JWT từ API Gateway). Vui lòng đăng xuất và đăng nhập lại bằng tài khoản <strong>manager1</strong> khi Backend Gateway online để thao tác Thêm / Sửa / Xóa banner thật.
          </AlertDescription>
        </Alert>
      ) : !isManager ? (
        <Alert>
          <AlertDescription>
            Bạn đang đăng nhập với quyền Giao dịch viên (<strong>TELLER</strong>) — chỉ có quyền xem. Vui lòng đăng nhập tài khoản Kiểm soát viên (<strong>manager1</strong>) để Thêm / Sửa / Xóa banner.
          </AlertDescription>
        </Alert>
      ) : null}

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
        <StatCard label="Tổng banner hiện có" value={stats.total} icon={<Megaphone />} />
        <StatCardTone label="Đang hiển thị trên App" value={stats.live} tone="positive" icon={<Eye />} />
        <StatCardTone label="Tạm ẩn / Hết hạn" value={stats.pausedOrExpired} tone="warning" icon={<EyeOff />} />
        <StatCard label="Tổng lượt tham gia" value={stats.participants.toLocaleString('vi-VN')} icon={<Users />} />
      </div>

      {notice ? (
        notice.type === 'error' ? (
          <ErrorAlert>{notice.text}</ErrorAlert>
        ) : (
          <Alert>
            <CheckCircle2 className="text-emerald-600 dark:text-emerald-400" />
            <AlertDescription>{notice.text}</AlertDescription>
          </Alert>
        )
      ) : null}

      <div className="flex flex-col gap-3 lg:flex-row lg:items-center">
        <SearchInput
          value={searchTerm}
          onChange={setSearchTerm}
          placeholder="Tìm theo tên, route hoặc nguồn ảnh..."
          className="flex-1"
        />
        <Select value={placementFilter} onValueChange={setPlacementFilter}>
          <SelectTrigger className="w-full lg:w-[240px]" aria-label="Lọc vị trí hiển thị">
            <SelectValue placeholder="Vị trí hiển thị" />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="ALL_FILTER">Tất cả vị trí</SelectItem>
            {presets.placementOptions.map((opt) => (
              <SelectItem key={opt.value} value={opt.value}>
                {opt.label}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
        <Tabs value={statusFilter} onValueChange={(v) => setStatusFilter(v as BannerStatusFilter)}>
          <TabsList className="flex-wrap">
            <TabsTrigger value="NON_DELETED">Hiện hành</TabsTrigger>
            <TabsTrigger value="ACTIVE">Đang chạy</TabsTrigger>
            <TabsTrigger value="INACTIVE">Tạm ẩn</TabsTrigger>
            <TabsTrigger value="EXPIRED">Hết hạn</TabsTrigger>
            <TabsTrigger value="DELETED">Đã xóa</TabsTrigger>
          </TabsList>
        </Tabs>
      </div>

      {loading && banners.length === 0 ? (
        <div className="flex flex-col gap-2">
          {Array.from({ length: 4 }).map((_, i) => (
            <Skeleton key={i} className="h-16 w-full" />
          ))}
        </div>
      ) : filteredBanners.length === 0 ? (
        <EmptyState
          icon={<Megaphone />}
          message="Chưa có banner nào phù hợp bộ lọc"
          hint="Nhấn 'Thêm Banner Mới' để tạo chiến dịch quảng cáo hiển thị trên app mobile."
        />
      ) : (
        <div className="overflow-x-auto rounded-lg border">
          <Table>
            <TableHeader>
              <TableRow>
                <TableHead className="w-24">Thứ tự</TableHead>
                <TableHead className="w-36">Ảnh Banner</TableHead>
                <TableHead>Banner & Nguồn ảnh</TableHead>
                <TableHead>Vị trí & Điều hướng</TableHead>
                <TableHead>Hiệu lực</TableHead>
                <TableHead>Trạng thái</TableHead>
                <TableHead className="text-right">Thao tác</TableHead>
              </TableRow>
            </TableHeader>
            <TableBody>
              {filteredBanners.map((banner, index) => {
                const rules = parseRulesJson(banner.rulesJson);
                const state = computeBannerState(banner);
                const rawImg = banner.imageUrl || rules.imagePath;
                const thumbSrc = resolveWebPreviewImage(rawImg, presets.imagePresets);
                const sourceLabel = describeImageSource(rawImg, presets.imagePresets);
                const route = banner.targetRoute || rules.route || '/promotions';

                return (
                  <TableRow key={banner.id}>
                    <TableCell>
                      <div className="flex items-center gap-1">
                        <Badge variant="outline" className="font-mono">
                          #{banner.displayOrder || index + 1}
                        </Badge>
                        {!banner.deleted && canReorder ? (
                          <div className="flex flex-col">
                            <Button
                              type="button"
                              variant="ghost"
                              size="icon"
                              className="size-6"
                              aria-label={`Đẩy banner ${banner.name} lên`}
                              disabled={index === 0 || saving}
                              onClick={() => handleMoveOrder(index, -1)}
                            >
                              <ArrowUp className="size-3.5" />
                            </Button>
                            <Button
                              type="button"
                              variant="ghost"
                              size="icon"
                              className="size-6"
                              aria-label={`Đẩy banner ${banner.name} xuống`}
                              disabled={index === filteredBanners.length - 1 || saving}
                              onClick={() => handleMoveOrder(index, 1)}
                            >
                              <ArrowDown className="size-3.5" />
                            </Button>
                          </div>
                        ) : null}
                      </div>
                    </TableCell>
                    <TableCell>
                      <img
                        src={thumbSrc}
                        alt={banner.name}
                        onError={(ev) => {
                          (ev.currentTarget as HTMLImageElement).src = '/banners/clean_visa_banner.png';
                        }}
                        className="h-14 w-32 rounded-lg border object-cover"
                      />
                    </TableCell>
                    <TableCell className="max-w-[280px]">
                      <div className="flex flex-col gap-1">
                        <span className="font-semibold text-foreground">{banner.name}</span>
                        <span className="text-xs text-muted-foreground">{sourceLabel}</span>
                        {rawImg ? (
                          <span className="truncate font-mono text-[11px] text-muted-foreground/80">
                            {rawImg}
                          </span>
                        ) : null}
                      </div>
                    </TableCell>
                    <TableCell>
                      <div className="flex flex-col gap-1">
                        <Badge variant="outline" className="w-fit font-mono text-[11px]">
                          {banner.placement || 'ALL'}
                        </Badge>
                        <span className="font-mono text-xs text-muted-foreground">{route}</span>
                      </div>
                    </TableCell>
                    <TableCell className="text-xs text-muted-foreground">
                      <div>Từ: {banner.startDate ? new Date(banner.startDate).toLocaleDateString('vi-VN') : '-'}</div>
                      <div>Đến: {banner.endDate ? new Date(banner.endDate).toLocaleDateString('vi-VN') : '-'}</div>
                    </TableCell>
                    <TableCell>
                      <StatusBadge status={state.code} label={state.label} />
                    </TableCell>
                    <TableCell className="text-right">
                      <div className="flex justify-end gap-1">
                        {banner.deleted ? (
                          <Button
                            type="button"
                            variant="outline"
                            size="sm"
                            disabled={!canMutate || saving}
                            onClick={() => handleRestore(banner)}
                          >
                            <RotateCcw className="size-3.5" />
                            Khôi phục
                          </Button>
                        ) : (
                          <>
                            <Button
                              type="button"
                              variant="ghost"
                              size="sm"
                              disabled={!canMutate || saving}
                              onClick={() => handleToggleActive(banner)}
                              title={banner.active ? 'Tạm ẩn khỏi app' : 'Bật hiển thị lên app'}
                            >
                              {banner.active ? <EyeOff className="size-4" /> : <Eye className="size-4" />}
                              {banner.active ? 'Ẩn' : 'Bật'}
                            </Button>
                            <Button
                              type="button"
                              variant="ghost"
                              size="sm"
                              disabled={!canMutate || saving}
                              onClick={() => openEditModal(banner)}
                              aria-label={`Sửa banner ${banner.name}`}
                            >
                              <Pencil className="size-4" />
                              Sửa
                            </Button>
                            <Button
                              type="button"
                              variant="ghost"
                              size="sm"
                              className="text-destructive hover:text-destructive"
                              disabled={!canMutate || saving}
                              onClick={() => setDeleteTarget(banner)}
                              aria-label={`Xóa banner ${banner.name}`}
                            >
                              <Trash2 className="size-4" />
                              Xóa
                            </Button>
                          </>
                        )}
                      </div>
                    </TableCell>
                  </TableRow>
                );
              })}
            </TableBody>
          </Table>
        </div>
      )}

      {/* Dialog Thêm / Sửa Banner Ảnh (Tối giản chỉ up ảnh + điều hướng) */}
      <Dialog open={editorOpen} onOpenChange={setEditorOpen}>
        <DialogContent className="max-h-[92vh] overflow-y-auto sm:max-w-4xl">
          <DialogHeader>
            <DialogTitle>{editingBanner ? 'Cập nhật Banner Ảnh' : 'Tải Banner Ảnh Mới'}</DialogTitle>
            <DialogDescription>
              Chỉ cần tải lên hoặc chọn ảnh banner và đường dẫn khi chạm — ứng dụng Mobile sẽ hiển thị toàn bộ ảnh gốc sắc nét, không phủ chữ hay lớp mờ.
            </DialogDescription>
          </DialogHeader>

          <form id="banner-cms-form" onSubmit={handleSaveBanner} className="grid grid-cols-1 gap-6 lg:grid-cols-[1.05fr_0.95fr]">
            <div className="flex flex-col gap-3.5">
              {formError ? <ErrorAlert>{formError}</ErrorAlert> : null}

              <div className="flex flex-col gap-2.5 rounded-xl border p-3">
                <div className="flex items-center justify-between">
                  <span className="flex items-center gap-1.5 text-xs font-semibold">
                    <ImageIcon className="size-3.5" />
                    Ảnh Banner Mobile
                  </span>
                  <Tabs value={imageTab} onValueChange={(v) => setImageTab(v as typeof imageTab)}>
                    <TabsList className="h-7">
                      <TabsTrigger value="UPLOAD" className="px-2 py-0.5 text-xs">
                        Tải lên
                      </TabsTrigger>
                      <TabsTrigger value="PRESET" className="px-2 py-0.5 text-xs">
                        Ảnh mẫu
                      </TabsTrigger>
                      <TabsTrigger value="URL" className="px-2 py-0.5 text-xs">
                        URL
                      </TabsTrigger>
                    </TabsList>
                  </Tabs>
                </div>

                {imageTab === 'UPLOAD' ? (
                  <div className="flex flex-col gap-2">
                    <label className="flex cursor-pointer flex-col items-center justify-center gap-1.5 rounded-lg border border-dashed bg-muted/20 p-5 text-center transition hover:bg-muted/40">
                      {uploading ? <Spinner className="size-5" /> : <Upload className="size-5 text-muted-foreground" />}
                      <span className="text-xs font-medium">
                        {uploading ? 'Đang tải ảnh lên...' : 'Chọn hoặc kéo thả ảnh banner PNG, JPG, WEBP (tối đa 2MB)'}
                      </span>
                      <input
                        type="file"
                        aria-label="Tải lên ảnh banner"
                        accept="image/png,image/jpeg,image/webp"
                        onChange={handleImageFileUpload}
                        disabled={uploading}
                        className="sr-only"
                      />
                    </label>
                    {form.imageUrl ? (
                      <Input
                        value={form.imageUrl}
                        readOnly
                        aria-label="Đường dẫn ảnh đã tải lên"
                        className="font-mono text-xs"
                      />
                    ) : null}
                  </div>
                ) : null}

                {imageTab === 'PRESET' ? (
                  <div className="grid max-h-48 grid-cols-3 gap-2 overflow-y-auto pr-1">
                    {presets.imagePresets.map((preset) => {
                      const active = form.imageUrl === preset.mobileAssetPath;
                      return (
                        <button
                          key={preset.id}
                          type="button"
                          onClick={() =>
                            setForm((p) => ({
                              ...p,
                              imageUrl: preset.mobileAssetPath,
                              uploadedFileName: '',
                            }))
                          }
                          className={`group relative overflow-hidden rounded-lg border text-left transition ${
                            active ? 'ring-2 ring-primary border-primary' : 'hover:border-primary/50'
                          }`}
                        >
                          <img
                            src={preset.webPreviewPath}
                            alt={preset.label}
                            className="h-14 w-full object-cover"
                          />
                          <div className="truncate px-1.5 py-1 text-[10px] font-medium">{preset.label}</div>
                        </button>
                      );
                    })}
                  </div>
                ) : null}

                {imageTab === 'URL' ? (
                  <Field label="Đường dẫn ảnh (HTTPS hoặc asset path)" htmlFor="banner-image-url">
                    <Input
                      id="banner-image-url"
                      value={form.imageUrl}
                      onChange={(e) =>
                        setForm((p) => ({ ...p, imageUrl: e.target.value, uploadedFileName: '' }))
                      }
                      placeholder="https://... hoặc assets/images/banners/..."
                      className="font-mono text-xs"
                    />
                  </Field>
                ) : null}
              </div>

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <Field label="Điều hướng khi chạm banner" htmlFor="banner-route">
                  <Select
                    value={
                      presets.routeOptions.some((r) => r.route === form.targetRoute)
                        ? form.targetRoute
                        : '__custom__'
                    }
                    onValueChange={(v) => {
                      if (v !== '__custom__') setForm((p) => ({ ...p, targetRoute: v }));
                    }}
                  >
                    <SelectTrigger id="banner-route" className="w-full">
                      <SelectValue />
                    </SelectTrigger>
                    <SelectContent>
                      {presets.routeOptions.map((r) => (
                        <SelectItem key={r.route} value={r.route}>
                          {r.label}
                        </SelectItem>
                      ))}
                      <SelectItem value="__custom__">Route tùy chỉnh...</SelectItem>
                    </SelectContent>
                  </Select>
                </Field>
                <Field label="Đường dẫn route" htmlFor="banner-route-raw">
                  <Input
                    id="banner-route-raw"
                    value={form.targetRoute}
                    onChange={(e) => setForm((p) => ({ ...p, targetRoute: e.target.value }))}
                    placeholder="/referral"
                    className="font-mono"
                    required
                  />
                </Field>
              </div>

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <Field label="Vị trí hiển thị" htmlFor="banner-placement">
                  <Select value={form.placement} onValueChange={(v) => setForm((p) => ({ ...p, placement: v }))}>
                    <SelectTrigger id="banner-placement" className="w-full">
                      <SelectValue />
                    </SelectTrigger>
                    <SelectContent>
                      {presets.placementOptions.map((pOpt) => (
                        <SelectItem key={pOpt.value} value={pOpt.value}>
                          {pOpt.label}
                        </SelectItem>
                      ))}
                    </SelectContent>
                  </Select>
                </Field>
                <Field label="Thứ tự hiển thị" htmlFor="banner-order">
                  <Input
                    id="banner-order"
                    type="number"
                    min={0}
                    value={form.displayOrder}
                    onChange={(e) => setForm((p) => ({ ...p, displayOrder: e.target.value }))}
                  />
                </Field>
              </div>

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <Field label="Ngày bắt đầu" htmlFor="banner-start">
                  <Input
                    id="banner-start"
                    type="datetime-local"
                    value={form.startDateLocal}
                    onChange={(e) => setForm((p) => ({ ...p, startDateLocal: e.target.value }))}
                    required
                  />
                </Field>
                <Field label="Ngày kết thúc" htmlFor="banner-end">
                  <Input
                    id="banner-end"
                    type="datetime-local"
                    value={form.endDateLocal}
                    onChange={(e) => setForm((p) => ({ ...p, endDateLocal: e.target.value }))}
                    required
                  />
                </Field>
              </div>

              <label className="flex cursor-pointer items-center gap-2 rounded-lg border bg-muted/30 px-3 py-2 text-sm">
                <input
                  type="checkbox"
                  checked={form.active}
                  onChange={(e) => setForm((p) => ({ ...p, active: e.target.checked }))}
                  className="size-4 accent-primary"
                />
                <span>Kích hoạt hiển thị ngay trên ứng dụng Mobile</span>
              </label>
            </div>

            {/* Cột phải: Live Preview thuần ảnh (không chữ, không lớp phủ mờ) */}
            <div className="flex flex-col gap-3">
              <div className="rounded-xl border bg-muted/30 p-3">
                <div className="mb-2 flex items-center justify-between text-xs font-medium text-muted-foreground">
                  <span>Xem trước trên Mobile (Chỉ ảnh gốc)</span>
                  <span className="font-mono">{form.targetRoute}</span>
                </div>

                {hasPreviewImage ? (
                  <div className="relative h-[164px] w-full overflow-hidden rounded-[20px] border border-black/10 bg-muted shadow-sm">
                    <img
                      src={previewImgSrc}
                      alt="Xem trước banner"
                      onError={(ev) => {
                        (ev.currentTarget as HTMLImageElement).src = '/banners/clean_visa_banner.png';
                      }}
                      className="h-full w-full object-cover object-center"
                    />
                    <div className="absolute right-3.5 bottom-2.5 z-10 flex items-center gap-1.5">
                      <span className="size-1.5 rounded-full bg-white/80" />
                      <span className="size-1.5 rounded-full bg-violet-600" />
                      <span className="size-1.5 rounded-full bg-white/80" />
                    </div>
                  </div>
                ) : (
                  <div className="flex h-[164px] w-full flex-col items-center justify-center gap-2 rounded-[20px] border border-dashed border-muted-foreground/30 bg-background/60 px-4 text-center text-xs text-muted-foreground">
                    <ImageIcon className="size-6 opacity-60" />
                    <span>Chưa có ảnh — tải ảnh lên hoặc chọn Ảnh mẫu để xem trước</span>
                  </div>
                )}
              </div>

              <div className="rounded-xl border bg-muted/20 p-3 text-xs text-muted-foreground leading-relaxed">
                <p className="font-medium text-foreground">Gợi ý kích thước & hiển thị</p>
                <p className="mt-1">
                  Dải banner trên Trang chủ và Tab Ưu đãi hiển thị toàn bộ ảnh gốc theo tỷ lệ ngang (~2.2:1, gợi ý 1100×500px), không chèn chữ đè hay lớp phủ mờ. Người dùng chạm trực tiếp vào ảnh để mở route <span className="font-mono text-foreground">{form.targetRoute || '/promotions'}</span>.
                </p>
              </div>
            </div>
          </form>

          <DialogFooter>
            <Button type="button" variant="outline" onClick={() => setEditorOpen(false)} disabled={saving}>
              Hủy
            </Button>
            <Button type="submit" form="banner-cms-form" disabled={saving || uploading || !canMutate}>
              {saving ? <Spinner /> : null}
              {editingBanner ? 'Lưu thay đổi' : 'Tạo Banner'}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <ConfirmDialog
        open={Boolean(deleteTarget)}
        onOpenChange={(open) => {
          if (!open) setDeleteTarget(null);
        }}
        onConfirm={handleConfirmDelete}
        title="Xác nhận xóa mềm Banner"
        description={
          deleteTarget
            ? `Banner "${deleteTarget.name}" sẽ bị ẩn khỏi Mobile ngay lập tức. Bạn vẫn có thể khôi phục lại từ tab "Đã xóa".`
            : undefined
        }
        confirmLabel="Xóa Banner"
        destructive
      />
    </SectionCard>
  );
}
