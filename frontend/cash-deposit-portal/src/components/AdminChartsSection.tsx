import React, { useMemo, useState } from 'react';
import {
  Bar,
  BarChart,
  CartesianGrid,
  Cell,
  LabelList,
  Pie,
  PieChart,
  ReferenceLine,
  XAxis,
  YAxis,
} from 'recharts';
import {
  Activity,
  AlertTriangle,
  BarChart3,
  PieChart as PieChartIcon,
  ScanFace,
  Server,
  ShieldCheck,
  Users,
} from 'lucide-react';
import {
  AdminAccount,
  DisputeCase,
  EkycAiHealth,
  EkycAiMetrics,
  KycApplication,
  NotificationDlqStats,
  ResilienceDashboardData,
  StaffMember,
} from '../types';
import {
  ChartConfig,
  ChartContainer,
  ChartTooltip,
  ChartTooltipContent,
} from '@/components/ui/chart';
import { SectionCard } from '@/components/shared/SectionCard';
import { StatCard, StatCardTone } from '@/components/shared/StatCard';

const PIE_PALETTE = [
  '#0ea5e9', // sky
  '#10b981', // emerald
  '#f59e0b', // amber
  '#6366f1', // indigo
  '#f43f5e', // rose
  '#64748b', // slate
];

const TX_TYPE_LABELS: Record<string, string> = {
  TRANSFER: 'Chuyển khoản',
  TRANSFER_OUT: 'Chuyển khoản đi',
  TRANSFER_IN: 'Chuyển khoản đến',
  P2P_TRANSFER: 'Chuyển tiền P2P',
  SWIFT_TRANSFER: 'Chuyển tiền SWIFT',
  CASH_DEPOSIT: 'Nạp tiền quầy',
  DEPOSIT: 'Nạp tiền',
  WITHDRAW: 'Rút tiền',
  BILL_PAYMENT: 'Thanh toán hóa đơn',
  QR_PAYMENT: 'Thanh toán QR',
  MOBILE_TOPUP: 'Nạp điện thoại',
  SAVINGS_DEPOSIT: 'Gửi tiết kiệm',
  LOAN_DISBURSEMENT: 'Giải ngân vay',
  LOAN_REPAYMENT: 'Thu nợ vay',
  LOAN_EARLY_SETTLEMENT: 'Tất toán khoản vay',
  REVERSAL: 'Đảo bút toán',
  REVERSED: 'Hoàn / Đảo GD',
  OTHER: 'Khác',
};

function formatCompactVnd(amount: number): string {
  if (amount >= 1_000_000_000) return `${(amount / 1_000_000_000).toFixed(1)} tỷ`;
  if (amount >= 1_000_000) return `${(amount / 1_000_000).toFixed(1)} tr`;
  if (amount >= 1_000) return `${(amount / 1_000).toFixed(0)} k`;
  return String(Math.round(amount));
}

function getStringField(record: Record<string, unknown>, keys: string[], fallback: string): string {
  for (const key of keys) {
    const val = record[key];
    if (typeof val === 'string' && val.trim()) return val.trim().toUpperCase();
  }
  return fallback;
}

function getNumericField(record: Record<string, unknown>, keys: string[]): number {
  for (const key of keys) {
    const val = record[key];
    if (typeof val === 'number' && Number.isFinite(val)) return val;
    if (typeof val === 'string' && val.trim() && Number.isFinite(Number(val))) return Number(val);
  }
  return 0;
}

export interface AdminChartsSectionProps {
  transactions: Array<Record<string, unknown>>;
  transactionTotalCount: number;
  amlAlerts: unknown[];
  scheduledTransfers: Array<Record<string, unknown>>;
  disputes: DisputeCase[];
  supportTickets: unknown[];
  vaultTransfers: unknown[];
  staffMembers: StaffMember[];
  eodBalanced?: boolean;
  eodReadyToClose?: boolean;
  eodMakerCheckerPending?: number;
  eodOutboxPending?: number;
  resilience?: ResilienceDashboardData;
  ekycHealth?: EkycAiHealth | null;
  ekycMetrics?: EkycAiMetrics | null;
  kycApplications?: KycApplication[];
  adminAccounts?: AdminAccount[];
  notificationDlq?: NotificationDlqStats;
}

const txVolumeChartConfig = {
  count: {
    label: 'Số giao dịch',
    color: '#0ea5e9',
  },
} satisfies ChartConfig;

const opsBarChartConfig = {
  value: {
    label: 'Giá trị',
    color: '#10b981',
  },
} satisfies ChartConfig;

const faceMatchChartConfig = {
  similarityPct: {
    label: 'Tỷ lệ giống khuôn mặt (%)',
    color: '#0ea5e9',
  },
  livenessPct: {
    label: 'Độ sống thực Liveness (%)',
    color: '#10b981',
  },
} satisfies ChartConfig;

const accountBarChartConfig = {
  value: {
    label: 'Giá trị (VND)',
    color: '#6366f1',
  },
} satisfies ChartConfig;

const KYC_STATUS_LABELS: Record<string, string> = {
  APPROVED: 'Đã duyệt',
  AUTO_APPROVED: 'Tự động duyệt',
  VERIFIED: 'Đã xác thực',
  PENDING: 'Chờ duyệt',
  MANUAL_REVIEW: 'Chờ hậu kiểm',
  REJECTED: 'Từ chối',
};

const KYC_TIER_LABELS: Record<string, string> = {
  TIER_0: 'Cấp 0 (Chưa định danh)',
  TIER_1: 'Cấp 1 (Cơ bản)',
  TIER_2: 'Cấp 2 (CCCD / eKYC)',
  TIER_3: 'Cấp 3 (Sinh trắc học)',
  VERIFIED_BIOMETRIC: 'Đã xác thực sinh trắc học',
  BASIC: 'Cơ bản',
};

const ACCOUNT_STATUS_LABELS: Record<string, string> = {
  ACTIVE: 'Đang hoạt động',
  LOCKED: 'Đang tạm khóa',
  FROZEN: 'Đang phong tỏa',
  CLOSED: 'Đã đóng',
};

function toPct(score?: number | null): number | null {
  if (typeof score !== 'number' || !Number.isFinite(score)) return null;
  const pct = score <= 1 ? score * 100 : score;
  return Math.round(pct * 10) / 10;
}

function EmptyChartState({ message }: { message: string }) {
  return (
    <div className="flex h-56 items-center justify-center rounded-lg border border-dashed bg-muted/20 px-4 text-center text-muted-foreground text-xs">
      {message}
    </div>
  );
}

