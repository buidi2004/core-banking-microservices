import React, { useState, useEffect, useCallback, useMemo } from 'react';
import { Bar, BarChart, CartesianGrid, LabelList, XAxis, YAxis } from 'recharts';
import { LedgerReconciliation, LedgerJournalEntry, LoggedInStaff, LedgerAccountRecord, EodBatchRecord, LedgerStatementPosting, AccountChecksumReport } from '../types';
import { ApiService } from '../api';
import { formatCurrency } from '../utils';
import {
  Scale,
  RefreshCw,
  FileSpreadsheet,
  Coins,
  Lock,
  ArrowDownRight,
  ArrowUpRight,
  ShieldCheck,
  Download,
  BarChart3,
  CheckCircle2,
  Search,
} from 'lucide-react';
import { cn } from 'cn';
import { Alert, AlertDescription, AlertTitle } from '@/components/ui/alert';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import {
  type ChartConfig,
  ChartContainer,
  ChartTooltip,
  ChartTooltipContent,
} from '@/components/ui/chart';
import { Skeleton } from '@/components/ui/skeleton';
import { Input } from '@/components/ui/input';
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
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
import { StatCard, StatCardTone } from '@/components/shared/StatCard';
import { StatusBadge } from '@/components/shared/StatusBadge';
import { EmptyState, ErrorAlert, SearchInput, Spinner } from '@/components/shared/form';

interface LedgerManagementProps {
  staff: LoggedInStaff;
}

const journalChartConfig = {
  count: {
    label: 'Số chứng từ',
    theme: {
      light: 'oklch(0.32 0 0)',
      dark: 'oklch(0.82 0 0)',
    },
  },
} satisfies ChartConfig;

