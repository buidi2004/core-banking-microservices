import React, { useState, useEffect, useCallback } from 'react';
import { LoggedInStaff, AdminAccount, CustomerDetail, KycApplication } from '../types';
import { ApiService } from '../api';
import { formatCurrency } from '../utils';
import { realtimeNotificationManager, RealtimeNotification } from '../realtime';
import {
  Eye,
  EyeOff,
  RefreshCw,
  Mail,
  Phone,
  CreditCard,
  Wallet,
  ShieldCheck,
  AlertCircle,
  CheckCircle2,
  Image as ImageIcon,
  ScanFace,
  Loader2,
} from 'lucide-react';
import { Button } from '@/components/ui/button';
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from '@/components/ui/dialog';
import { Separator } from '@/components/ui/separator';
import { StatusBadge } from '@/components/shared/StatusBadge';
import { ErrorAlert } from '@/components/shared/form';

interface CustomerDetailModalProps {
  customer: AdminAccount;
  staff: LoggedInStaff;
  isOpen: boolean;
  onClose: () => void;
}

export function CustomerDetailModal({ customer, staff, isOpen, onClose }: CustomerDetailModalProps) {
  const [detail, setDetail] = useState<CustomerDetail | null>(null);
  const [kycInfo, setKycInfo] = useState<KycApplication | null>(null);
  const [kycImages, setKycImages] = useState<{
    chip: string | null;
    front: string | null;
    back: string | null;
    selfie: string | null;
    loading: boolean;
  }>({
    chip: null,
    front: null,
    back: null,
    selfie: null,
    loading: false,
  });
  const [zoomImage, setZoomImage] = useState<{ src: string; title: string } | null>(null);
  const [loading, setLoading] = useState<boolean>(false);
  const [error, setError] = useState<string | null>(null);
  const [masked, setMasked] = useState<boolean>(true);

  const fetchDetail = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const detailPromise = ApiService.fetchCustomerDetail(staff, customer.userId);
      const ekycPromise =
        typeof ApiService.fetchCustomerEkycStatus === 'function'
          ? ApiService.fetchCustomerEkycStatus(staff, customer.userId)
          : Promise.resolve(null);

      const [res, ekycRes] = await Promise.all([detailPromise, ekycPromise]);
      if (res.success && res.data) {
        setDetail(res.data);
      } else {
        setError(res.message || 'Không lấy được chi tiết khách hàng');
      }
      setKycInfo(ekycRes);
    } catch (e: any) {
      setError(e.message || 'Lỗi kết nối khi lấy chi tiết khách hàng');
    } finally {
      setLoading(false);
    }
  }, [staff, customer.userId]);

  const fetchImages = useCallback(async () => {
    if (typeof ApiService.fetchKycImage !== 'function') return;
    setKycImages({ chip: null, front: null, back: null, selfie: null, loading: true });
    const [chip, front, back, selfie] = await Promise.all([
      ApiService.fetchKycImage(staff, customer.userId, 'chip'),
      ApiService.fetchKycImage(staff, customer.userId, 'front'),
      ApiService.fetchKycImage(staff, customer.userId, 'back'),
      ApiService.fetchKycImage(staff, customer.userId, 'selfie'),
    ]);
    setKycImages({ chip, front, back, selfie, loading: false });
  }, [staff, customer.userId]);

  useEffect(() => {
    if (isOpen) {
      fetchDetail();
      fetchImages();
    }
  }, [isOpen, fetchDetail, fetchImages]);

  useEffect(() => {
    if (!isOpen) return;
    const unsubscribe = realtimeNotificationManager.subscribe((notif: RealtimeNotification) => {
      if (
        notif.type === 'EKYC_COMPLETED' &&
        (notif.walletId === customer.userId || notif.accountNumber === customer.userId)
      ) {
        fetchDetail();
        fetchImages();
      }
    });
    return () => unsubscribe();
  }, [isOpen, customer.userId, fetchDetail, fetchImages]);

  useEffect(() => {
    return () => {
      [kycImages.chip, kycImages.front, kycImages.back, kycImages.selfie].forEach((u) => {
        if (u && u.startsWith('blob:') && typeof URL.revokeObjectURL === 'function') {
          URL.revokeObjectURL(u);
        }
      });
    };
  }, [kycImages.chip, kycImages.front, kycImages.back, kycImages.selfie]);

  const isManager = staff.role === 'MANAGER';
  const d = detail;
  const chipSrc =
    kycImages.chip || (kycInfo?.chipPhotoBase64 ? `data:image/jpeg;base64,${kycInfo.chipPhotoBase64}` : null);
  const ocr = kycInfo?.ocrExtractedData || {};

  const renderImageCard = (src: string | null, label: string) => (
    <div className="rounded-lg border bg-muted/40 p-2.5 text-center">
      <div className="mb-2 text-[11px] font-semibold text-muted-foreground uppercase">{label}</div>
      {kycImages.loading ? (
        <div className="flex h-[120px] flex-col items-center justify-center gap-1.5 text-muted-foreground text-xs">
          <Loader2 className="size-5 animate-spin" />
          <span>Đang tải ảnh...</span>
        </div>
      ) : src ? (
        <img
          src={src}
          alt={label}
          onClick={() => setZoomImage({ src, title: label })}
          className="h-[120px] w-full cursor-zoom-in rounded-md border object-cover transition-opacity hover:opacity-90"
          title="Nhấn để phóng to"
        />
      ) : (
        <div className="flex h-[120px] flex-col items-center justify-center gap-1.5 rounded-md border border-dashed text-muted-foreground text-xs">
          <ImageIcon className="size-5" />
          <span>Chưa có ảnh</span>
        </div>
      )}
    </div>
  );

  return (
    <>
      <Dialog open={isOpen} onOpenChange={(open) => { if (!open) onClose(); }}>
        <DialogContent className="max-h-[92vh] max-w-3xl overflow-y-auto sm:max-w-3xl">
          <DialogHeader>
            <div className="flex flex-wrap items-start justify-between gap-2 pr-6">
              <div>
                <DialogTitle className="flex items-center gap-2">
                  <ShieldCheck className="size-5 text-muted-foreground" />
                  Chi Tiết Khách Hàng
                </DialogTitle>
                <DialogDescription className="mt-1">
                  {d?.fullName || customer.customerName}{' '}
                  {isManager ? '• Quyền xem: Toàn bộ thông tin' : '• Quyền xem: Giới hạn theo vai trò Teller'}
                </DialogDescription>
              </div>
              <Button
                type="button"
                variant="outline"
                size="xs"
                onClick={() => {
                  fetchDetail();
                  fetchImages();
                }}
                title="Làm mới hồ sơ & ảnh eKYC"
              >
                <RefreshCw className={loading ? 'animate-spin' : ''} />
                Làm mới
              </Button>
            </div>
          </DialogHeader>

          {loading ? (
            <div className="flex flex-col items-center gap-3 py-10 text-muted-foreground text-sm">
              <RefreshCw className="size-6 animate-spin" />
              <span>Đang tải chi tiết khách hàng...</span>
            </div>
          ) : error ? (
            <ErrorAlert>{error}</ErrorAlert>
          ) : d ? (
            <div className="flex flex-col gap-5">
              {/* Thông tin cá nhân */}
              <section className="flex flex-col gap-3">
                <h3 className="flex items-center gap-2 text-xs font-semibold tracking-wider text-muted-foreground uppercase">
                  <CreditCard className="size-4" /> Thông Tin Cá Nhân
                </h3>
                <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                  <div className="flex flex-col gap-1">
                    <span className="text-muted-foreground text-xs">Họ và Tên</span>
                    <span className="text-sm font-semibold">{d.fullName}</span>
                  </div>
                  <div className="flex flex-col gap-1">
                    <span className="text-muted-foreground text-xs">Số Điện Thoại</span>
                    <span className="flex items-center gap-1.5 font-mono text-sm font-semibold">
                      <Phone className="size-3.5 text-muted-foreground" />
                      {d.phoneNumber}
                    </span>
                  </div>
                  <div className="flex flex-col gap-1">
                    <span className="text-muted-foreground text-xs">Email</span>
                    <span className="flex items-center gap-1.5 text-sm">
                      <Mail className="size-3.5 text-muted-foreground" />
                      {d.email
                        ? isManager
                          ? d.email
                          : '< không được phép xem >'
                        : isManager
                          ? 'Chưa cập nhật'
                          : '< không được phép xem >'}
                    </span>
                  </div>
                  <div className="flex flex-col gap-1">
                    <span className="text-muted-foreground text-xs">Ngày Sinh</span>
                    <span className="text-sm">
                      {d.dateOfBirth || String(ocr.dateOfBirth || 'Chưa cập nhật')}
                    </span>
                  </div>
                  <div className="flex flex-col gap-1">
                    <span className="text-muted-foreground text-xs">Giới Tính</span>
                    <span className="text-sm">
                      {d.gender || String(ocr.gender || 'Chưa cập nhật')}
                    </span>
                  </div>
                  <div className="flex flex-col gap-1">
                    <span className="text-muted-foreground text-xs">Quốc Tịch</span>
                    <span className="text-sm">{String(ocr.nationality || 'Việt Nam')}</span>
                  </div>
                  <div className="flex flex-col gap-1 sm:col-span-2">
                    <span className="text-muted-foreground text-xs">Địa Chỉ Thường Trú</span>
                    <span className="text-sm">
                      {d.address || String(ocr.placeOfResidence || 'Chưa cập nhật')}
                    </span>
                  </div>
                </div>
              </section>

              <Separator />

              {/* Thông tin xác thực & eKYC */}
              <section className="flex flex-col gap-3">
                <h3 className="flex items-center gap-2 text-xs font-semibold tracking-wider text-muted-foreground uppercase">
                  <ShieldCheck className="size-4" /> Xác Thực &amp; Hồ Sơ eKYC
                </h3>
                <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                  <div className="flex flex-col gap-1">
                    <span className="text-muted-foreground text-xs">CCCD / CMND</span>
                    <span className="font-mono text-sm font-semibold">
                      {d.identityCardNumber || kycInfo?.documentNumber || 'Chưa cập nhật'}
                    </span>
                    {d.identityCardNumber && !masked ? (
                      <button
                        type="button"
                        onClick={() => setMasked(!masked)}
                        className="mt-1 inline-flex w-fit items-center gap-1 text-muted-foreground text-xs hover:text-foreground"
                      >
                        {masked ? <EyeOff className="size-3" /> : <Eye className="size-3" />}
                        <span>{masked ? 'Hiện đầy đủ' : 'Ẩn'}</span>
                      </button>
                    ) : null}
                  </div>
                  <div className="flex flex-col gap-1">
                    <span className="text-muted-foreground text-xs">Ngày Cấp / Hết Hạn</span>
                    <span className="text-sm">
                      {d.identityCardIssuedDate || '—'}{' '}
                      {ocr.expiryDate ? `• HSD: ${ocr.expiryDate}` : ''}
                    </span>
                  </div>
                  <div className="flex flex-col gap-1">
                    <span className="text-muted-foreground text-xs">Cấp Độ KYC</span>
                    <div>
                      <StatusBadge
                        tone={d.kycTier === 'VERIFIED' || d.kycTier === 'VERIFIED_BIOMETRIC' ? 'success' : 'neutral'}
                        label={d.kycTier || 'UNVERIFIED'}
                      />
                    </div>
                  </div>
                  <div className="flex flex-col gap-1">
                    <span className="text-muted-foreground text-xs">Trạng Thái Hồ Sơ eKYC</span>
                    <div>
                      <StatusBadge
                        status={kycInfo?.verificationStatus || 'NOT_SUBMITTED'}
                        label={
                          kycInfo?.verificationStatus === 'CHIP_CAPTURED'
                            ? 'CHIP_CAPTURED (Chờ xác thực khuôn mặt)'
                            : `${kycInfo?.verificationStatus || 'NOT_SUBMITTED'}${kycInfo?.decision ? ` (${kycInfo.decision})` : ''}`
                        }
                      />
                    </div>
                  </div>
                  <div className="flex flex-col gap-1">
                    <span className="text-muted-foreground text-xs">
                      Điểm Sinh Trắc AI (Liveness / Face Match)
                    </span>
                    <span className="font-mono text-xs">
                      {kycInfo?.livenessScore !== undefined
                        ? `Liveness ${(kycInfo.livenessScore * 100).toFixed(1)}%`
                        : 'Liveness —'}
                      {' • '}
                      {kycInfo?.faceSimilarity !== undefined
                        ? `Khớp ${(kycInfo.faceSimilarity * 100).toFixed(1)}%`
                        : 'Khớp —'}
                    </span>
                  </div>
                  <div className="flex flex-col gap-1">
                    <span className="text-muted-foreground text-xs">Trạng Thái Tài Khoản</span>
                    <div>
                      <StatusBadge
                        status={d.status}
                        icon={d.status === 'ACTIVE' ? <CheckCircle2 /> : <AlertCircle />}
                      />
                    </div>
                  </div>
                  {kycInfo?.rejectReason ? (
                    <div className="rounded-lg border bg-muted/40 p-2.5 text-muted-foreground text-xs sm:col-span-2">
                      <strong>Ghi chú / Kết luận pipeline:</strong> {kycInfo.rejectReason}
                    </div>
                  ) : null}
                </div>

                {Object.keys(ocr).length > 0 ? (
                  <div className="rounded-lg border bg-muted/40 p-3 text-xs">
                    <div className="mb-1.5 flex items-center gap-1.5 font-semibold">
                      <ScanFace className="size-4 text-muted-foreground" />
                      Dữ Liệu Trích Xuất Chip NFC / OCR
                    </div>
                    <div className="grid grid-cols-1 gap-1.5 text-muted-foreground sm:grid-cols-2">
                      {ocr.source ? (
                        <div>
                          <strong className="text-foreground">Nguồn:</strong> {String(ocr.source)}
                        </div>
                      ) : null}
                      {ocr.chipAuthMethod ? (
                        <div>
                          <strong className="text-foreground">Giao thức Chip:</strong>{' '}
                          {String(ocr.chipAuthMethod)}
                        </div>
                      ) : null}
                      {Array.isArray(ocr.dataGroupsRead) ? (
                        <div>
                          <strong className="text-foreground">Nhóm dữ liệu đọc:</strong>{' '}
                          {ocr.dataGroupsRead.join(', ')}
                        </div>
                      ) : null}
                      {ocr.chipReadAt ? (
                        <div>
                          <strong className="text-foreground">Thời điểm quét:</strong>{' '}
                          {String(ocr.chipReadAt)}
                        </div>
                      ) : null}
                    </div>
                  </div>
                ) : null}

                {/* 4 Ảnh CCCD & Chân Dung */}
                <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-4">
                  {renderImageCard(chipSrc, 'Ảnh Chip (DG2)')}
                  {renderImageCard(kycImages.front, 'Mặt Trước CCCD')}
                  {renderImageCard(kycImages.back, 'Mặt Sau CCCD')}
                  {renderImageCard(kycImages.selfie, 'Chân Dung Selfie')}
                </div>
              </section>

              <Separator />

              {/* Thông tin tài khoản ví */}
              <section className="flex flex-col gap-3">
                <h3 className="flex items-center gap-2 text-xs font-semibold tracking-wider text-muted-foreground uppercase">
                  <Wallet className="size-4" /> Tài Khoản Ví
                </h3>
                <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                  <div className="flex flex-col gap-1">
                    <span className="text-muted-foreground text-xs">Mã Ví / Số TK</span>
                    <span className="font-mono text-sm">{d.walletId || customer.walletId}</span>
                  </div>
                  <div className="flex flex-col gap-1">
                    <span className="text-muted-foreground text-xs">Số Tài Khoản</span>
                    <span className="font-mono text-sm">{d.accountNumber || customer.accountNumber}</span>
                  </div>
                  <div className="flex flex-col gap-1">
                    <span className="text-muted-foreground text-xs">Số Dư Thực Tế</span>
                    <span className="font-mono text-lg font-bold tabular-nums">
                      {formatCurrency((d.balance ?? customer.balance) || 0)}
                    </span>
                  </div>
                  <div className="flex flex-col gap-1">
                    <span className="text-muted-foreground text-xs">Hạn Mức Thấu Chi</span>
                    <span className="font-mono text-sm font-semibold text-emerald-600 tabular-nums dark:text-emerald-400">
                      {formatCurrency((d.overdraftLimit ?? customer.overdraftLimit) || 0)}
                    </span>
                  </div>
                  <div className="flex flex-col gap-1">
                    <span className="text-muted-foreground text-xs">Chi Nhánh</span>
                    <span className="text-sm">{d.branchName || customer.branchName}</span>
                  </div>
                  <div className="flex flex-col gap-1">
                    <span className="text-muted-foreground text-xs">Ngày Mở Tài Khoản</span>
                    <span className="text-sm">
                      {d.createdAt
                        ? new Date(d.createdAt).toLocaleDateString('vi-VN')
                        : customer.createdAt
                          ? new Date(customer.createdAt).toLocaleDateString('vi-VN')
                          : 'N/A'}
                    </span>
                  </div>
                </div>
              </section>
            </div>
          ) : null}

          <DialogFooter>
            <Button type="button" variant="outline" onClick={onClose}>
              Đóng
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      {/* Zoom Lightbox */}
      <Dialog open={Boolean(zoomImage)} onOpenChange={(open) => { if (!open) setZoomImage(null); }}>
        <DialogContent className="max-w-3xl bg-black/95 text-white border-white/10">
          <DialogHeader>
            <DialogTitle className="text-white">{zoomImage?.title}</DialogTitle>
            <DialogDescription className="text-white/60">
              Nhấn ra ngoài hoặc nhấn Đóng để thu nhỏ
            </DialogDescription>
          </DialogHeader>
          {zoomImage ? (
            <img
              src={zoomImage.src}
              alt={zoomImage.title}
              className="max-h-[75vh] w-full rounded-lg object-contain"
            />
          ) : null}
        </DialogContent>
      </Dialog>
    </>
  );
}
