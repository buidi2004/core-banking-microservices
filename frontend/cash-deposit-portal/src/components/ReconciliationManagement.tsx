import React, { useCallback, useEffect, useState } from 'react';
import { CheckCircle2, Download, Eye, FileSpreadsheet, Play, RefreshCw, ShieldAlert, Upload } from 'lucide-react';
import { LoggedInStaff, ReconciliationBreakRecord, ReconciliationRunRecord, ReconciliationRunReport } from '../types';
import { ApiService } from '../api';
import { downloadBlobFile, formatCurrency } from '../utils';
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
import { ConfirmDialog } from '@/components/shared/ConfirmDialog';
import { SectionCard } from '@/components/shared/SectionCard';
import { StatusBadge } from '@/components/shared/StatusBadge';
import { EmptyState, ErrorAlert } from '@/components/shared/form';

interface ReconciliationManagementProps {
  currentStaff: LoggedInStaff;
}

type BreakAction = 'ASSIGN' | 'ADJUST_DRY_RUN' | 'RESOLVE' | 'WAIVE';

export function ReconciliationManagement({ currentStaff }: ReconciliationManagementProps) {
  const [runs, setRuns] = useState<ReconciliationRunRecord[]>([]);
  const [breaks, setBreaks] = useState<ReconciliationBreakRecord[]>([]);
  const [partnerCode, setPartnerCode] = useState('NAPAS_MOCK');
  const [businessDate, setBusinessDate] = useState(() => new Date().toISOString().slice(0, 10));
  const [loading, setLoading] = useState(false);
  const [notice, setNotice] = useState<{ type: 'success' | 'error'; text: string } | null>(null);
  const [breakActionTarget, setBreakActionTarget] = useState<{
    brk: ReconciliationBreakRecord;
    action: BreakAction;
  } | null>(null);
  const [runReport, setRunReport] = useState<ReconciliationRunReport | null>(null);
  const isManager = currentStaff.role === 'MANAGER';

  const loadData = useCallback(async () => {
    setLoading(true);
    const [runsRes, breaksRes] = await Promise.all([
      ApiService.fetchReconciliationRuns(currentStaff),
      ApiService.fetchReconciliationBreaks(currentStaff),
    ]);
    setLoading(false);
    if (runsRes.success) setRuns(runsRes.data);
    if (breaksRes.success) setBreaks(breaksRes.data);
    if (!runsRes.success || !breaksRes.success) {
      setNotice({ type: 'error', text: runsRes.message || breaksRes.message || 'Không tải được dữ liệu đối soát' });
    }
  }, [currentStaff]);

  useEffect(() => {
    loadData();
  }, [loadData]);

  const handleImportSample = async () => {
    setNotice(null);
    const ts = Date.now();
    const res = await ApiService.importReconciliationStatement(currentStaff, {
      partnerCode,
      businessDate,
      records: [
        {
          externalRef: `EXT-WEB-${ts}-1`,
          transactionId: `TXN-WEB-${ts}-1`,
          amountVnd: 500000,
          currency: 'VND',
          status: 'COMPLETED',
          settledAt: new Date().toISOString(),
        },
      ],
    });
    if (res.success) {
      setNotice({ type: 'success', text: `Đã import sao kê mẫu ${partnerCode} cho ngày ${businessDate}.` });
      loadData();
    } else {
      setNotice({ type: 'error', text: res.message || 'Import sao kê thất bại' });
    }
  };

  const handleTriggerRun = async (dryRun: boolean) => {
    setNotice(null);
    const res = await ApiService.triggerReconciliationRun(currentStaff, partnerCode, businessDate, dryRun);
    if (res.success && res.data) {
      setNotice({
        type: 'success',
        text: `${dryRun ? 'Dry-Run' : 'EOD Live Run'} ${res.data.runId}: khớp ${res.data.matchedCount}, lệch ${res.data.breakCount}, SHA-256 ${res.data.reportSha256.slice(0, 12)}...`,
      });
      loadData();
    } else {
      setNotice({ type: 'error', text: res.message || 'Chạy đối soát thất bại' });
    }
  };

  const handleCsvFileUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    e.target.value = '';
    if (!file) return;
    setNotice(null);
    const text = await file.text();
    const lines = text.split(/\r?\n/).map((l) => l.trim()).filter(Boolean);
    const records: Array<{ externalRef: string; transactionId: string; amountVnd: number; currency: string; status: string; settledAt: string }> = [];

    for (let i = 0; i < lines.length; i += 1) {
      const cols = lines[i].split(/[,\t;]/).map((c) => c.trim().replace(/^"|"$/g, ''));
      if (i === 0 && /external|ref|transaction/i.test(cols[0] || '')) continue;
      if (cols.length < 3) continue;
      records.push({
        externalRef: cols[0] || `EXT-${Date.now()}-${i}`,
        transactionId: cols[1] || `TXN-${Date.now()}-${i}`,
        amountVnd: Math.max(0, Number((cols[2] || '0').replace(/[^\d.-]/g, '')) || 0),
        currency: cols[3] || 'VND',
        status: cols[4] || 'COMPLETED',
        settledAt: cols[5] || new Date().toISOString(),
      });
    }

    if (records.length === 0) {
      setNotice({ type: 'error', text: 'File CSV không có dòng sao kê hợp lệ (externalRef,transactionId,amountVnd,currency,status,settledAt).' });
      return;
    }
    const res = await ApiService.importReconciliationStatement(currentStaff, {
      partnerCode,
      businessDate,
      records,
    });
    if (res.success) {
      setNotice({ type: 'success', text: `Đã import ${records.length} giao dịch từ file CSV "${file.name}".` });
      loadData();
    } else {
      setNotice({ type: 'error', text: res.message || 'Import file CSV sao kê thất bại' });
    }
  };

  const handleFetchRunReport = async (runId: string, format: 'json' | 'csv') => {
    setNotice(null);
    const res = await ApiService.fetchReconciliationRunReport(currentStaff, runId, format);
    if (res.success && res.data) {
      if (format === 'csv') {
        const csvContent = res.data.rawContent || JSON.stringify(res.data.report, null, 2);
        downloadBlobFile(`recon-report-${runId}.csv`, new Blob([csvContent], { type: 'text/csv;charset=utf-8;' }));
      } else {
        setRunReport(res.data);
      }
    } else {
      setNotice({ type: 'error', text: res.message || 'Không tải được báo cáo đối soát' });
    }
  };

  const confirmBreakAction = async (note?: string) => {
    if (!breakActionTarget || !note) return;
    const { brk, action } = breakActionTarget;
    const owner = action === 'ASSIGN' ? currentStaff.username : undefined;
    const res = await ApiService.applyReconciliationBreakAction(currentStaff, brk.breakId, action, note, owner);
    if (res.success) {
      setNotice({ type: 'success', text: `Đã thực hiện ${action} cho break ${brk.breakId}.` });
      loadData();
    } else {
      setNotice({ type: 'error', text: res.message || `Thao tác ${action} thất bại` });
    }
  };

  return (
    <div className="flex flex-col gap-4">
      <SectionCard
        title="Đối soát đối tác EOD NAPAS / VietQR (reconciliation-service C# :8088)"
        description="So khớp sao kê đối tác với Sổ cái kép — Deterministic SHA-256 & Break SLA Lifecycle"
        icon={<FileSpreadsheet />}
        actions={
          <Button type="button" variant="outline" size="sm" onClick={loadData} disabled={loading}>
            <RefreshCw className={loading ? 'animate-spin' : ''} />
            Làm mới
          </Button>
        }
      >
        <div className="flex flex-wrap items-center gap-2 rounded-lg border bg-muted/40 p-3">
          <Select value={partnerCode} onValueChange={setPartnerCode}>
            <SelectTrigger size="sm" className="w-40 bg-background">
              <SelectValue />
            </SelectTrigger>
            <SelectContent>
              <SelectItem value="NAPAS_MOCK">NAPAS_MOCK</SelectItem>
              <SelectItem value="VIETQR_MOCK">VIETQR_MOCK</SelectItem>
              <SelectItem value="INTERNAL_BANK">INTERNAL_BANK</SelectItem>
            </SelectContent>
          </Select>
          <Input
            type="date"
            value={businessDate}
            onChange={(e) => setBusinessDate(e.target.value)}
            className="h-8 w-40 bg-background font-mono text-xs"
          />
          {isManager ? (
            <>
              <Button type="button" variant="outline" size="sm" onClick={handleImportSample}>
                <Upload />
                Import Sao Kê
              </Button>
              <label className="inline-flex cursor-pointer items-center gap-1.5 rounded-md border bg-background px-2.5 py-1.5 text-xs font-medium hover:bg-accent">
                <Upload className="size-3.5" />
                Tải file CSV
                <input
                  type="file"
                  accept=".csv,.txt"
                  onChange={handleCsvFileUpload}
                  className="hidden"
                  aria-label="Chọn file CSV sao kê đối tác"
                />
              </label>
              <Button type="button" variant="outline" size="sm" onClick={() => handleTriggerRun(true)}>
                <Play />
                Dry Run
              </Button>
              <Button type="button" size="sm" onClick={() => handleTriggerRun(false)}>
                <CheckCircle2 />
                Chạy EOD Thật
              </Button>
            </>
          ) : null}
        </div>
        {!isManager ? (
          <Alert>
            <AlertDescription>
              Chế độ xem dành cho TELLER (chỉ đọc). Quyền import sao kê, chạy batch EOD và xử lý break thuộc MANAGER/OPS.
            </AlertDescription>
          </Alert>
        ) : null}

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

        <div className="flex flex-col gap-3">
          <h3 className="text-sm font-semibold">Lịch sử batch đối soát ({runs.length})</h3>
          <Table>
            <TableHeader>
              <TableRow>
                <TableHead>Run ID</TableHead>
                <TableHead>Ngày / Đối tác</TableHead>
                <TableHead>Chế độ</TableHead>
                <TableHead className="text-right">Khớp / Lệch</TableHead>
                <TableHead className="text-right">Giá trị khớp</TableHead>
                <TableHead>Report SHA-256</TableHead>
                <TableHead className="text-right">Báo cáo</TableHead>
              </TableRow>
            </TableHeader>
            <TableBody>
              {loading && runs.length === 0 ? (
                Array.from({ length: 3 }).map((_, i) => (
                  <TableRow key={i}>
                    <TableCell colSpan={7}>
                      <Skeleton className="h-8 w-full" />
                    </TableCell>
                  </TableRow>
                ))
              ) : runs.length === 0 ? (
                <TableRow>
                  <TableCell colSpan={7}>
                    <EmptyState icon={<FileSpreadsheet />} message="Chưa có batch đối soát nào." />
                  </TableCell>
                </TableRow>
              ) : (
                runs.map((r) => (
                  <TableRow key={r.runId}>
                    <TableCell className="font-mono font-semibold">{r.runId}</TableCell>
                    <TableCell>
                      {r.businessDate} • {r.partnerCode}
                    </TableCell>
                    <TableCell>
                      <Badge variant={r.dryRun ? 'secondary' : 'default'} className="font-mono text-[11px]">
                        {r.dryRun ? 'DRY_RUN' : 'LIVE'}
                      </Badge>
                    </TableCell>
                    <TableCell className="text-right font-mono tabular-nums">
                      {r.matchedCount} / {r.breakCount}
                    </TableCell>
                    <TableCell className="text-right font-mono font-semibold tabular-nums">
                      {formatCurrency(r.totalMatchedAmountVnd)}
                    </TableCell>
                    <TableCell className="font-mono text-muted-foreground text-xs">
                      {r.reportSha256.slice(0, 16)}...
                    </TableCell>
                    <TableCell className="text-right">
                      {typeof ApiService.fetchReconciliationRunReport === 'function' ? (
                        <div className="inline-flex gap-1">
                          <Button
                            type="button"
                            variant="outline"
                            size="xs"
                            onClick={() => void handleFetchRunReport(r.runId, 'json')}
                          >
                            <Eye />
                            JSON
                          </Button>
                          <Button
                            type="button"
                            variant="outline"
                            size="xs"
                            onClick={() => void handleFetchRunReport(r.runId, 'csv')}
                          >
                            <Download />
                            CSV
                          </Button>
                        </div>
                      ) : '—'}
                    </TableCell>
                  </TableRow>
                ))
              )}
            </TableBody>
          </Table>
        </div>

        <div className="flex flex-col gap-3 pt-2">
          <h3 className="flex items-center gap-1.5 text-sm font-semibold">
            <ShieldAlert className="size-4 text-muted-foreground" />
            Danh sách Break đối soát &amp; SLA ({breaks.length})
          </h3>
          <Table className="text-xs">
            <TableHeader>
              <TableRow>
                <TableHead>Break ID / TX</TableHead>
                <TableHead>Loại / Mức độ</TableHead>
                <TableHead className="text-right">Nội bộ vs Đối tác</TableHead>
                <TableHead>Trạng thái</TableHead>
                <TableHead>Adjust Dry-Run Preview</TableHead>
                {isManager ? <TableHead className="text-right">Thao tác</TableHead> : null}
              </TableRow>
            </TableHeader>
            <TableBody>
              {breaks.length === 0 ? (
                <TableRow>
                  <TableCell colSpan={isManager ? 6 : 5}>
                    <EmptyState icon={<ShieldAlert />} message="Không có break nào." />
                  </TableCell>
                </TableRow>
              ) : (
                breaks.slice(0, 25).map((b) => (
                  <TableRow key={b.breakId}>
                    <TableCell>
                      <div className="max-w-[140px] truncate font-mono font-semibold" title={b.breakId}>
                        {b.breakId}
                      </div>
                      <div className="max-w-[140px] truncate font-mono text-muted-foreground text-[11px]" title={b.transactionId || b.externalRef || ''}>
                        {b.transactionId || b.externalRef || '—'}
                      </div>
                    </TableCell>
                    <TableCell className="max-w-[170px]">
                      <div className="font-medium">{b.breakType}</div>
                      <div className="text-muted-foreground text-[11px]">
                        {b.severity} • SLA {new Date(b.slaDueAt).toLocaleString('vi-VN')}
                      </div>
                    </TableCell>
                    <TableCell className="whitespace-nowrap text-right font-mono tabular-nums">
                      {formatCurrency(b.internalAmountVnd ?? 0)} / {formatCurrency(b.externalAmountVnd ?? 0)}
                    </TableCell>
                    <TableCell className="whitespace-nowrap">
                      <StatusBadge status={b.status} />
                    </TableCell>
                    <TableCell>
                      <div className="max-w-[160px] truncate font-mono text-muted-foreground" title={b.adjustmentDryRunPreview || ''}>
                        {b.adjustmentDryRunPreview || '—'}
                      </div>
                    </TableCell>
                    {isManager ? (
                      <TableCell className="whitespace-nowrap text-right">
                        {b.status !== 'RESOLVED' && b.status !== 'WAIVED' ? (
                          <div className="inline-flex flex-wrap justify-end gap-1">
                            <Button
                              type="button"
                              variant="outline"
                              size="xs"
                              onClick={() => setBreakActionTarget({ brk: b, action: 'ASSIGN' })}
                            >
                              Assign
                            </Button>
                            <Button
                              type="button"
                              variant="outline"
                              size="xs"
                              onClick={() => setBreakActionTarget({ brk: b, action: 'ADJUST_DRY_RUN' })}
                            >
                              Dry-Run
                            </Button>
                            <Button
                              type="button"
                              variant="outline"
                              size="xs"
                              onClick={() => setBreakActionTarget({ brk: b, action: 'RESOLVE' })}
                            >
                              Resolve
                            </Button>
                            <Button
                              type="button"
                              variant="outline"
                              size="xs"
                              onClick={() => setBreakActionTarget({ brk: b, action: 'WAIVE' })}
                            >
                              Waive
                            </Button>
                          </div>
                        ) : null}
                      </TableCell>
                    ) : null}
                  </TableRow>
                ))
              )}
            </TableBody>
          </Table>
        </div>
      </SectionCard>

      <ConfirmDialog
        open={Boolean(breakActionTarget)}
        onOpenChange={(open) => { if (!open) setBreakActionTarget(null); }}
        onConfirm={confirmBreakAction}
        title={
          breakActionTarget
            ? `Xử lý Break ${breakActionTarget.brk.breakId} (${breakActionTarget.action})`
            : ''
        }
        description="Ghi chú xử lý sẽ được lưu vào nhật ký đối soát EOD."
        confirmLabel="Thực hiện"
        prompt={{
          label: 'Ghi chú xử lý',
          defaultValue: breakActionTarget ? `${breakActionTarget.action} qua Teller Portal` : '',
          placeholder: 'Nhập ghi chú xử lý break...',
        }}
      />

      <Dialog open={Boolean(runReport)} onOpenChange={(open) => { if (!open) setRunReport(null); }}>
        <DialogContent className="max-h-[85vh] max-w-2xl overflow-y-auto">
          <DialogHeader>
            <DialogTitle>Báo cáo Đối soát {runReport?.runId}</DialogTitle>
            <DialogDescription>
              {runReport?.partnerCode} • {runReport?.businessDate} • SHA-256: {runReport?.reportSha256}
            </DialogDescription>
          </DialogHeader>
          {runReport ? (
            <pre className="max-h-[380px] overflow-auto rounded-lg border bg-muted/30 p-3 font-mono text-xs">
              {JSON.stringify(runReport.report ?? runReport.rawContent, null, 2)}
            </pre>
          ) : null}
          <DialogFooter>
            <Button type="button" variant="outline" onClick={() => setRunReport(null)}>Đóng</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </div>
  );
}