export function AdminChartsSection({
  transactions,
  transactionTotalCount,
  amlAlerts,
  scheduledTransfers,
  disputes,
  supportTickets,
  vaultTransfers,
  staffMembers,
  eodBalanced,
  eodReadyToClose,
  eodMakerCheckerPending = 0,
  eodOutboxPending = 0,
  resilience,
  ekycHealth,
  ekycMetrics,
  kycApplications = [],
  adminAccounts = [],
  notificationDlq,
}: AdminChartsSectionProps) {
  const [opsPieMode, setOpsPieMode] = useState<'STAFF' | 'EKYC' | 'CASES'>('STAFF');
  const [opsBarMode, setOpsBarMode] = useState<'BRANCH' | 'SLA'>('BRANCH');
  const [accountBarMode, setAccountBarMode] = useState<'BALANCE' | 'VOLUME'>('BALANCE');
  const [accountPieMode, setAccountPieMode] = useState<'KYC_TIER' | 'STATUS'>('KYC_TIER');

  // 1. Thống kê giao dịch theo loại & trạng thái
  const txStats = useMemo(() => {
    const typeMap = new Map<string, { rawType: string; name: string; count: number; volume: number }>();
    let completed = 0;
    let failedOrReversed = 0;

    for (const item of transactions) {
      const rawType = getStringField(item, ['transactionType', 'type', 'category'], 'OTHER');
      const status = getStringField(item, ['status'], 'UNKNOWN');
      const amount = getNumericField(item, ['amount', 'totalAmount']);

      if (['COMPLETED', 'SUCCESS', 'POSTED'].includes(status)) completed += 1;
      else if (['FAILED', 'REVERSED', 'REJECTED'].includes(status)) failedOrReversed += 1;

      const existing = typeMap.get(rawType) ?? {
        rawType,
        name: TX_TYPE_LABELS[rawType] ?? rawType,
        count: 0,
        volume: 0,
      };
      existing.count += 1;
      existing.volume += amount;
      typeMap.set(rawType, existing);
    }

    const sorted = Array.from(typeMap.values()).sort((a, b) => b.count - a.count);
    const topFive = sorted.slice(0, 5);
    const rest = sorted.slice(5);
    if (rest.length > 0) {
      const otherAgg = rest.reduce(
        (acc, cur) => ({
          rawType: 'OTHER',
          name: 'Khác',
          count: acc.count + cur.count,
          volume: acc.volume + cur.volume,
        }),
        { rawType: 'OTHER', name: 'Khác', count: 0, volume: 0 }
      );
      topFive.push(otherAgg);
    }

    const byType = topFive.map((entry, idx) => ({
      ...entry,
      fill: PIE_PALETTE[idx % PIE_PALETTE.length],
    }));

    const totalInPage = transactions.length;
    return { byType, completed, failedOrReversed, totalInPage };
  }, [transactions]);

  const txPieConfig = useMemo<ChartConfig>(() => {
    const cfg: ChartConfig = {};
    txStats.byType.forEach((item) => {
      cfg[item.rawType] = { label: item.name, color: item.fill };
    });
    return cfg;
  }, [txStats.byType]);

  // 2. Biểu đồ tròn đa chế độ: Nhân sự IAM / AI eKYC / Tra soát & Ticket
  const opsPieData = useMemo(() => {
    if (opsPieMode === 'STAFF') {
      const roleCounts = new Map<string, number>();
      for (const m of staffMembers) {
        const role = (m.role || 'TELLER').toUpperCase();
        roleCounts.set(role, (roleCounts.get(role) ?? 0) + 1);
      }
      const roleLabels: Record<string, string> = {
        TELLER: 'Giao dịch viên',
        MANAGER: 'Kiểm soát / QL',
        ADMIN: 'Quản trị viên',
      };
      return Array.from(roleCounts.entries()).map(([role, value], idx) => ({
        key: role,
        name: roleLabels[role] ?? role,
        value,
        fill: PIE_PALETTE[idx % PIE_PALETTE.length],
      }));
    }

    if (opsPieMode === 'EKYC') {
      if (!ekycMetrics) return [];
      const { approved, autoApproved, manualReview, rejected } = ekycMetrics.decisions;
      const manualApproved = Math.max(0, approved - autoApproved);
      return [
        { key: 'AUTO', name: 'Duyệt tự động', value: autoApproved, fill: '#10b981' },
        { key: 'MANUAL_OK', name: 'Duyệt thủ công', value: manualApproved, fill: '#0ea5e9' },
        { key: 'REVIEW', name: 'Chờ hậu kiểm', value: manualReview, fill: '#f59e0b' },
        { key: 'REJECTED', name: 'Từ chối', value: rejected, fill: '#f43f5e' },
      ].filter((d) => d.value > 0);
    }

    // CASES: Disputes + Support Tickets
    let openCount = 0;
    let resolvedCount = 0;
    let rejectedOrClosed = 0;

    for (const d of disputes) {
      const st = (d.status || '').toUpperCase();
      if (['OPEN', 'UNDER_REVIEW', 'PENDING'].includes(st)) openCount += 1;
      else if (['REFUNDED', 'RESOLVED', 'APPROVED'].includes(st)) resolvedCount += 1;
      else rejectedOrClosed += 1;
    }

    for (const t of supportTickets) {
      if (!t || typeof t !== 'object') continue;
      const st = getStringField(t as Record<string, unknown>, ['status'], 'OPEN');
      if (['OPEN', 'IN_PROGRESS', 'PENDING'].includes(st)) openCount += 1;
      else if (['RESOLVED'].includes(st)) resolvedCount += 1;
      else rejectedOrClosed += 1;
    }

    return [
      { key: 'OPEN', name: 'Đang chờ xử lý', value: openCount, fill: '#f59e0b' },
      { key: 'RESOLVED', name: 'Đã giải quyết / Hoàn', value: resolvedCount, fill: '#10b981' },
      { key: 'CLOSED', name: 'Đã đóng / Từ chối', value: rejectedOrClosed, fill: '#64748b' },
    ].filter((d) => d.value > 0);
  }, [opsPieMode, staffMembers, ekycMetrics, disputes, supportTickets]);

  const opsPieTotal = useMemo(() => opsPieData.reduce((acc, d) => acc + d.value, 0), [opsPieData]);

  const opsPieConfig = useMemo<ChartConfig>(() => {
    const cfg: ChartConfig = {};
    opsPieData.forEach((item) => {
      cfg[item.key] = { label: item.name, color: item.fill };
    });
    return cfg;
  }, [opsPieData]);

  // 3. Biểu đồ cột: Phân bổ theo Chi nhánh hoặc SLA Hạ tầng & AI
  const opsBarData = useMemo<
    Array<{ name: string; value: number; staffCount?: number; vaultCount?: number; unit?: string }>
  >(() => {
    if (opsBarMode === 'BRANCH') {
      const branchMap = new Map<string, { label: string; staffCount: number; vaultCount: number }>();
      for (const m of staffMembers) {
        const b = m.branchId || 'UNKNOWN';
        const cur = branchMap.get(b) ?? { label: b, staffCount: 0, vaultCount: 0 };
        cur.staffCount += 1;
        branchMap.set(b, cur);
      }
      for (const v of vaultTransfers) {
        if (!v || typeof v !== 'object') continue;
        const b = getStringField(v as Record<string, unknown>, ['fromBranchId', 'toBranchId', 'branchId'], 'BR_Q1');
        const cur = branchMap.get(b) ?? { label: b, staffCount: 0, vaultCount: 0 };
        cur.vaultCount += 1;
        branchMap.set(b, cur);
      }
      return Array.from(branchMap.values()).map((entry) => ({
        name: entry.label,
        value: entry.staffCount + entry.vaultCount,
        staffCount: entry.staffCount,
        vaultCount: entry.vaultCount,
      }));
    }

    // SLA & Hàng đợi
    const items: Array<{ name: string; value: number; unit: string }> = [];
    if (ekycMetrics) {
      items.push(
        { name: 'eKYC P50 (ms)', value: Math.round(ekycMetrics.latencyMs.p50), unit: 'ms' },
        { name: 'eKYC P95 (ms)', value: Math.round(ekycMetrics.latencyMs.p95), unit: 'ms' },
        { name: 'eKYC Max (ms)', value: Math.round(ekycMetrics.latencyMs.max), unit: 'ms' }
      );
    }
    if (resilience?.database) {
      items.push({
        name: 'DB Active Conn',
        value: resilience.database.activeConnections ?? 0,
        unit: 'conn',
      });
    }
    if (notificationDlq) {
      const dlqCount =
        (notificationDlq as NotificationDlqStats & { dlqMessageCount?: number }).dlqMessageCount ??
        notificationDlq.messageCount ??
        0;
      items.push(
        { name: 'Main Queue', value: notificationDlq.mainQueueMessageCount ?? 0, unit: 'msg' },
        { name: 'DLQ Lỗi', value: dlqCount, unit: 'msg' }
      );
    }
    return items;
  }, [opsBarMode, staffMembers, vaultTransfers, ekycMetrics, resilience, notificationDlq]);

  // 4. Phân tích Nhận diện khuôn mặt & Sinh trắc học (eKYC)
  const faceThresholdPct = useMemo(() => {
    const raw = ekycHealth?.faceMatchThreshold;
    if (typeof raw === 'number' && Number.isFinite(raw)) {
      return raw <= 1 ? Math.round(raw * 100) : Math.round(raw);
    }
    return 60;
  }, [ekycHealth]);

  const faceScoreProfiles = useMemo(() => {
    return kycApplications
      .map((app) => {
        const similarityPct = toPct(app.faceSimilarity);
        const livenessPct = toPct(app.livenessScore);
        if (similarityPct === null && livenessPct === null) return null;
        const ocrName =
          typeof app.ocrExtractedData?.fullName === 'string'
            ? app.ocrExtractedData.fullName
            : typeof app.ocrExtractedData?.name === 'string'
              ? app.ocrExtractedData.name
              : '';
        const shortName = (ocrName || app.userId || app.id || 'Khách hàng').trim();
        const displayName = shortName.length > 16 ? `${shortName.slice(0, 14)}…` : shortName;
        const statusUpper = (app.verificationStatus || 'PENDING').toUpperCase();
        return {
          id: app.id,
          fullName: ocrName || app.userId || app.id,
          name: displayName,
          similarityPct: similarityPct ?? 0,
          livenessPct: livenessPct ?? 0,
          hasSimilarity: similarityPct !== null,
          hasLiveness: livenessPct !== null,
          statusLabel: KYC_STATUS_LABELS[statusUpper] ?? statusUpper,
          passedThreshold: similarityPct !== null ? similarityPct >= faceThresholdPct : null,
        };
      })
      .filter((x): x is NonNullable<typeof x> => x !== null)
      .slice(0, 10);
  }, [kycApplications, faceThresholdPct]);

  const faceSummary = useMemo(() => {
    const simVals = faceScoreProfiles.filter((p) => p.hasSimilarity).map((p) => p.similarityPct);
    const liveVals = faceScoreProfiles.filter((p) => p.hasLiveness).map((p) => p.livenessPct);
    const avgSim = simVals.length > 0 ? Math.round((simVals.reduce((a, b) => a + b, 0) / simVals.length) * 10) / 10 : null;
    const avgLive = liveVals.length > 0 ? Math.round((liveVals.reduce((a, b) => a + b, 0) / liveVals.length) * 10) / 10 : null;
    const passedCount = faceScoreProfiles.filter((p) => p.passedThreshold === true).length;
    return { avgSim, avgLive, passedCount, scoredCount: faceScoreProfiles.length, totalApps: kycApplications.length };
  }, [faceScoreProfiles, kycApplications.length]);

  const faceDecisionPie = useMemo(() => {
    if (ekycMetrics && (ekycMetrics.decisions.approved + ekycMetrics.decisions.manualReview + ekycMetrics.decisions.rejected) > 0) {
      const { approved, autoApproved, manualReview, rejected } = ekycMetrics.decisions;
      const manualApproved = Math.max(0, approved - autoApproved);
      return [
        { key: 'AUTO', name: 'Tự động duyệt khuôn mặt', value: autoApproved, fill: '#10b981' },
        { key: 'MANUAL_OK', name: 'Duyệt thủ công', value: manualApproved, fill: '#0ea5e9' },
        { key: 'REVIEW', name: 'Chờ hậu kiểm', value: manualReview, fill: '#f59e0b' },
        { key: 'REJECTED', name: 'Từ chối / Không khớp', value: rejected, fill: '#f43f5e' },
      ].filter((d) => d.value > 0);
    }

    const counts = new Map<string, number>();
    for (const app of kycApplications) {
      const st = (app.verificationStatus || 'PENDING').toUpperCase();
      counts.set(st, (counts.get(st) ?? 0) + 1);
    }
    return Array.from(counts.entries()).map(([st, value], idx) => ({
      key: st,
      name: KYC_STATUS_LABELS[st] ?? st,
      value,
      fill: PIE_PALETTE[idx % PIE_PALETTE.length],
    }));
  }, [ekycMetrics, kycApplications]);

  const faceDecisionTotal = useMemo(() => faceDecisionPie.reduce((acc, d) => acc + d.value, 0), [faceDecisionPie]);

  const faceDecisionConfig = useMemo<ChartConfig>(() => {
    const cfg: ChartConfig = {};
    faceDecisionPie.forEach((d) => {
      cfg[d.key] = { label: d.name, color: d.fill };
    });
    return cfg;
  }, [faceDecisionPie]);

  // 5. Phân tích Từng Tài khoản Khách hàng (Số dư & Giao dịch theo từng tài khoản)
  const accountLookup = useMemo(() => {
    const map = new Map<string, AdminAccount>();
    for (const acc of adminAccounts) {
      if (acc.walletId) map.set(acc.walletId, acc);
      if (acc.id) map.set(acc.id, acc);
      if (acc.accountNumber) map.set(acc.accountNumber, acc);
    }
    return map;
  }, [adminAccounts]);

  const perAccountBarData = useMemo(() => {
    if (accountBarMode === 'BALANCE') {
      return [...adminAccounts]
        .sort((a, b) => (b.balance || 0) - (a.balance || 0))
        .slice(0, 8)
        .map((acc) => {
          const suffix = (acc.accountNumber || acc.walletId || '').slice(-4);
          const owner = (acc.customerName || 'Khách hàng').trim();
          const shortOwner = owner.length > 14 ? `${owner.slice(0, 12)}…` : owner;
          return {
            name: suffix ? `${shortOwner} (…${suffix})` : shortOwner,
            fullName: owner,
            accountNumber: acc.accountNumber || acc.walletId,
            value: Number(acc.balance || 0),
            txCount: 0,
            kycTier: KYC_TIER_LABELS[(acc.kycTier || '').toUpperCase()] ?? acc.kycTier ?? '—',
            statusLabel: ACCOUNT_STATUS_LABELS[(acc.status || '').toUpperCase()] ?? acc.status ?? '—',
            overdraftLimit: Number(acc.overdraftLimit || 0),
          };
        });
    }

    // Tổng hợp giá trị giao dịch phát sinh theo từng tài khoản từ dữ liệu giao dịch thật
    const volMap = new Map<string, { walletId: string; volume: number; txCount: number }>();
    for (const tx of transactions) {
      const amount = getNumericField(tx, ['amount', 'totalAmount']);
      const src = typeof tx.sourceWalletId === 'string' ? tx.sourceWalletId.trim() : '';
      const dst = typeof tx.targetWalletId === 'string' ? tx.targetWalletId.trim() : '';
      const ids = Array.from(new Set([src, dst].filter(Boolean)));
      for (const wid of ids) {
        const cur = volMap.get(wid) ?? { walletId: wid, volume: 0, txCount: 0 };
        cur.volume += amount;
        cur.txCount += 1;
        volMap.set(wid, cur);
      }
    }

    return Array.from(volMap.values())
      .sort((a, b) => b.volume - a.volume)
      .slice(0, 8)
      .map((entry) => {
        const acc = accountLookup.get(entry.walletId);
        const suffix = entry.walletId.slice(-4);
        const owner = (acc?.customerName || 'Tài khoản').trim();
        const shortOwner = owner.length > 14 ? `${owner.slice(0, 12)}…` : owner;
        return {
          name: `${shortOwner} (…${suffix})`,
          fullName: owner,
          accountNumber: acc?.accountNumber || entry.walletId,
          value: entry.volume,
          txCount: entry.txCount,
          kycTier: acc ? (KYC_TIER_LABELS[(acc.kycTier || '').toUpperCase()] ?? acc.kycTier ?? '—') : '—',
          statusLabel: acc ? (ACCOUNT_STATUS_LABELS[(acc.status || '').toUpperCase()] ?? acc.status ?? '—') : '—',
          overdraftLimit: Number(acc?.overdraftLimit || 0),
        };
      });
  }, [accountBarMode, adminAccounts, transactions, accountLookup]);

  const accountPieData = useMemo(() => {
    const counts = new Map<string, number>();
    for (const acc of adminAccounts) {
      const rawKey =
        accountPieMode === 'KYC_TIER'
          ? (acc.kycTier || 'TIER_1').toUpperCase()
          : (acc.status || 'ACTIVE').toUpperCase();
      counts.set(rawKey, (counts.get(rawKey) ?? 0) + 1);
    }
    return Array.from(counts.entries()).map(([key, value], idx) => ({
      key,
      name:
        accountPieMode === 'KYC_TIER'
          ? (KYC_TIER_LABELS[key] ?? key)
          : (ACCOUNT_STATUS_LABELS[key] ?? key),
      value,
      fill: PIE_PALETTE[idx % PIE_PALETTE.length],
    }));
  }, [adminAccounts, accountPieMode]);

  const accountPieConfig = useMemo<ChartConfig>(() => {
    const cfg: ChartConfig = {};
    accountPieData.forEach((d) => {
      cfg[d.key] = { label: d.name, color: d.fill };
    });
    return cfg;
  }, [accountPieData]);

  // 6. KPI summary metrics
  const microserviceEntries = resilience?.microservices ? Object.values(resilience.microservices) : [];
  const upServicesCount = microserviceEntries.filter((s) => s.status === 'UP').length;
  const totalServicesCount = microserviceEntries.length;
  const openRiskAndCases = amlAlerts.length + disputes.length;

  return (
    <div className="flex flex-col gap-4">
      {/* Dải KPI tổng quan vận hành */}
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
        <StatCard
          label="Tổng giao dịch hệ thống"
          value={new Intl.NumberFormat('vi-VN').format(transactionTotalCount)}
          hint={
            txStats.totalInPage > 0
              ? `${txStats.completed}/${txStats.totalInPage} thành công · ${scheduledTransfers.length} lệnh định kỳ`
              : `${scheduledTransfers.length} lệnh định kỳ đang theo dõi`
          }
          icon={<Activity />}
        />
        <StatCardTone
          label="Cảnh báo AML & Tra soát"
          value={openRiskAndCases}
          tone={openRiskAndCases > 0 ? 'warning' : 'positive'}
          hint={`${amlAlerts.length} cảnh báo AML · ${disputes.length} hồ sơ tra soát`}
          icon={<AlertTriangle />}
        />
        <StatCardTone
          label="Cổng khóa sổ EOD"
          value={eodReadyToClose ? 'Sẵn sàng' : eodBalanced ? 'Chờ duyệt' : 'Cần kiểm tra'}
          tone={eodReadyToClose ? 'positive' : 'warning'}
          hint={`MC chờ: ${eodMakerCheckerPending} · Outbox: ${eodOutboxPending}`}
          icon={<ShieldCheck />}
        />
        <StatCardTone
          label="Sức khỏe Microservices"
          value={totalServicesCount > 0 ? `${upServicesCount}/${totalServicesCount} UP` : resilience?.overallStatus || '—'}
          tone={
            totalServicesCount > 0 && upServicesCount === totalServicesCount
              ? 'positive'
              : totalServicesCount > 0
                ? 'warning'
                : 'default'
          }
          hint={
            resilience?.database
              ? `DB Pool: ${resilience.database.activeConnections}/${resilience.database.totalConnections} · Redis ${resilience.redis?.latencyMs ?? 0}ms`
              : `${staffMembers.length} cán bộ · ${vaultTransfers.length} lệnh CIT`
          }
          icon={<Server />}
        />
      </div>

      {/* Lưới 4 biểu đồ: 2 Biểu đồ Tròn + 2 Biểu đồ Cột */}
      <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
        {/* Biểu đồ Tròn 1: Cơ cấu giao dịch theo loại nghiệp vụ */}
        <SectionCard
          title="Cơ cấu giao dịch theo loại nghiệp vụ"
          description="Biểu đồ tròn tỷ trọng số lượng giao dịch trên trang dữ liệu hiện tại"
          icon={<PieChartIcon />}
          size="sm"
        >
          {txStats.byType.length === 0 ? (
            <EmptyChartState message="Chưa có dữ liệu giao dịch để vẽ biểu đồ tròn." />
          ) : (
            <div className="grid grid-cols-1 items-center gap-4 sm:grid-cols-[1fr_180px]">
              <ChartContainer className="aspect-auto h-56 w-full" config={txPieConfig}>
                <PieChart>
                  <ChartTooltip
                    content={
                      <ChartTooltipContent
                        formatter={(value, name) => (
                          <div className="flex w-full items-center justify-between gap-3">
                            <span>{name}</span>
                            <span className="font-mono font-semibold tabular-nums">{String(value)} GD</span>
                          </div>
                        )}
                      />
                    }
                  />
                  <Pie
                    data={txStats.byType}
                    dataKey="count"
                    nameKey="name"
                    innerRadius={52}
                    outerRadius={84}
                    paddingAngle={2}
                    isAnimationActive={false}
                  >
                    {txStats.byType.map((entry) => (
                      <Cell key={entry.rawType} fill={entry.fill} />
                    ))}
                  </Pie>
                </PieChart>
              </ChartContainer>
              <div className="flex flex-col gap-2 text-xs">
                <div className="border-b pb-1.5">
                  <div className="text-muted-foreground">Tổng mẫu phân tích</div>
                  <div className="font-semibold text-base tabular-nums">{txStats.totalInPage} giao dịch</div>
                </div>
                {txStats.byType.map((item) => {
                  const pct = txStats.totalInPage > 0 ? Math.round((item.count / txStats.totalInPage) * 100) : 0;
                  return (
                    <div key={item.rawType} className="flex items-center justify-between gap-2">
                      <div className="flex items-center gap-1.5 truncate">
                        <span
                          className="size-2.5 shrink-0 rounded-full"
                          style={{ backgroundColor: item.fill }}
                        />
                        <span className="truncate">{item.name}</span>
                      </div>
                      <span className="shrink-0 font-mono text-muted-foreground tabular-nums">
                        {item.count} ({pct}%)
                      </span>
                    </div>
                  );
                })}
              </div>
            </div>
          )}
        </SectionCard>

        {/* Biểu đồ Cột 1: Khối lượng giao dịch theo loại nghiệp vụ */}
        <SectionCard
          title="Khối lượng giao dịch theo nghiệp vụ"
          description="Biểu đồ cột số lượng giao dịch và tổng giá trị VND theo từng nhóm"
          icon={<BarChart3 />}
          size="sm"
        >
          {txStats.byType.length === 0 ? (
            <EmptyChartState message="Chưa có dữ liệu giao dịch để vẽ biểu đồ cột." />
          ) : (
            <ChartContainer className="aspect-auto h-56 w-full" config={txVolumeChartConfig}>
              <BarChart data={txStats.byType} margin={{ left: 4, right: 12, top: 24, bottom: 0 }}>
                <CartesianGrid vertical={false} strokeDasharray="3 3" />
                <XAxis
                  dataKey="name"
                  axisLine={false}
                  tickLine={false}
                  tickMargin={8}
                  tickFormatter={(v: string) => (v.length > 14 ? `${v.slice(0, 12)}…` : v)}
                />
                <YAxis axisLine={false} tickLine={false} allowDecimals={false} width={32} />
                <ChartTooltip
                  content={
                    <ChartTooltipContent
                      formatter={(value, _name, item) => {
                        const vol = (item?.payload as { volume?: number } | undefined)?.volume ?? 0;
                        return (
                          <div className="flex flex-col gap-0.5">
                            <span className="font-mono font-semibold tabular-nums">{String(value)} giao dịch</span>
                            {vol > 0 ? (
                              <span className="text-muted-foreground font-mono text-[11px] tabular-nums">
                                Giá trị: {formatCompactVnd(vol)} VND
                              </span>
                            ) : null}
                          </div>
                        );
                      }}
                    />
                  }
                />
                <Bar dataKey="count" fill="var(--color-count)" radius={6} maxBarSize={48} isAnimationActive={false}>
                  <LabelList
                    dataKey="count"
                    position="top"
                    offset={6}
                    className="fill-foreground text-xs font-semibold"
                  />
                </Bar>
              </BarChart>
            </ChartContainer>
          )}
        </SectionCard>

        {/* Biểu đồ Tròn 2: Phân bổ Nhân sự IAM / AI eKYC / Tra soát & Ticket */}
        <SectionCard
          title="Tỷ trọng Vận hành & Kiểm soát"
          description="Chuyển đổi góc nhìn giữa Nhân sự IAM, AI eKYC và Tra soát / Ticket"
          icon={<PieChartIcon />}
          size="sm"
          actions={
            <div className="inline-flex rounded-lg border bg-muted/40 p-0.5 text-[11px]">
              {(
                [
                  ['STAFF', 'Nhân sự'],
                  ['EKYC', 'AI eKYC'],
                  ['CASES', 'Tra soát'],
                ] as const
              ).map(([mode, label]) => (
                <button
                  key={mode}
                  type="button"
                  onClick={() => setOpsPieMode(mode)}
                  className={`rounded-md px-2 py-1 font-medium transition-colors ${
                    opsPieMode === mode
                      ? 'bg-background text-foreground shadow-xs'
                      : 'text-muted-foreground hover:text-foreground'
                  }`}
                >
                  {label}
                </button>
              ))}
            </div>
          }
        >
          {opsPieData.length === 0 ? (
            <EmptyChartState
              message={
                opsPieMode === 'EKYC'
                  ? 'Chưa có dữ liệu phiên eKYC từ ekyc-service.'
                  : opsPieMode === 'CASES'
                    ? 'Không có hồ sơ tra soát hoặc ticket hỗ trợ.'
                    : 'Chưa có dữ liệu danh bạ cán bộ.'
              }
            />
          ) : (
            <div className="grid grid-cols-1 items-center gap-4 sm:grid-cols-[1fr_180px]">
              <ChartContainer className="aspect-auto h-56 w-full" config={opsPieConfig}>
                <PieChart>
                  <ChartTooltip
                    content={
                      <ChartTooltipContent
                        formatter={(value, name) => (
                          <div className="flex w-full items-center justify-between gap-3">
                            <span>{name}</span>
                            <span className="font-mono font-semibold tabular-nums">{String(value)}</span>
                          </div>
                        )}
                      />
                    }
                  />
                  <Pie
                    data={opsPieData}
                    dataKey="value"
                    nameKey="name"
                    innerRadius={52}
                    outerRadius={84}
                    paddingAngle={2}
                    isAnimationActive={false}
                  >
                    {opsPieData.map((entry) => (
                      <Cell key={entry.key} fill={entry.fill} />
                    ))}
                  </Pie>
                </PieChart>
              </ChartContainer>
              <div className="flex flex-col gap-2 text-xs">
                <div className="border-b pb-1.5">
                  <div className="text-muted-foreground">Tổng số</div>
                  <div className="font-semibold text-base tabular-nums">{opsPieTotal}</div>
                </div>
                {opsPieData.map((item) => {
                  const pct = opsPieTotal > 0 ? Math.round((item.value / opsPieTotal) * 100) : 0;
                  return (
                    <div key={item.key} className="flex items-center justify-between gap-2">
                      <div className="flex items-center gap-1.5 truncate">
                        <span
                          className="size-2.5 shrink-0 rounded-full"
                          style={{ backgroundColor: item.fill }}
                        />
                        <span className="truncate">{item.name}</span>
                      </div>
                      <span className="shrink-0 font-mono text-muted-foreground tabular-nums">
                        {item.value} ({pct}%)
                      </span>
                    </div>
                  );
                })}
              </div>
            </div>
          )}
        </SectionCard>

        {/* Biểu đồ Cột 2: Phân bổ theo Chi nhánh hoặc SLA / Hàng đợi */}
        <SectionCard
          title="Phân bổ Chi nhánh & Hiệu năng SLA"
          description="Biểu đồ cột so sánh hoạt động chi nhánh và độ trễ / hàng đợi hệ thống"
          icon={<BarChart3 />}
          size="sm"
          actions={
            <div className="inline-flex rounded-lg border bg-muted/40 p-0.5 text-[11px]">
              {(
                [
                  ['BRANCH', 'Chi nhánh'],
                  ['SLA', 'SLA & Queue'],
                ] as const
              ).map(([mode, label]) => (
                <button
                  key={mode}
                  type="button"
                  onClick={() => setOpsBarMode(mode)}
                  className={`rounded-md px-2 py-1 font-medium transition-colors ${
                    opsBarMode === mode
                      ? 'bg-background text-foreground shadow-xs'
                      : 'text-muted-foreground hover:text-foreground'
                  }`}
                >
                  {label}
                </button>
              ))}
            </div>
          }
        >
          {opsBarData.length === 0 ? (
            <EmptyChartState message="Chưa có dữ liệu chi nhánh hoặc chỉ số SLA." />
          ) : (
            <ChartContainer className="aspect-auto h-56 w-full" config={opsBarChartConfig}>
              <BarChart data={opsBarData} margin={{ left: 4, right: 12, top: 24, bottom: 0 }}>
                <CartesianGrid vertical={false} strokeDasharray="3 3" />
                <XAxis dataKey="name" axisLine={false} tickLine={false} tickMargin={8} />
                <YAxis axisLine={false} tickLine={false} allowDecimals={false} width={36} />
                <ChartTooltip
                  content={
                    <ChartTooltipContent
                      formatter={(value, _name, item) => {
                        const payload = item?.payload as
                          | { staffCount?: number; vaultCount?: number; unit?: string }
                          | undefined;
                        if (opsBarMode === 'BRANCH' && payload) {
                          return (
                            <div className="flex flex-col gap-0.5 text-xs">
                              <span className="font-mono font-semibold tabular-nums">
                                {payload.staffCount ?? 0} cán bộ · {payload.vaultCount ?? 0} lệnh CIT
                              </span>
                            </div>
                          );
                        }
                        return (
                          <span className="font-mono font-semibold tabular-nums">
                            {String(value)} {payload?.unit || ''}
                          </span>
                        );
                      }}
                    />
                  }
                />
                <Bar dataKey="value" fill="var(--color-value)" radius={6} maxBarSize={48} isAnimationActive={false}>
                  <LabelList
                    dataKey="value"
                    position="top"
                    offset={6}
                    className="fill-foreground text-xs font-semibold"
                  />
                </Bar>
              </BarChart>
            </ChartContainer>
          )}
        </SectionCard>
      </div>

      {/* Nhóm biểu đồ 2: Phân tích Nhận diện khuôn mặt (eKYC) */}
      <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
        <SectionCard
          title="Nhận diện khuôn mặt: Tỷ lệ giống & Độ sống thực"
          description={`So sánh từng hồ sơ eKYC với ngưỡng chuẩn tối thiểu ${faceThresholdPct}%`}
          icon={<ScanFace />}
          size="sm"
          actions={
            <span className="font-mono text-[11px] text-muted-foreground tabular-nums">
              {faceSummary.scoredCount}/{faceSummary.totalApps} hồ sơ có điểm
            </span>
          }
        >
          {faceScoreProfiles.length === 0 ? (
            <EmptyChartState message="Chưa có hồ sơ eKYC nào ghi nhận điểm nhận diện khuôn mặt hoặc độ sống thực." />
          ) : (
            <div className="flex flex-col gap-3">
              <div className="grid grid-cols-3 gap-2 rounded-lg border bg-muted/20 p-2.5 text-xs">
                <div>
                  <div className="text-muted-foreground">Tỷ lệ giống TB</div>
                  <div className="font-semibold text-sm tabular-nums">
                    {faceSummary.avgSim !== null ? `${faceSummary.avgSim}%` : '—'}
                  </div>
                </div>
                <div>
                  <div className="text-muted-foreground">Độ sống thực TB</div>
                  <div className="font-semibold text-sm tabular-nums">
                    {faceSummary.avgLive !== null ? `${faceSummary.avgLive}%` : '—'}
                  </div>
                </div>
                <div>
                  <div className="text-muted-foreground">Đạt ngưỡng (≥{faceThresholdPct}%)</div>
                  <div className="font-semibold text-sm tabular-nums">
                    {faceSummary.passedCount}/{faceSummary.scoredCount} hồ sơ
                  </div>
                </div>
              </div>
              <ChartContainer className="aspect-auto h-56 w-full" config={faceMatchChartConfig}>
                <BarChart data={faceScoreProfiles} margin={{ left: 4, right: 12, top: 20, bottom: 0 }}>
                  <CartesianGrid vertical={false} strokeDasharray="3 3" />
                  <XAxis dataKey="name" axisLine={false} tickLine={false} tickMargin={8} />
                  <YAxis domain={[0, 100]} axisLine={false} tickLine={false} width={36} tickFormatter={(v) => `${v}%`} />
                  <ReferenceLine
                    y={faceThresholdPct}
                    stroke="#f59e0b"
                    strokeDasharray="4 4"
                    label={{ value: `Ngưỡng ${faceThresholdPct}%`, position: 'insideTopRight', fill: '#d97706', fontSize: 11 }}
                  />
                  <ChartTooltip
                    content={
                      <ChartTooltipContent
                        formatter={(value, name, item) => {
                          const p = item?.payload as { fullName?: string; statusLabel?: string } | undefined;
                          return (
                            <div className="flex flex-col gap-0.5 text-xs">
                              <span className="font-medium">{name}: <strong className="font-mono tabular-nums">{String(value)}%</strong></span>
                              {p?.statusLabel ? <span className="text-muted-foreground">Trạng thái: {p.statusLabel}</span> : null}
                            </div>
                          );
                        }}
                      />
                    }
                  />
                  <Bar dataKey="similarityPct" name="Tỷ lệ giống khuôn mặt" fill="var(--color-similarityPct)" radius={4} maxBarSize={32} isAnimationActive={false}>
                    <LabelList dataKey="similarityPct" position="top" formatter={(v: unknown) => `${v}%`} className="fill-foreground text-[11px] font-semibold" />
                  </Bar>
                  <Bar dataKey="livenessPct" name="Độ sống thực Liveness" fill="var(--color-livenessPct)" radius={4} maxBarSize={32} isAnimationActive={false}>
                    <LabelList dataKey="livenessPct" position="top" formatter={(v: unknown) => `${v}%`} className="fill-foreground text-[11px] font-semibold" />
                  </Bar>
                </BarChart>
              </ChartContainer>
            </div>
          )}
        </SectionCard>

        <SectionCard
          title="Kết quả xét duyệt nhận diện khuôn mặt"
          description="Tỷ trọng hồ sơ được duyệt tự động, hậu kiểm thủ công và từ chối"
          icon={<PieChartIcon />}
          size="sm"
        >
          {faceDecisionPie.length === 0 ? (
            <EmptyChartState message="Chưa có dữ liệu xét duyệt nhận diện khuôn mặt eKYC." />
          ) : (
            <div className="grid grid-cols-1 items-center gap-4 sm:grid-cols-[1fr_200px]">
              <ChartContainer className="aspect-auto h-56 w-full" config={faceDecisionConfig}>
                <PieChart>
                  <ChartTooltip
                    content={
                      <ChartTooltipContent
                        formatter={(value, name) => (
                          <div className="flex w-full items-center justify-between gap-3">
                            <span>{name}</span>
                            <span className="font-mono font-semibold tabular-nums">{String(value)} hồ sơ</span>
                          </div>
                        )}
                      />
                    }
                  />
                  <Pie
                    data={faceDecisionPie}
                    dataKey="value"
                    nameKey="name"
                    innerRadius={52}
                    outerRadius={84}
                    paddingAngle={2}
                    isAnimationActive={false}
                  >
                    {faceDecisionPie.map((entry) => (
                      <Cell key={entry.key} fill={entry.fill} />
                    ))}
                  </Pie>
                </PieChart>
              </ChartContainer>
              <div className="flex flex-col gap-2 text-xs">
                <div className="border-b pb-1.5">
                  <div className="text-muted-foreground">Tổng lượt đánh giá</div>
                  <div className="font-semibold text-base tabular-nums">{faceDecisionTotal} hồ sơ</div>
                </div>
                {faceDecisionPie.map((item) => {
                  const pct = faceDecisionTotal > 0 ? Math.round((item.value / faceDecisionTotal) * 100) : 0;
                  return (
                    <div key={item.key} className="flex items-center justify-between gap-2">
                      <div className="flex items-center gap-1.5 truncate">
                        <span className="size-2.5 shrink-0 rounded-full" style={{ backgroundColor: item.fill }} />
                        <span className="truncate">{item.name}</span>
                      </div>
                      <span className="shrink-0 font-mono text-muted-foreground tabular-nums">
                        {item.value} ({pct}%)
                      </span>
                    </div>
                  );
                })}
              </div>
            </div>
          )}
        </SectionCard>
      </div>

      {/* Nhóm biểu đồ 3: Phân tích Từng Tài khoản Khách hàng */}
      <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
        <SectionCard
          title="Phân tích từng tài khoản khách hàng"
          description="Hiển thị Top 8 tài khoản theo số dư hiện tại hoặc tổng giá trị giao dịch phát sinh"
          icon={<Users />}
          size="sm"
          actions={
            <div className="inline-flex rounded-lg border bg-muted/40 p-0.5 text-[11px]">
              {(
                [
                  ['BALANCE', 'Số dư tài khoản'],
                  ['VOLUME', 'Giao dịch phát sinh'],
                ] as const
              ).map(([mode, label]) => (
                <button
                  key={mode}
                  type="button"
                  onClick={() => setAccountBarMode(mode)}
                  className={`rounded-md px-2 py-1 font-medium transition-colors ${
                    accountBarMode === mode
                      ? 'bg-background text-foreground shadow-xs'
                      : 'text-muted-foreground hover:text-foreground'
                  }`}
                >
                  {label}
                </button>
              ))}
            </div>
          }
        >
          {perAccountBarData.length === 0 ? (
            <EmptyChartState message="Chưa có dữ liệu tài khoản hoặc giao dịch để phân tích từng tài khoản." />
          ) : (
            <ChartContainer className="aspect-auto h-60 w-full" config={accountBarChartConfig}>
              <BarChart data={perAccountBarData} margin={{ left: 8, right: 12, top: 24, bottom: 0 }}>
                <CartesianGrid vertical={false} strokeDasharray="3 3" />
                <XAxis
                  dataKey="name"
                  axisLine={false}
                  tickLine={false}
                  tickMargin={8}
                  tickFormatter={(v: string) => (v.length > 16 ? `${v.slice(0, 14)}…` : v)}
                />
                <YAxis
                  axisLine={false}
                  tickLine={false}
                  width={52}
                  tickFormatter={(v: number) => formatCompactVnd(v)}
                />
                <ChartTooltip
                  content={
                    <ChartTooltipContent
                      formatter={(value, _name, item) => {
                        const p = item?.payload as
                          | {
                              fullName?: string;
                              accountNumber?: string;
                              txCount?: number;
                              kycTier?: string;
                              statusLabel?: string;
                            }
                          | undefined;
                        return (
                          <div className="flex flex-col gap-0.5 text-xs">
                            <span className="font-semibold">{p?.fullName}</span>
                            <span className="font-mono text-[11px] text-muted-foreground">Số TK: {p?.accountNumber}</span>
                            <span className="font-mono font-semibold tabular-nums">
                              {new Intl.NumberFormat('vi-VN').format(Number(value))} VND
                            </span>
                            {accountBarMode === 'VOLUME' && p?.txCount ? (
                              <span className="text-muted-foreground">Số lượng: {p.txCount} giao dịch</span>
                            ) : null}
                            <span className="text-muted-foreground">
                              {p?.kycTier} · {p?.statusLabel}
                            </span>
                          </div>
                        );
                      }}
                    />
                  }
                />
                <Bar dataKey="value" fill="var(--color-value)" radius={6} maxBarSize={44} isAnimationActive={false}>
                  <LabelList
                    dataKey="value"
                    position="top"
                    offset={6}
                    formatter={(v: unknown) => formatCompactVnd(Number(v || 0))}
                    className="fill-foreground text-[11px] font-semibold"
                  />
                </Bar>
              </BarChart>
            </ChartContainer>
          )}
        </SectionCard>

        <SectionCard
          title="Cơ cấu tài khoản theo Hạng KYC & Trạng thái"
          description="Thống kê tỷ trọng toàn bộ tài khoản khách hàng đang quản lý"
          icon={<PieChartIcon />}
          size="sm"
          actions={
            <div className="inline-flex rounded-lg border bg-muted/40 p-0.5 text-[11px]">
              {(
                [
                  ['KYC_TIER', 'Hạng KYC'],
                  ['STATUS', 'Trạng thái TK'],
                ] as const
              ).map(([mode, label]) => (
                <button
                  key={mode}
                  type="button"
                  onClick={() => setAccountPieMode(mode)}
                  className={`rounded-md px-2 py-1 font-medium transition-colors ${
                    accountPieMode === mode
                      ? 'bg-background text-foreground shadow-xs'
                      : 'text-muted-foreground hover:text-foreground'
                  }`}
                >
                  {label}
                </button>
              ))}
            </div>
          }
        >
          {accountPieData.length === 0 ? (
            <EmptyChartState message="Chưa có dữ liệu danh sách tài khoản khách hàng." />
          ) : (
            <div className="grid grid-cols-1 items-center gap-4 sm:grid-cols-[1fr_200px]">
              <ChartContainer className="aspect-auto h-60 w-full" config={accountPieConfig}>
                <PieChart>
                  <ChartTooltip
                    content={
                      <ChartTooltipContent
                        formatter={(value, name) => (
                          <div className="flex w-full items-center justify-between gap-3">
                            <span>{name}</span>
                            <span className="font-mono font-semibold tabular-nums">{String(value)} tài khoản</span>
                          </div>
                        )}
                      />
                    }
                  />
                  <Pie
                    data={accountPieData}
                    dataKey="value"
                    nameKey="name"
                    innerRadius={52}
                    outerRadius={84}
                    paddingAngle={2}
                    isAnimationActive={false}
                  >
                    {accountPieData.map((entry) => (
                      <Cell key={entry.key} fill={entry.fill} />
                    ))}
                  </Pie>
                </PieChart>
              </ChartContainer>
              <div className="flex flex-col gap-2 text-xs">
                <div className="border-b pb-1.5">
                  <div className="text-muted-foreground">Tổng tài khoản</div>
                  <div className="font-semibold text-base tabular-nums">{adminAccounts.length} tài khoản</div>
                </div>
                {accountPieData.map((item) => {
                  const pct = adminAccounts.length > 0 ? Math.round((item.value / adminAccounts.length) * 100) : 0;
                  return (
                    <div key={item.key} className="flex items-center justify-between gap-2">
                      <div className="flex items-center gap-1.5 truncate">
                        <span className="size-2.5 shrink-0 rounded-full" style={{ backgroundColor: item.fill }} />
                        <span className="truncate">{item.name}</span>
                      </div>
                      <span className="shrink-0 font-mono text-muted-foreground tabular-nums">
                        {item.value} ({pct}%)
                      </span>
                    </div>
                  );
                })}
              </div>
            </div>
          )}
        </SectionCard>
      </div>
    </div>
  );
}
