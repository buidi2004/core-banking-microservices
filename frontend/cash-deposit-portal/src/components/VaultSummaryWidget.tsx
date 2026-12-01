import React from 'react';
import { VaultSummary } from '../types';
import { formatCurrency } from '../utils';
import { Briefcase, ShieldCheck, AlertTriangle, ArrowDownLeft, Scale, Building2, CheckCircle2, Clock, Download } from 'lucide-react';
import { cn } from 'cn';
import { Button } from '@/components/ui/button';
import { SectionCard } from '@/components/shared/SectionCard';
import { StatCard, StatCardTone } from '@/components/shared/StatCard';
import { StatusBadge } from '@/components/shared/StatusBadge';

interface VaultSummaryWidgetProps {
  summary: VaultSummary;
}

export function VaultSummaryWidget({ summary }: VaultSummaryWidgetProps) {
  const usagePct = ((summary.currentBalance / summary.maxLimit) * 100).toFixed(1);
  const pct = Math.min(100, parseFloat(usagePct));

  let badgeTone: 'success' | 'warning' | 'negative' = 'success';
  let badgeText = 'KÉT QUẦY AN TOÀN';
  let BadgeIcon = ShieldCheck;

  if (pct > 90) {
    badgeTone = 'negative';
    badgeText = 'VƯỢT HẠN MỨC';
    BadgeIcon = AlertTriangle;
  } else if (pct > 70) {
    badgeTone = 'warning';
    badgeText = 'TỒN CAO';
    BadgeIcon = AlertTriangle;
  }

  const handleExportVaultReport = () => {
    const now = new Date();
    const dateStr = now.toISOString().split('T')[0];
    const timeStr = now.toLocaleTimeString('vi-VN');

    const headers = '\ufeffBIÊN BẢN KIỂM KÊ KÉT QUỸ TIỀN MẶT CUỐI NGÀY (EOD) - SEN HỒNG BANK\n' +
      `Thời gian xuất:,${dateStr} ${timeStr}\n` +
      `Chi nhánh:,Chi nhánh Quận 1 (TP.HCM)\n` +
      `Trạng thái quỹ:,${badgeText}\n\n` +
      'Chỉ số kiểm kê,Số tiền (VND),Ghi chú\n' +
      `Tồn Quỹ Đầu Ngày,${summary.openingBalance},Số dư đầu ca\n` +
      `Tổng Thu Tiền Mặt Hôm Nay,${summary.totalCashIn},Tổng tiền nạp thành công\n` +
      `Tồn Quỹ Thực Tế Quầy,${summary.currentBalance},Tồn tiền mặt vật lý trong két\n` +
      `Hạn Mức An Toàn Két,${summary.maxLimit},Hạn mức quy định chi nhánh\n` +
      `Tỷ Lệ Sử Dụng Hạn Mức,${usagePct}%,${pct > 90 ? 'Vượt ngưỡng an toàn' : 'Trong hạn mức an toàn'}\n` +
      `Số Giao Dịch Nạp Thành Công,${summary.successCount},Giao dịch hoàn tất\n` +
      `Số Giao Dịch Chờ Kiểm Soát,${summary.pendingCount},Giao dịch chờ duyệt\n`;

    const blob = new Blob([headers], { type: 'text/csv;charset=utf-8;' });
    const url = window.URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `bien-ban-kiem-ke-ket-quy-${dateStr}.csv`;
    document.body.appendChild(a);
    a.click();
    window.URL.revokeObjectURL(url);
    document.body.removeChild(a);
  };

  return (
    <SectionCard
      title="Tổng kết két quỹ tiền mặt trong ngày"
      description="Chi nhánh Quận 1 (TP.HCM)"
      icon={<Briefcase />}
      actions={
        <>
          <Button variant="outline" size="sm" onClick={handleExportVaultReport}>
            <Download />
            Xuất biên bản kiểm kê
          </Button>
          <StatusBadge tone={badgeTone} icon={<BadgeIcon />} label={badgeText} />
        </>
      }
    >
      <div className="grid grid-cols-2 gap-3">
        <StatCard
          label="Tồn quỹ đầu ngày"
          value={formatCurrency(summary.openingBalance)}
          icon={<Building2 />}
          className="ring-foreground/5"
        />
        <StatCardTone
          label="Tổng thu hôm nay"
          value={`+${formatCurrency(summary.totalCashIn)}`}
          tone="positive"
          icon={<ArrowDownLeft />}
          className="ring-foreground/5"
        />
        <StatCard
          label="Tồn quỹ thực tế"
          value={formatCurrency(summary.currentBalance)}
          icon={<Briefcase />}
          className="ring-foreground/5"
        />
        <StatCardTone
          label="Hạn mức an toàn"
          value={formatCurrency(summary.maxLimit)}
          tone="warning"
          icon={<ShieldCheck />}
          className="ring-foreground/5"
        />
      </div>

      <div className="flex flex-col gap-1.5">
        <div className="flex items-center justify-between text-sm">
          <span className="text-muted-foreground">Tỷ lệ sử dụng hạn mức két quầy</span>
          <span className={cn(
            'font-mono font-semibold tabular-nums',
            pct > 90 ? 'text-red-600 dark:text-red-400' : pct > 70 ? 'text-amber-600 dark:text-amber-400' : 'text-foreground'
          )}>
            {usagePct}%
          </span>
        </div>
        <div className="h-2 w-full overflow-hidden rounded-full bg-muted">
          <div
            className={cn(
              'h-full rounded-full transition-all',
              pct > 90 ? 'bg-red-500' : pct > 70 ? 'bg-amber-500' : 'bg-primary'
            )}
            style={{ width: `${pct}%` }}
          />
        </div>
      </div>

      <div className="flex flex-wrap items-center justify-between gap-2 border-t pt-3 text-xs">
        <div className="flex items-center gap-3">
          <span className="flex items-center gap-1 font-medium text-emerald-600 dark:text-emerald-400">
            <CheckCircle2 className="size-3.5" />
            {summary.successCount} thành công
          </span>
          <span className="flex items-center gap-1 font-medium text-amber-600 dark:text-amber-400">
            <Clock className="size-3.5" />
            {summary.pendingCount} chờ duyệt
          </span>
        </div>
        <span className="flex items-center gap-1 text-muted-foreground">
          <Scale className="size-3.5" />
          Khớp 100% sổ cái TK 1011
        </span>
      </div>
    </SectionCard>
  );
}