export function LedgerManagement({ staff }: LedgerManagementProps) {
  const [reconciliation, setReconciliation] = useState<LedgerReconciliation | null>(null);
  const [entries, setEntries] = useState<LedgerJournalEntry[]>([]);
  const [ledgerAccounts, setLedgerAccounts] = useState<LedgerAccountRecord[]>([]);
  const [eodHistory, setEodHistory] = useState<EodBatchRecord[]>([]);
  const [checksumReport, setChecksumReport] = useState<AccountChecksumReport | null>(null);
  const [paymentGate, setPaymentGate] = useState<Record<string, any> | null>(null);
  const [statementMode, setStatementMode] = useState<'WALLET' | 'TX'>('WALLET');
  const [statementQuery, setStatementQuery] = useState('');
  const [statementLoading, setStatementLoading] = useState(false);
  const [walletPostings, setWalletPostings] = useState<LedgerStatementPosting[]>([]);
  const [txEntries, setTxEntries] = useState<LedgerJournalEntry[]>([]);
  const [loading, setLoading] = useState<boolean>(false);
  const [searchTerm, setSearchTerm] = useState<string>('');
  const [selectedEntry, setSelectedEntry] = useState<LedgerJournalEntry | null>(null);
  const [eodResult, setEodResult] = useState<any>(null);
  const [eodLoading, setEodLoading] = useState<boolean>(false);
  const [actionNotice, setActionNotice] = useState<{ type: 'success' | 'error'; text: string } | null>(null);
  const [eodConfirmOpen, setEodConfirmOpen] = useState(false);
  const [casaConfirmOpen, setCasaConfirmOpen] = useState(false);

  const fetchLedgerData = useCallback(async () => {
    setLoading(true);
    try {
      const [recon, journalEntries, accts, history, checksum, pGate] = await Promise.all([
        ApiService.fetchLedgerBalanceCheck(staff),
        ApiService.fetchJournalEntries(staff),
        typeof ApiService.fetchLedgerAccounts === 'function' ? ApiService.fetchLedgerAccounts(staff) : Promise.resolve([]),
        typeof ApiService.fetchEodHistory === 'function' ? ApiService.fetchEodHistory(staff, 20) : Promise.resolve([]),
        typeof ApiService.fetchEodChecksum === 'function' ? ApiService.fetchEodChecksum(staff) : Promise.resolve(null),
        typeof ApiService.fetchPaymentEodGate === 'function' ? ApiService.fetchPaymentEodGate(staff) : Promise.resolve(null),
      ]);
      if (recon) setReconciliation(recon);
      if (journalEntries) setEntries(journalEntries);
      setLedgerAccounts(accts || []);
      setEodHistory(history || []);
      setChecksumReport(checksum || null);
      setPaymentGate(pGate || null);
    } catch (e) {
      console.error('Error fetching ledger data:', e);
    } finally {
      setLoading(false);
    }
  }, [staff]);

  const handleLookupStatement = async (e: React.FormEvent) => {
    e.preventDefault();
    const clean = statementQuery.trim();
    if (!clean) return;
    setStatementLoading(true);
    setActionNotice(null);
    try {
      if (statementMode === 'WALLET') {
        const rows = await ApiService.fetchWalletLedgerStatement(staff, clean);
        setWalletPostings(rows);
        setTxEntries([]);
      } else {
        const rows = await ApiService.fetchTransactionLedgerEntries(staff, clean);
        setTxEntries(rows);
        setWalletPostings([]);
      }
    } finally {
      setStatementLoading(false);
    }
  };

  useEffect(() => {
    fetchLedgerData();
  }, [fetchLedgerData]);

  const isBalanced = reconciliation ? reconciliation.delta === 0 && reconciliation.balanced : true;

  const confirmCloseEndOfDay = async () => {
    setEodLoading(true);
    setActionNotice(null);
    try {
      const res = await ApiService.closeEndOfDay(staff);
      if (res.success && res.data) {
        setEodResult(res.data);
        setActionNotice({ type: 'success', text: `${res.message || 'Đã khóa sổ cuối ngày thành công'}` });
        fetchLedgerData();
      } else {
        setActionNotice({ type: 'error', text: `Khóa sổ thất bại: ${res.message}` });
      }
    } catch (e: any) {
      setActionNotice({ type: 'error', text: `Lỗi: ${e.message}` });
    } finally {
      setEodLoading(false);
    }
  };

  const confirmAccrueCasa = async () => {
    setLoading(true);
    setActionNotice(null);
    try {
      const res = await ApiService.accrueCasaInterest(staff, 0.2, 30);
      if (res.success) {
        setActionNotice({
          type: 'success',
          text: `${res.message} — Số ví được trả lãi: ${res.data?.walletsAccrued}, tổng tiền lãi: ${formatCurrency(res.data?.totalInterestPaid || 0)}`,
        });
        fetchLedgerData();
      } else {
        setActionNotice({ type: 'error', text: `Lỗi: ${res.message}` });
      }
    } catch (e: any) {
      setActionNotice({ type: 'error', text: `Lỗi: ${e.message}` });
    } finally {
      setLoading(false);
    }
  };

  const filteredEntries = entries.filter((e) => {
    if (!searchTerm) return true;
    const term = searchTerm.toLowerCase();
    return (
      e.id.toLowerCase().includes(term) ||
      e.transactionId.toLowerCase().includes(term) ||
      (e.description && e.description.toLowerCase().includes(term))
    );
  });

  const handleExportLedgerCsv = () => {
    const now = new Date().toISOString().split('T')[0];
    const headers =
      '\ufeffMã Chứng Từ,Mã Giao Dịch,Loại Nghiệp Vụ,Diễn Giải,Trạng Thái,Tổng Nợ (VND),Tổng Có (VND),Thời Gian Ghi Sổ\n';
    const rows = filteredEntries
      .map(
        (e) =>
          `"${e.id}","${e.transactionId}","${e.transactionType}","${(e.description || '').replace(/"/g, '""')}","${e.status}",${e.totalDebit || 0},${e.totalCredit || 0},"${e.createdAt}"`
      )
      .join('\n');

    const blob = new Blob([headers + rows], { type: 'text/csv;charset=utf-8;' });
    const url = window.URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `nhat-ky-so-cai-kep-${now}.csv`;
    document.body.appendChild(a);
    a.click();
    window.URL.revokeObjectURL(url);
    document.body.removeChild(a);
  };

  const chartData = useMemo(() => {
    const grouped = new Map<string, { type: string; count: number; volume: number }>();
    for (const entry of entries) {
      const key = entry.transactionType || 'POSTED_ENTRY';
      const existing = grouped.get(key) || { type: key, count: 0, volume: 0 };
      const entryDebit =
        typeof entry.totalDebit === 'number'
          ? entry.totalDebit
          : (entry.postings || [])
              .filter((p) => (p.type || '').toUpperCase() === 'DEBIT')
              .reduce((sum, p) => sum + (p.amount || 0), 0);
      existing.count += 1;
      existing.volume += entryDebit;
      grouped.set(key, existing);
    }
    return Array.from(grouped.values()).sort((a, b) => b.count - a.count).slice(0, 8);
  }, [entries]);

  return (
    <div className="flex flex-col gap-4">
      <SectionCard
        title="Sổ cái kép toàn diện & đối soát bút toán (Double-Entry Reconciliation)"
        description="Bảo toàn bất biến kế toán: Tổng phát sinh Nợ = Tổng phát sinh Có (Δ = 0.00 VND) trên toàn hệ thống"
        icon={<Scale />}
        actions={
          <>
            <StatusBadge
              tone={isBalanced ? 'success' : 'negative'}
              icon={<ShieldCheck />}
              label={isBalanced ? 'Cân bằng 100% (Δ=0)' : 'Mất cân bằng!'}
            />
            <Button
              type="button"
              variant="outline"
              size="sm"
              onClick={() => setCasaConfirmOpen(true)}
              disabled={loading}
              title="Trả lãi tiền gửi không kỳ hạn CASA 0.2%/năm"
            >
              <Coins />
              Trả Lãi CASA
            </Button>
            <Button
              type="button"
              variant="destructive"
              size="sm"
              onClick={() => setEodConfirmOpen(true)}
              disabled={eodLoading}
              title="Khóa sổ kế toán cuối ngày T -> T+1"
            >
              {eodLoading ? <Spinner /> : <Lock />}
              Khóa Sổ Cuối Ngày (EOD)
            </Button>
            <Button type="button" variant="outline" size="sm" onClick={fetchLedgerData} disabled={loading}>
              <RefreshCw className={loading ? 'animate-spin' : ''} />
              Đối soát
            </Button>
          </>
        }
      >
        {actionNotice ? (
          actionNotice.type === 'error' ? (
            <ErrorAlert>{actionNotice.text}</ErrorAlert>
          ) : (
            <Alert>
              <CheckCircle2 className="text-emerald-600 dark:text-emerald-400" />
              <AlertDescription>{actionNotice.text}</AlertDescription>
            </Alert>
          )
        ) : null}

        {eodResult ? (
          <Alert className="border-emerald-500/30 bg-emerald-500/5">
            <ShieldCheck className="text-emerald-600 dark:text-emerald-400" />
            <AlertTitle className="flex flex-wrap items-center justify-between gap-2">
              <span>BIÊN BẢN CHỐT SỔ KẾ TOÁN CUỐI NGÀY: {eodResult.eodBatchId}</span>
              <StatusBadge tone="success" label="ĐÃ CHỐT SỔ THÀNH CÔNG (Δ = 0.00 VND)" />
            </AlertTitle>
            <AlertDescription className="mt-1 flex flex-wrap items-center justify-between gap-2 text-xs">
              <span>
                Ngày giá trị: <b>{eodResult.valueDate}</b> &rarr; Chuyển sang ngày mới:{' '}
                <b>{eodResult.nextValueDate}</b> | Bút toán: <b>{eodResult.totalEntries} chứng từ</b> (
                {eodResult.totalPostings} dòng Nợ/Có)
              </span>
              {eodResult.closedAt ? (
                <span className="font-mono text-muted-foreground">
                  {new Date(eodResult.closedAt).toLocaleTimeString('vi-VN')}
                </span>
              ) : null}
            </AlertDescription>
          </Alert>
        ) : null}

        <div className="grid grid-cols-1 gap-4 md:grid-cols-3">
          <StatCardTone
            label="Tổng phát sinh Nợ (Σ Debit)"
            value={formatCurrency(reconciliation?.totalDebit || 0)}
            tone="positive"
            hint="Bao gồm TK 1011 (Tiền mặt), TK 1113, TK 4211"
            icon={<ArrowDownRight />}
          />
          <StatCard
            label="Tổng phát sinh Có (Σ Credit)"
            value={formatCurrency(reconciliation?.totalCredit || 0)}
            hint="Bao gồm TK 4211 (Ví khách hàng), TK 3941"
            icon={<ArrowUpRight />}
          />
          <StatCardTone
            label="Độ lệch sổ cái (Delta = |ΣD - ΣC|)"
            value={formatCurrency(reconciliation?.delta || 0)}
            tone={isBalanced ? 'positive' : 'negative'}
            hint={isBalanced ? 'Đạt chuẩn Kiểm toán Quốc tế (0.00 VND)' : 'Cần kiểm tra giao dịch dở dang!'}
            icon={<Scale />}
          />
        </div>

        {checksumReport || paymentGate ? (
          <div className="mt-2 flex flex-wrap items-center gap-2 rounded-lg border bg-muted/30 p-3 text-xs">
            {checksumReport ? (
              <StatusBadge
                tone={checksumReport.allChecksumsValid ? 'success' : 'negative'}
                label={`Checksum TK (${checksumReport.validAccountsCount}/${checksumReport.totalAccountsChecked} hợp lệ)`}
              />
            ) : null}
            {paymentGate ? (
              <StatusBadge
                tone={paymentGate.readyToClose ? 'success' : 'warning'}
                label={`Payment EOD Gate: ${String(paymentGate.overallStatus || (paymentGate.readyToClose ? 'READY' : 'PENDING'))}`}
              />
            ) : null}
            {checksumReport && checksumReport.mismatchedAccountCodes?.length > 0 ? (
              <span className="font-mono text-destructive">
                Lệch: {checksumReport.mismatchedAccountCodes.join(', ')}
              </span>
            ) : null}
          </div>
        ) : null}
      </SectionCard>

      {chartData.length > 0 ? (
        <SectionCard
          title="Phân bổ chứng từ theo loại nghiệp vụ"
          description="Tổng hợp số lượng bút toán đã ghi sổ từ ledger-service"
          icon={<BarChart3 />}
        >
          <ChartContainer className="aspect-auto h-60 w-full" config={journalChartConfig}>
            <BarChart accessibilityLayer data={chartData} margin={{ left: 4, right: 12, top: 24, bottom: 0 }}>
              <CartesianGrid vertical={false} strokeDasharray="3 3" />
              <XAxis dataKey="type" axisLine={false} tickLine={false} tickMargin={8} />
              <YAxis axisLine={false} tickLine={false} allowDecimals={false} width={34} />
              <ChartTooltip content={<ChartTooltipContent />} />
              <Bar dataKey="count" fill="var(--color-count)" radius={6} maxBarSize={56} isAnimationActive={false}>
                <LabelList
                  dataKey="count"
                  position="top"
                  offset={8}
                  fill="var(--foreground)"
                  stroke="none"
                  className="fill-foreground text-xs font-semibold"
                  style={{ fill: 'var(--foreground)' }}
                />
              </Bar>
            </BarChart>
          </ChartContainer>
        </SectionCard>
      ) : null}

      <SectionCard
        title="Sổ cái chi tiết, Hệ thống TK, Lịch sử EOD & Sao kê"
        description="Quản trị nhật ký chứng từ gốc, cây tài khoản kế toán, lịch sử chốt sổ cuối ngày và truy xuất sao kê theo ví / giao dịch"
        icon={<FileSpreadsheet />}
        actions={
          <Button type="button" variant="outline" size="sm" onClick={handleExportLedgerCsv}>
            <Download />
            Xuất Sổ Cái (CSV)
          </Button>
        }
      >
        <Tabs defaultValue="entries" className="w-full">
          <TabsList className="w-full flex-wrap sm:w-auto">
            <TabsTrigger value="entries">Nhật ký chứng từ ({entries.length})</TabsTrigger>
            <TabsTrigger value="accounts">Hệ thống tài khoản ({ledgerAccounts.length})</TabsTrigger>
            <TabsTrigger value="eod">Lịch sử EOD ({eodHistory.length})</TabsTrigger>
            <TabsTrigger value="statement">Sao kê Ví / Giao dịch</TabsTrigger>
          </TabsList>

          <TabsContent value="entries" className="mt-4 flex flex-col gap-3">
        <SearchInput
          value={searchTerm}
          onChange={setSearchTerm}
          placeholder="Tìm theo mã giao dịch, mã chứng từ, diễn giải..."
          className="sm:max-w-sm"
        />

        <Table className="text-xs">
          <TableHeader>
            <TableRow>
              <TableHead>Mã chứng từ</TableHead>
              <TableHead>Mã giao dịch gốc</TableHead>
              <TableHead>Loại nghiệp vụ</TableHead>
              <TableHead>Diễn giải kế toán</TableHead>
              <TableHead className="text-center">Bút toán</TableHead>
              <TableHead className="text-center">Trạng thái</TableHead>
              <TableHead className="text-right">Thời gian</TableHead>
            </TableRow>
          </TableHeader>
          <TableBody>
            {loading && entries.length === 0 ? (
              Array.from({ length: 4 }).map((_, i) => (
                <TableRow key={i}>
                  <TableCell colSpan={7}>
                    <Skeleton className="h-9 w-full" />
                  </TableCell>
                </TableRow>
              ))
            ) : filteredEntries.length === 0 ? (
              <TableRow>
                <TableCell colSpan={7}>
                  <EmptyState icon={<FileSpreadsheet />} message="Không có chứng từ ghi sổ nào." />
                </TableCell>
              </TableRow>
            ) : (
              filteredEntries.map((entry) => {
                const isExpanded = selectedEntry?.id === entry.id;
                return (
                  <React.Fragment key={entry.id}>
                    <TableRow
                      onClick={() => setSelectedEntry(isExpanded ? null : entry)}
                      data-state={isExpanded ? 'selected' : undefined}
                      className="cursor-pointer"
                    >
                      <TableCell className="whitespace-nowrap font-mono font-semibold text-muted-foreground" title={entry.id}>
                        {entry.id.substring(0, 8)}...
                      </TableCell>
                      <TableCell>
                        <div className="max-w-[140px] truncate font-mono font-medium" title={entry.transactionId}>
                          {entry.transactionId}
                        </div>
                      </TableCell>
                      <TableCell className="whitespace-nowrap">
                        <Badge variant="outline" className="font-mono text-[11px]">
                          {entry.transactionType || 'POSTED_ENTRY'}
                        </Badge>
                      </TableCell>
                      <TableCell className="min-w-[180px] max-w-[260px]" title={entry.description}>
                        {entry.description}
                      </TableCell>
                      <TableCell className="whitespace-nowrap text-center">
                        <StatusBadge tone="success" label={`${entry.postings?.length || 2} bút toán`} />
                      </TableCell>
                      <TableCell className="whitespace-nowrap text-center">
                        <StatusBadge status={entry.status} />
                      </TableCell>
                      <TableCell className="whitespace-nowrap text-right text-muted-foreground">
                        {new Date(entry.createdAt).toLocaleString('vi-VN')}
                      </TableCell>
                    </TableRow>

                    {isExpanded && entry.postings && entry.postings.length > 0 ? (
                      <TableRow className="bg-muted/30 hover:bg-muted/30">
                        <TableCell colSpan={7} className="p-4">
                          <div className="rounded-lg border bg-card p-3.5">
                            <div className="mb-2.5 text-xs font-semibold tracking-wider text-muted-foreground uppercase">
                              Chi tiết định khoản hạch toán (Postings):
                            </div>
                            <div className="flex flex-col gap-1.5">
                              {entry.postings.map((p, idx) => {
                                const isDebit = (p.type || '').toUpperCase() === 'DEBIT';
                                return (
                                  <div
                                    key={p.id || idx}
                                    className={cn(
                                      'flex items-center justify-between rounded-md px-3 py-2 text-xs',
                                      isDebit ? 'bg-emerald-500/8' : 'bg-sky-500/8'
                                    )}
                                  >
                                    <div className="flex items-center gap-2">
                                      {isDebit ? (
                                        <ArrowDownRight className="size-3.5 text-emerald-600 dark:text-emerald-400" />
                                      ) : (
                                        <ArrowUpRight className="size-3.5 text-sky-600 dark:text-sky-400" />
                                      )}
                                      <span
                                        className={cn(
                                          'font-semibold',
                                          isDebit
                                            ? 'text-emerald-600 dark:text-emerald-400'
                                            : 'text-sky-600 dark:text-sky-400'
                                        )}
                                      >
                                        {isDebit ? 'NỢ (Debit)' : 'CÓ (Credit)'}
                                      </span>
                                      <span className="font-mono text-muted-foreground">
                                        TK: {p.accountNumber || p.accountId}
                                      </span>
                                    </div>
                                    <span
                                      className={cn(
                                        'font-mono font-semibold tabular-nums',
                                        isDebit
                                          ? 'text-emerald-600 dark:text-emerald-400'
                                          : 'text-sky-600 dark:text-sky-400'
                                      )}
                                    >
                                      {isDebit ? '+' : '-'}
                                      {formatCurrency(p.amount)} {p.currency}
                                    </span>
                                  </div>
                                );
                              })}
                            </div>
                          </div>
                        </TableCell>
                      </TableRow>
                    ) : null}
                  </React.Fragment>
                );
              })
            )}
          </TableBody>
        </Table>
          </TabsContent>

          <TabsContent value="accounts" className="mt-4">
            {ledgerAccounts.length === 0 ? (
              <EmptyState icon={<FileSpreadsheet />} message="Chưa có dữ liệu hệ thống tài khoản kế toán." />
            ) : (
              <Table className="text-xs">
                <TableHeader>
                  <TableRow>
                    <TableHead>Số hiệu TK</TableHead>
                    <TableHead>Tên tài khoản kế toán</TableHead>
                    <TableHead>Phân loại</TableHead>
                    <TableHead className="text-right">Số dư</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {ledgerAccounts.map((acc) => (
                    <TableRow key={acc.id}>
                      <TableCell className="font-mono font-semibold">{acc.code}</TableCell>
                      <TableCell>{acc.name}</TableCell>
                      <TableCell>
                        <Badge variant="outline" className="font-mono text-[10px]">{acc.type}</Badge>
                      </TableCell>
                      <TableCell className="text-right font-mono font-semibold tabular-nums">
                        {formatCurrency(Number(acc.balance || 0))} {acc.currency}
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            )}
          </TabsContent>

          <TabsContent value="eod" className="mt-4">
            {eodHistory.length === 0 ? (
              <EmptyState icon={<Lock />} message="Chưa có phiên khóa sổ cuối ngày (EOD) nào hoặc cần quyền MANAGER." />
            ) : (
              <Table className="text-xs">
                <TableHeader>
                  <TableRow>
                    <TableHead>Batch ID</TableHead>
                    <TableHead>Ngày giá trị</TableHead>
                    <TableHead className="text-right">Tổng Nợ / Có</TableHead>
                    <TableHead>Checksum / Cổng</TableHead>
                    <TableHead>Trạng thái</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {eodHistory.map((batch) => (
                    <TableRow key={batch.id || batch.batchId}>
                      <TableCell className="font-mono font-semibold">{batch.batchId}</TableCell>
                      <TableCell className="font-mono">
                        {batch.valueDate} &rarr; {batch.nextValueDate}
                      </TableCell>
                      <TableCell className="text-right font-mono tabular-nums">
                        {formatCurrency(Number(batch.totalDebit || 0))} / {formatCurrency(Number(batch.totalCredit || 0))}
                      </TableCell>
                      <TableCell className="font-mono text-[11px] text-muted-foreground">
                        {batch.checksumPassed ? 'Checksum OK' : `Lệch ${batch.corruptedAccounts}`} • MC:{batch.makerCheckerPending}
                      </TableCell>
                      <TableCell>
                        <StatusBadge status={batch.status} />
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            )}
          </TabsContent>

          <TabsContent value="statement" className="mt-4 flex flex-col gap-3">
            <form onSubmit={handleLookupStatement} className="flex flex-wrap items-center gap-2">
              <div className="flex gap-1">
                <Button
                  type="button"
                  size="sm"
                  variant={statementMode === 'WALLET' ? 'default' : 'outline'}
                  onClick={() => setStatementMode('WALLET')}
                >
                  Theo Wallet ID
                </Button>
                <Button
                  type="button"
                  size="sm"
                  variant={statementMode === 'TX' ? 'default' : 'outline'}
                  onClick={() => setStatementMode('TX')}
                >
                  Theo Transaction ID
                </Button>
              </div>
              <Input
                value={statementQuery}
                onChange={(e) => setStatementQuery(e.target.value)}
                placeholder={statementMode === 'WALLET' ? 'Nhập UUID ví (hoặc walletId)...' : 'Nhập Transaction ID...'}
                className="min-w-[260px] flex-1 font-mono text-xs"
              />
              <Button type="submit" size="sm" disabled={statementLoading || !statementQuery.trim()}>
                <Search />
                {statementLoading ? 'Đang tra...' : 'Truy xuất sổ cái'}
              </Button>
            </form>

            {statementMode === 'WALLET' && walletPostings.length > 0 ? (
              <Table className="text-xs">
                <TableHeader>
                  <TableRow>
                    <TableHead>Thời điểm</TableHead>
                    <TableHead>Loại bút toán</TableHead>
                    <TableHead className="text-right">Số tiền</TableHead>
                    <TableHead>Diễn giải</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {walletPostings.map((p, idx) => (
                    <TableRow key={p.id || idx}>
                      <TableCell className="text-muted-foreground">{p.createdAt ? new Date(p.createdAt).toLocaleString('vi-VN') : '—'}</TableCell>
                      <TableCell><Badge variant="outline" className="font-mono text-[10px]">{p.type || p.side || 'POSTING'}</Badge></TableCell>
                      <TableCell className="text-right font-mono font-semibold tabular-nums">{formatCurrency(Number(p.amount || 0))}</TableCell>
                      <TableCell>{p.description || '—'}</TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            ) : statementMode === 'TX' && txEntries.length > 0 ? (
              <Table className="text-xs">
                <TableHeader>
                  <TableRow>
                    <TableHead>Entry ID</TableHead>
                    <TableHead>Loại nghiệp vụ</TableHead>
                    <TableHead>Diễn giải</TableHead>
                    <TableHead>Trạng thái</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {txEntries.map((te) => (
                    <TableRow key={te.id}>
                      <TableCell className="font-mono">{te.id}</TableCell>
                      <TableCell className="font-mono">{te.transactionType}</TableCell>
                      <TableCell>{te.description}</TableCell>
                      <TableCell><StatusBadge status={te.status} /></TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            ) : (
              <EmptyState icon={<Search />} message="Nhập Wallet ID hoặc Transaction ID để xem chứng từ hạch toán." />
            )}
          </TabsContent>
        </Tabs>
      </SectionCard>

      <ConfirmDialog
        open={eodConfirmOpen}
        onOpenChange={setEodConfirmOpen}
        onConfirm={confirmCloseEndOfDay}
        title="Khóa sổ kế toán cuối ngày (EOD Batch)"
        description="Hệ thống sẽ đối soát toàn diện phát sinh Nợ - Có, khóa ngày giá trị T và chuyển sang T+1."
        confirmLabel="Xác nhận khóa sổ"
        destructive
      />

      <ConfirmDialog
        open={casaConfirmOpen}
        onOpenChange={setCasaConfirmOpen}
        onConfirm={confirmAccrueCasa}
        title="Trả lãi tiền gửi không kỳ hạn CASA"
        description="Xác nhận tính và trả lãi tiền gửi không kỳ hạn CASA hàng tháng (0.2%/năm) cho các tài khoản ví?"
        confirmLabel="Tính & Trả lãi"
      />
    </div>
  );
}
