import React, { useState, useEffect, useCallback } from 'react';
import { LoggedInStaff, KycApplication, EkycAiHealth, EkycAiMetrics } from '../types';
import { ApiService } from '../api';
import { realtimeNotificationManager, RealtimeNotification } from '../realtime';
import {
  Activity,
  CheckCircle2,
  Cpu,
  XCircle,
  RefreshCw,
  ShieldCheck,
  UserCheck,
  Eye,
  Image as ImageIcon,
  Download,
  Loader2,
  FileBadge,
} from 'lucide-react';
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
import { EmptyState, ErrorAlert } from '@/components/shared/form';

interface KycManagementProps {
  currentStaff: LoggedInStaff;
  onRefresh?: () => void;
}

export function KycManagement({ currentStaff, onRefresh }: KycManagementProps) {
  const [kycs, setKycs] = useState<KycApplication[]>([]);
  const [statusFilter, setStatusFilter] = useState<'ALL' | 'PENDING' | 'APPROVED' | 'REJECTED'>('ALL');
  const [loading, setLoading] = useState(false);
  const [actionLoadingId, setActionLoadingId] = useState<string | null>(null);
  const [actionMessage, setActionMessage] = useState<{ type: 'success' | 'error'; text: string } | null>(null);
  const [selectedKyc, setSelectedKyc] = useState<KycApplication | null>(null);
  const [reviewTarget, setReviewTarget] = useState<{ kycId: string; status: 'APPROVED' | 'REJECTED' } | null>(null);
  const [aiHealth, setAiHealth] = useState<EkycAiHealth | null>(null);
  const [aiMetrics, setAiMetrics] = useState<EkycAiMetrics | null>(null);

  // Ảnh giấy tờ tải từ endpoint GET /api/v1/kyc/images/{type} của ekyc-service
  const [kycImages, setKycImages] = useState<{
    chip: string | null;
    front: string | null;
    back: string | null;
    face: string | null;
    loading: boolean;
  }>({
    chip: null,
    front: null,
    back: null,
    face: null,
    loading: false,
  });

  const loadData = useCallback(async () => {
    setLoading(true);
    try {
      const [kycResult, healthResult, metricsResult] = await Promise.allSettled([
        typeof ApiService.fetchKycApplications === 'function'
          ? ApiService.fetchKycApplications(currentStaff, statusFilter)
          : ApiService.fetchPendingKyc(currentStaff),
        typeof ApiService.fetchEkycAiHealth === 'function'
          ? ApiService.fetchEkycAiHealth(currentStaff)
          : Promise.resolve(null),
        typeof ApiService.fetchEkycAiMetrics === 'function'
          ? ApiService.fetchEkycAiMetrics(currentStaff)
          : Promise.resolve(null),
      ]);
      if (kycResult.status === 'fulfilled') {
        setKycs(kycResult.value);
      }
      if (healthResult.status === 'fulfilled') {
        setAiHealth(healthResult.value);
      }
      if (metricsResult.status === 'fulfilled') {
        setAiMetrics(metricsResult.value);
      }
    } catch (e) {
      console.error(e);
    } finally {
      setLoading(false);
    }
  }, [currentStaff, statusFilter]);

  useEffect(() => {
    loadData();
  }, [loadData]);

  useEffect(() => {
    const unsubscribe = realtimeNotificationManager.subscribe((notif: RealtimeNotification) => {
      if (notif.type === 'EKYC_COMPLETED') {
        loadData();
      }
    });
    const handleVisibility = () => {
      if (document.visibilityState === 'visible') {
        loadData();
      }
    };
    document.addEventListener('visibilitychange', handleVisibility);
    return () => {
      unsubscribe();
      document.removeEventListener('visibilitychange', handleVisibility);
    };
  }, [loadData]);

  // Tải 4 loại ảnh (chip / mặt trước / mặt sau / chân dung) từ BE khi mở modal chi tiết
  useEffect(() => {
    if (!selectedKyc) return;
    let active = true;
    let createdUrls: string[] = [];
    setKycImages({ chip: null, front: null, back: null, face: null, loading: true });
    (async () => {
      const types = ['chip', 'front', 'back', 'selfie'] as const;
      const results = await Promise.all(
        types.map((t) => ApiService.fetchKycImage(currentStaff, selectedKyc.userId, t))
      );
      if (!active) return;
      const [chip, front, back, face] = results;
      createdUrls = results.filter((u): u is string => !!u);
      setKycImages({ chip, front, back, face, loading: false });
    })();
    return () => {
      active = false;
      if (typeof URL.revokeObjectURL === 'function') {
        createdUrls.forEach((u) => URL.revokeObjectURL(u));
      }
    };
  }, [selectedKyc?.userId, currentStaff]);

  const chipPhotoDataUri =
    kycImages.chip ||
    (selectedKyc?.chipPhotoBase64 ? `data:image/jpeg;base64,${selectedKyc.chipPhotoBase64}` : null);

  const renderKycSlot = (src: string | null, alt: string) => {
    if (kycImages.loading) {
      return (
        <div className="flex h-[110px] flex-col items-center justify-center gap-1.5 rounded-md border border-dashed bg-muted/40 text-muted-foreground text-xs">
          <Loader2 className="size-5 animate-spin" />
          <span>Đang tải ảnh từ Core Banking...</span>
        </div>
      );
    }
    if (src) {
      return <img src={src} alt={alt} className="h-[110px] w-full rounded-md border object-cover" />;
    }
    return (
      <div className="flex h-[110px] flex-col items-center justify-center gap-1.5 rounded-md border border-dashed bg-muted/40 text-muted-foreground text-xs">
        <ImageIcon className="size-5" />
        <span>Chưa có ảnh trong hồ sơ</span>
      </div>
    );
  };

  const confirmReview = async (reason?: string) => {
    if (!reviewTarget) return;
    const { kycId, status } = reviewTarget;

    setActionLoadingId(kycId);
    setActionMessage(null);

    const result = await ApiService.reviewKyc(currentStaff, kycId, status, reason);
    setActionLoadingId(null);

    if (result.success) {
      setActionMessage({
        type: 'success',
        text:
          status === 'APPROVED'
            ? `Phê duyệt thành công hồ sơ eKYC ${kycId}! Hạn mức người dùng đã được kích hoạt.`
            : `Đã từ chối hồ sơ eKYC ${kycId}.`,
      });
      loadData();
      if (onRefresh) onRefresh();
    } else {
      setActionMessage({ type: 'error', text: `${result.message}` });
    }
  };

  const handleExportKycCsv = () => {
    if (kycs.length === 0) {
      setActionMessage({ type: 'error', text: 'Không có hồ sơ eKYC để xuất CSV' });
      return;
    }
    const bom = '\ufeff';
    const header =
      'STT,Mã Hồ Sơ,Mã Khách Hàng,Loại Giấy Tờ,Số Giấy Tờ (CCCD),Trạng Thái,Cấp Độ KYC,Thời Gian Tạo\n';
    const rows = kycs
      .map(
        (k, idx) =>
          `${idx + 1},"${k.id}","${k.userId}","${k.documentType}","${k.documentNumber || ''}","${k.verificationStatus}","${k.currentKycTier || 'TIER_1'}","${k.createdAt || ''}"`
      )
      .join('\n');
    const blob = new Blob([bom + header + rows], { type: 'text/csv;charset=utf-8;' });
    const url = window.URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `bao_cao_ekyc_${new Date().toISOString().split('T')[0]}.csv`;
    document.body.appendChild(a);
    a.click();
    window.URL.revokeObjectURL(url);
    document.body.removeChild(a);
  };

  return (
    <SectionCard
      title="Quản trị & duyệt hồ sơ eKYC (Xác thực danh tính số)"
      description="Kiểm duyệt CCCD gắn chip và đối chiếu ảnh chân dung sinh trắc học theo chuẩn NHNN"
      icon={<ShieldCheck />}
      actions={
        <>
          <Button
            type="button"
            variant="outline"
            size="sm"
            onClick={handleExportKycCsv}
            disabled={loading || kycs.length === 0}
          >
            <Download />
            Xuất Báo Cáo eKYC (CSV)
          </Button>
          <Button type="button" variant="outline" size="sm" onClick={loadData} disabled={loading}>
            <RefreshCw className={loading ? 'animate-spin' : ''} />
            Làm mới
          </Button>
        </>
      }
    >
      <Tabs value={statusFilter} onValueChange={(v) => setStatusFilter(v as typeof statusFilter)}>
        <TabsList className="w-full flex-wrap sm:w-auto">
          <TabsTrigger value="ALL">Tất cả hồ sơ</TabsTrigger>
          <TabsTrigger value="PENDING">Chờ hậu kiểm (PENDING)</TabsTrigger>
          <TabsTrigger value="APPROVED">Đã duyệt (APPROVED)</TabsTrigger>
          <TabsTrigger value="REJECTED">Từ chối (REJECTED)</TabsTrigger>
        </TabsList>
      </Tabs>

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
        <StatCardTone
          label="Tổng hồ sơ hiển thị"
          value={`${kycs.length} hồ sơ`}
          tone="warning"
          icon={<UserCheck />}
        />
        <StatCard
          label="Loại giấy tờ"
          value="CCCD Gắn Chip / Hộ Chiếu"
          icon={<FileBadge />}
        />
        <StatCardTone
          label="Cấp bậc duyệt"
          value="TIER 2 (VERIFIED)"
          tone="positive"
          icon={<ShieldCheck />}
        />
      </div>

      {aiHealth || aiMetrics ? (
        <div className="flex flex-col gap-3 rounded-lg border bg-muted/20 p-4">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div className="flex items-center gap-2 font-semibold text-xs uppercase text-muted-foreground">
              <Cpu className="size-4 text-primary" />
              Giám sát Engine AI eKYC &amp; SLA ({aiHealth?.service || aiMetrics?.service || 'ekyc-service'})
            </div>
            <div className="flex flex-wrap gap-1.5">
              {aiHealth ? (
                <>
                  <StatusBadge
                    tone={aiHealth.aiStatus === 'SERVING' ? 'success' : 'warning'}
                    label={`AI: ${aiHealth.aiStatus}`}
                  />
                  <StatusBadge
                    tone="neutral"
                    label={aiHealth.provider}
                  />
                  <StatusBadge
                    tone={aiHealth.redisBacked ? 'success' : 'warning'}
                    label={aiHealth.redisBacked ? 'Redis Session: OK' : 'Local Fallback'}
                  />
                </>
              ) : null}
            </div>
          </div>

          <div className="grid grid-cols-1 gap-3 text-xs sm:grid-cols-2 lg:grid-cols-4">
            <div className="rounded-md border bg-background p-2.5">
              <div className="text-muted-foreground">Models đang nạp</div>
              <div className="mt-1 flex flex-wrap gap-1">
                {aiHealth?.loadedModels && aiHealth.loadedModels.length > 0 ? (
                  aiHealth.loadedModels.map((model) => (
                    <Badge key={model} variant="secondary" className="font-mono text-[10px]">
                      {model}
                    </Badge>
                  ))
                ) : (
                  <span className="font-mono text-muted-foreground">—</span>
                )}
              </div>
            </div>
            <div className="rounded-md border bg-background p-2.5">
              <div className="text-muted-foreground">Ngưỡng Face / TTL</div>
              <div className="mt-1 font-mono font-semibold tabular-nums">
                {aiHealth ? `${aiHealth.faceMatchThreshold} • ${aiHealth.sessionTtlSeconds}s` : '—'}
              </div>
            </div>
            <div className="rounded-md border bg-background p-2.5">
              <div className="flex items-center gap-1 text-muted-foreground">
                <Activity className="size-3.5" /> Quyết định (Window {aiMetrics?.windowSize ?? 0})
              </div>
              <div className="mt-1 font-mono text-[11px] tabular-nums">
                {aiMetrics
                  ? `Duyệt: ${aiMetrics.decisions.approved} (Auto ${aiMetrics.decisions.autoApproved}) • Chờ: ${aiMetrics.decisions.manualReview} • Từ chối: ${aiMetrics.decisions.rejected}`
                  : '—'}
              </div>
            </div>
            <div className="rounded-md border bg-background p-2.5">
              <div className="text-muted-foreground">Độ trễ SLA (P50 / P95 / Max)</div>
              <div className="mt-1 font-mono font-semibold tabular-nums">
                {aiMetrics
                  ? `${aiMetrics.latencyMs.p50} / ${aiMetrics.latencyMs.p95} / ${aiMetrics.latencyMs.max} ms (Breaches: ${aiMetrics.latencyMs.slaBreaches})`
                  : '—'}
              </div>
            </div>
          </div>
        </div>
      ) : null}

      {actionMessage ? (
        actionMessage.type === 'error' ? (
          <ErrorAlert>{actionMessage.text}</ErrorAlert>
        ) : (
          <Alert>
            <CheckCircle2 className="text-emerald-600 dark:text-emerald-400" />
            <AlertDescription>{actionMessage.text}</AlertDescription>
          </Alert>
        )
      ) : null}

      {loading && kycs.length === 0 ? (
        <div className="flex flex-col gap-2">
          {Array.from({ length: 4 }).map((_, i) => (
            <Skeleton key={i} className="h-12 w-full" />
          ))}
        </div>
      ) : kycs.length === 0 ? (
        <EmptyState
          icon={<UserCheck />}
          message="Không có hồ sơ eKYC nào đang chờ duyệt"
          hint="Mọi yêu cầu xác minh danh tính khách hàng đã được kiểm duyệt đầy đủ."
        />
      ) : (
        <Table className="text-xs">
          <TableHeader>
            <TableRow>
              <TableHead>Mã eKYC</TableHead>
              <TableHead>User ID</TableHead>
              <TableHead>Giấy tờ</TableHead>
              <TableHead>Điểm AI / Trạng thái</TableHead>
              <TableHead>Hình ảnh</TableHead>
              <TableHead>Thời gian gửi</TableHead>
              <TableHead className="text-right">Thao tác</TableHead>
            </TableRow>
          </TableHeader>
          <TableBody>
            {kycs.map((kyc) => (
              <TableRow key={kyc.id}>
                <TableCell className="whitespace-nowrap font-mono font-semibold" title={kyc.id}>
                  {kyc.id.substring(0, 8)}...
                </TableCell>
                <TableCell>
                  <div className="max-w-[140px] truncate font-mono font-medium" title={kyc.userId}>
                    {kyc.userId}
                  </div>
                  <div className="text-muted-foreground text-[11px]">
                    Cấp: {kyc.currentKycTier || 'UNVERIFIED'}
                  </div>
                </TableCell>
                <TableCell>
                  <Badge variant="outline" className="font-mono text-[11px]">
                    {kyc.documentType || 'CCCD'}
                  </Badge>
                  <div className="mt-1 font-mono font-semibold tracking-wide">
                    {kyc.documentNumber || 'N/A'}
                  </div>
                </TableCell>
                <TableCell className="whitespace-nowrap">
                  <StatusBadge status={kyc.verificationStatus} />
                  {kyc.livenessScore !== undefined || kyc.faceSimilarity !== undefined ? (
                    <div className="mt-1 font-mono text-muted-foreground text-[11px]">
                      L:{kyc.livenessScore !== undefined ? `${(kyc.livenessScore * 100).toFixed(0)}%` : '—'} • F:
                      {kyc.faceSimilarity !== undefined ? `${(kyc.faceSimilarity * 100).toFixed(0)}%` : '—'}
                    </div>
                  ) : null}
                </TableCell>
                <TableCell className="whitespace-nowrap">
                  <Button type="button" variant="outline" size="xs" onClick={() => setSelectedKyc(kyc)}>
                    <Eye />
                    Xem chi tiết
                  </Button>
                </TableCell>
                <TableCell className="whitespace-nowrap text-muted-foreground">
                  {new Date(kyc.createdAt).toLocaleString('vi-VN')}
                </TableCell>
                <TableCell className="whitespace-nowrap text-right">
                  {kyc.verificationStatus === 'PENDING' ? (
                    <div className="inline-flex gap-1.5">
                      <Button
                        type="button"
                        size="xs"
                        onClick={() => setReviewTarget({ kycId: kyc.id, status: 'APPROVED' })}
                        disabled={actionLoadingId === kyc.id}
                      >
                        <CheckCircle2 />
                        Duyệt
                      </Button>
                      <Button
                        type="button"
                        variant="destructive"
                        size="xs"
                        onClick={() => setReviewTarget({ kycId: kyc.id, status: 'REJECTED' })}
                        disabled={actionLoadingId === kyc.id}
                      >
                        <XCircle />
                        Từ chối
                      </Button>
                    </div>
                  ) : (
                    <span className="text-muted-foreground text-xs font-medium">
                      {kyc.decision || kyc.verificationStatus}
                    </span>
                  )}
                </TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
      )}

      {/* Modal Detail View */}
      <Dialog open={Boolean(selectedKyc)} onOpenChange={(open) => { if (!open) setSelectedKyc(null); }}>
        <DialogContent className="max-h-[90vh] max-w-2xl overflow-y-auto sm:max-w-2xl">
          <DialogHeader>
            <DialogTitle>Chi Tiết Hồ Sơ eKYC #{selectedKyc?.id.substring(0, 8)}</DialogTitle>
            <DialogDescription>
              Đối chiếu thông tin giấy tờ định danh và ảnh sinh trắc học từ ekyc-service
            </DialogDescription>
          </DialogHeader>

          {selectedKyc ? (
            <div className="flex flex-col gap-4">
              <div className="grid grid-cols-1 gap-2 rounded-lg border bg-muted/40 p-3 text-sm sm:grid-cols-2">
                <div>
                  <span className="text-muted-foreground">User ID:</span>{' '}
                  <span className="font-mono font-medium">{selectedKyc.userId}</span>
                </div>
                <div>
                  <span className="text-muted-foreground">Loại giấy tờ:</span>{' '}
                  <span className="font-medium">{selectedKyc.documentType}</span>
                </div>
                <div>
                  <span className="text-muted-foreground">Số CCCD/Hộ chiếu:</span>{' '}
                  <span className="font-mono font-medium">{selectedKyc.documentNumber}</span>
                </div>
                <div>
                  <span className="text-muted-foreground">Thời gian gửi:</span>{' '}
                  <span>{new Date(selectedKyc.createdAt).toLocaleString('vi-VN')}</span>
                </div>
              </div>

              <div className="grid grid-cols-2 gap-3 sm:grid-cols-4">
                <div className="rounded-lg border p-2.5 text-center">
                  <div className="mb-1.5 text-[11px] font-semibold text-muted-foreground">ẢNH CHIP CCCD (DG2)</div>
                  {renderKycSlot(chipPhotoDataUri, 'Ảnh chip CCCD')}
                </div>
                <div className="rounded-lg border p-2.5 text-center">
                  <div className="mb-1.5 text-[11px] font-semibold text-muted-foreground">MẶT TRƯỚC CCCD</div>
                  {renderKycSlot(kycImages.front, 'Mặt trước CCCD')}
                </div>
                <div className="rounded-lg border p-2.5 text-center">
                  <div className="mb-1.5 text-[11px] font-semibold text-muted-foreground">MẶT SAU CCCD</div>
                  {renderKycSlot(kycImages.back, 'Mặt sau CCCD')}
                </div>
                <div className="rounded-lg border p-2.5 text-center">
                  <div className="mb-1.5 text-[11px] font-semibold text-muted-foreground">CHÂN DUNG (SELFIE)</div>
                  {renderKycSlot(kycImages.face, 'Ảnh chân dung')}
                </div>
              </div>
            </div>
          ) : null}

          <DialogFooter>
            <Button type="button" variant="outline" onClick={() => setSelectedKyc(null)}>
              Đóng
            </Button>
            {selectedKyc ? (
              <Button
                type="button"
                onClick={() => {
                  const id = selectedKyc.id;
                  setSelectedKyc(null);
                  setReviewTarget({ kycId: id, status: 'APPROVED' });
                }}
              >
                Phê duyệt eKYC
              </Button>
            ) : null}
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <ConfirmDialog
        open={Boolean(reviewTarget)}
        onOpenChange={(open) => { if (!open) setReviewTarget(null); }}
        onConfirm={confirmReview}
        title={reviewTarget?.status === 'APPROVED' ? 'Phê duyệt hồ sơ eKYC' : 'Từ chối hồ sơ eKYC'}
        description={
          reviewTarget?.status === 'APPROVED'
            ? `Xác nhận phê duyệt hồ sơ eKYC ${reviewTarget.kycId}? Người dùng sẽ được nâng cấp hạn mức giao dịch.`
            : `Nhập lý do từ chối hồ sơ eKYC ${reviewTarget?.kycId} (ví dụ: Ảnh CCCD bị mờ / Chân dung không khớp).`
        }
        confirmLabel={reviewTarget?.status === 'APPROVED' ? 'Phê duyệt' : 'Từ chối hồ sơ'}
        destructive={reviewTarget?.status === 'REJECTED'}
        prompt={
          reviewTarget?.status === 'REJECTED'
            ? {
                label: 'Lý do từ chối',
                defaultValue: 'Ảnh giấy tờ tùy thân không rõ thông tin bảo mật',
                placeholder: 'Nhập lý do từ chối hồ sơ eKYC...',
              }
            : undefined
        }
      />
    </SectionCard>
  );
}
