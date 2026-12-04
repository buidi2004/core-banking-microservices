import React, { useState, useEffect } from 'react';
import { CashDeposit, LoggedInStaff, AmlTransaction } from '../types';
import { ApiService } from '../api';
import { downloadBlobFile, downloadPdfFromBase64, formatCurrency } from '../utils';
import {
  History,
  Printer,
  CheckCircle2,
  Clock,
  XCircle,
  Download,
  FileSignature,
  ShieldAlert,
  RefreshCw,
} from 'lucide-react';
import { Alert, AlertDescription, AlertTitle } from '@/components/ui/alert';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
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
import { SectionCard } from '@/components/shared/SectionCard';
import { StatusBadge } from '@/components/shared/StatusBadge';
import { EmptyState, ErrorAlert, SearchInput, Spinner } from '@/components/shared/form';

interface TransactionHistoryProps {
  deposits: CashDeposit[];
  onReceipt: (deposit: CashDeposit) => void;
  staff?: LoggedInStaff | null;
}

export function TransactionHistory({ deposits, onReceipt, staff }: TransactionHistoryProps) {
  const [activeView, setActiveView] = useState<'STANDARD' | 'AML'>('STANDARD');
  const [searchTerm, setSearchTerm] = useState('');
  const [exporting, setExporting] = useState(false);
  const [signingId, setSigningId] = useState<string | null>(null);
  const [csvError, setCsvError] = useState('');

  // AML specific state
  const [amlTransactions, setAmlTransactions] = useState<AmlTransaction[]>([]);
  const [amlLoading, setAmlLoading] = useState(false);
  const [amlThreshold, setAmlThreshold] = useState<number>(400000000); // 400 Triệu theo Luật PCRT 2022
  const [amlStandardText, setAmlStandardText] = useState<string>(
    'Luật Phòng, chống rửa tiền 2022 (Ngưỡng báo cáo >= 400.000.000 VND)'
  );

  // Load AML data when AML tab is active or threshold changes
  const loadAmlTransactions = async (threshold: number) => {
    setAmlLoading(true);
    try {
      const res = await ApiService.fetchAmlLargeTransactions(staff, threshold, 0, 100);
      if (res && res.content) {
        setAmlTransactions(res.content);
        if (res.standard) setAmlStandardText(res.standard);
      } else {
        setAmlTransactions([]);
      }
    } catch (e) {
      console.error('Failed to load AML transactions:', e);
      setAmlTransactions([]);
    } finally {
      setAmlLoading(false);
    }
  };

  useEffect(() => {
    if (activeView === 'AML') {
      loadAmlTransactions(amlThreshold);
    }
  }, [activeView, amlThreshold]);

  const handleDownloadSignedPdf = async (deposit: CashDeposit) => {
    if (!staff) return;
    setSigningId(deposit.id);
    setCsvError('');
    try {
      const signed = await ApiService.signCryptoReceipt(staff, deposit.id, {
        transactionCode: deposit.code,
        amountVnd: Math.round(deposit.amount),
        currency: 'VND',
        txType: 'CASH_DEPOSIT',
        note: deposit.note,
        occurredAt: deposit.timestamp,
        signerName: staff.fullName,
      });
      if (signed.success && signed.data?.pdfBase64) {
        downloadPdfFromBase64(`bien-lai-ky-so-${deposit.code || deposit.id}.pdf`, signed.data.pdfBase64);
        return;
      }
      const pdfRes = await ApiService.downloadSignedReceiptPdf(staff, deposit.id);
      if (pdfRes.success && pdfRes.blob) {
        downloadBlobFile(`bien-lai-ky-so-${deposit.code || deposit.id}.pdf`, pdfRes.blob);
      } else {
        setCsvError(signed.message || pdfRes.message || 'Không thể xuất biên lai PDF ký số');
      }
    } finally {
      setSigningId(null);
    }
  };

  const handleExportCsv = async () => {
    setExporting(true);
    setCsvError('');
    try {
      if (activeView === 'AML') {
        const now = new Date().toISOString().split('T')[0];
        const headers =
          '\ufeffMã Giao Dịch,Mã GD Tham Chiếu,Loại GD,Số Tiền (VND),Phí GD,Ví Nguồn,Ví Đích,Trạng Thái,Thời Gian,Tiêu Chuẩn Pháp Lý\n';
        const rows = amlTransactions
          .map(
            (tx) =>
              `"${tx.id}","${tx.transactionCode || tx.id}","${tx.type}",${tx.amount},${tx.fee || 0},"${tx.sourceWalletId || ''}","${tx.targetWalletId || ''}","${tx.status}","${tx.createdAt || tx.timestamp || ''}","Luật PCRT 2022 (Ngưỡng >= ${formatCurrency(amlThreshold)})"`
          )
          .join('\n');

        const csvBlob = new Blob([headers + rows], { type: 'text/csv;charset=utf-8;' });
        const url = window.URL.createObjectURL(csvBlob);
        const a = document.createElement('a');
        a.href = url;
        a.download = `bao-cao-aml-gia-tri-lon-${now}.csv`;
        document.body.appendChild(a);
        a.click();
        window.URL.revokeObjectURL(url);
        document.body.removeChild(a);
      } else {
        const blob = await ApiService.exportTransactionsCsv(staff);
        if (blob && blob.size > 0) {
          const url = window.URL.createObjectURL(blob);
          const a = document.createElement('a');
          a.href = url;
          a.download = `transactions-statement-${new Date().toISOString().split('T')[0]}.csv`;
          document.body.appendChild(a);
          a.click();
          window.URL.revokeObjectURL(url);
          document.body.removeChild(a);
        } else {
          // Fallback: tạo CSV từ dữ liệu deposits hiện tại
          const headers = '\ufeffMã GD,Họ Tên Khách Hàng,Số Tài Khoản,Số Tiền,Trạng Thái,Thời Gian\n';
          const rows = deposits
            .map((d) => `"${d.code}","${d.customerName}","${d.accountNumber}",${d.amount},"${d.status}","${d.timestamp}"`)
            .join('\n');
          const csvBlob = new Blob([headers + rows], { type: 'text/csv;charset=utf-8;' });
          const url = window.URL.createObjectURL(csvBlob);
          const a = document.createElement('a');
          a.href = url;
          a.download = `transactions-local-${new Date().toISOString().split('T')[0]}.csv`;
          document.body.appendChild(a);
          a.click();
          window.URL.revokeObjectURL(url);
          document.body.removeChild(a);
        }
      }
    } catch (e: any) {
      setCsvError('Lỗi xuất sao kê CSV: ' + (e?.message || 'Không xác định'));
    } finally {
      setExporting(false);
    }
  };

  const filteredDeposits = deposits.filter((d) => {
    if (!searchTerm.trim()) return true;
    const term = searchTerm.toLowerCase();
    return (
      d.code.toLowerCase().includes(term) ||
      d.customerName.toLowerCase().includes(term) ||
      d.accountNumber.toLowerCase().includes(term)
    );
  });

  const filteredAmlTransactions = amlTransactions.filter((tx) => {
    if (!searchTerm.trim()) return true;
    const term = searchTerm.toLowerCase();
    return (
      tx.id.toLowerCase().includes(term) ||
      (tx.transactionCode && tx.transactionCode.toLowerCase().includes(term)) ||
      (tx.sourceWalletId && tx.sourceWalletId.toLowerCase().includes(term)) ||
      (tx.targetWalletId && tx.targetWalletId.toLowerCase().includes(term))
    );
  });

  const totalAmlAmount = amlTransactions.reduce((acc, tx) => acc + (tx.amount || 0), 0);

  return (
    <SectionCard
      title="Nhật ký giao dịch & AML"
      description={activeView === 'AML' ? amlStandardText : 'Tra cứu giao dịch nạp tiền tại quầy và xuất chứng từ'}
      icon={activeView === 'AML' ? <ShieldAlert /> : <History />}
      actions={
        <>
          <Button variant="outline" size="sm" onClick={handleExportCsv} disabled={exporting}>
            {exporting ? <Spinner /> : <Download />}
            {activeView === 'AML' ? 'Xuất Báo Cáo AML' : 'Xuất CSV'}
          </Button>
          <StatusBadge tone="success" icon={<CheckCircle2 />} label="Realtime Outbox" />
        </>
      }
    >
      {csvError ? <ErrorAlert>{csvError}</ErrorAlert> : null}

      <div className="flex flex-col gap-3">
        <Tabs value={activeView} onValueChange={(v) => setActiveView(v as 'STANDARD' | 'AML')}>
          <TabsList className="w-full sm:w-auto">
            <TabsTrigger value="STANDARD" className="gap-1.5">
              <History />
              Giao Dịch Quầy
            </TabsTrigger>
            <TabsTrigger value="AML" className="gap-1.5">
              <ShieldAlert />
              Giám Sát AML &ge; 400M
            </TabsTrigger>
          </TabsList>
        </Tabs>

        <SearchInput
          value={searchTerm}
          onChange={setSearchTerm}
          placeholder={activeView === 'AML' ? 'Lọc theo Mã GD hoặc Wallet ID...' : 'Lọc theo Mã GD hoặc Số tài khoản...'}
          className="w-full"
        />
      </div>

      {activeView === 'AML' && (
        <Alert variant="destructive" className="bg-red-500/5">
          <ShieldAlert />
          <AlertTitle className="flex flex-wrap items-center justify-between gap-2">
            <span>Tuân thủ Luật Phòng, chống rửa tiền 2022</span>
            <div className="flex items-center gap-2">
              <span className="font-normal text-muted-foreground text-xs">Ngưỡng:</span>
              <Select value={String(amlThreshold)} onValueChange={(v) => setAmlThreshold(Number(v))}>
                <SelectTrigger size="sm" className="w-auto min-w-44 bg-background text-foreground">
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value="400000000">&ge; 400 Triệu (PCRT 2022)</SelectItem>
                  <SelectItem value="500000000">&ge; 500 Triệu</SelectItem>
                  <SelectItem value="1000000000">&ge; 1 Tỷ Đồng</SelectItem>
                  <SelectItem value="50000000">&ge; 50 Triệu (Mở rộng)</SelectItem>
                </SelectContent>
              </Select>
              <Button
                type="button"
                variant="outline"
                size="icon-sm"
                onClick={() => loadAmlTransactions(amlThreshold)}
                title="Làm mới dữ liệu AML"
                aria-label="Làm mới dữ liệu AML"
                className="text-foreground"
              >
                <RefreshCw className={amlLoading ? 'animate-spin' : ''} />
              </Button>
            </div>
          </AlertTitle>
          <AlertDescription className="mt-1 flex flex-wrap items-center justify-between gap-2 text-xs">
            <span>
              Phát hiện: <strong className="font-mono text-destructive">{amlTransactions.length}</strong> giao dịch giá trị lớn
            </span>
            <span>
              Tổng giá trị kiểm soát: <strong className="font-mono text-foreground">{formatCurrency(totalAmlAmount)}</strong>
            </span>
          </AlertDescription>
        </Alert>
      )}

      {activeView === 'STANDARD' ? (
        <Table className="text-xs [&_th]:px-2 [&_td]:px-2">
          <TableHeader>
            <TableRow>
              <TableHead>Mã GD / Thời gian</TableHead>
              <TableHead>Khách hàng</TableHead>
              <TableHead className="text-right">Số tiền</TableHead>
              <TableHead className="text-right">Trạng thái / Phiếu</TableHead>
            </TableRow>
          </TableHeader>
          <TableBody>
            {filteredDeposits.length === 0 ? (
              <TableRow>
                <TableCell colSpan={4}>
                  <EmptyState
                    icon={<History />}
                    message="Không tìm thấy giao dịch nạp quầy nào phù hợp"
                    hint="Thử xóa bộ lọc tìm kiếm hoặc lập lệnh nộp tiền mới"
                  />
                </TableCell>
              </TableRow>
            ) : (
              filteredDeposits.map((d) => (
                <TableRow key={d.id}>
                  <TableCell>
                    <div className="max-w-[110px] truncate font-mono font-semibold text-muted-foreground" title={d.code}>
                      {d.code}
                    </div>
                    <div className="text-[11px] text-muted-foreground">
                      {d.timestamp ? new Date(d.timestamp).toLocaleString('vi-VN') : '—'}
                    </div>
                  </TableCell>
                  <TableCell>
                    <div className="max-w-[115px] truncate font-medium" title={d.customerName}>{d.customerName}</div>
                    <div className="max-w-[115px] truncate font-mono text-muted-foreground text-[11px]" title={d.phoneNumber || d.accountNumber}>
                      {d.phoneNumber || d.accountNumber}
                    </div>
                  </TableCell>
                  <TableCell className="whitespace-nowrap text-right font-mono font-semibold text-emerald-600 tabular-nums dark:text-emerald-400">
                    +{formatCurrency(d.amount)}
                  </TableCell>
                  <TableCell className="text-right">
                    <div className="flex flex-wrap items-center justify-end gap-1.5">
                      <StatusBadge
                        tone={d.status === 'COMPLETED' ? 'success' : d.status === 'PENDING_APPROVAL' ? 'warning' : 'negative'}
                        icon={
                          d.status === 'COMPLETED' ? (
                            <CheckCircle2 />
                          ) : d.status === 'PENDING_APPROVAL' ? (
                            <Clock />
                          ) : (
                            <XCircle />
                          )
                        }
                        label={
                          d.status === 'COMPLETED'
                            ? 'Thành công'
                            : d.status === 'PENDING_APPROVAL'
                              ? 'Chờ duyệt'
                              : 'Từ chối'
                        }
                      />
                      {d.status === 'COMPLETED' ? (
                        <>
                          <Button type="button" variant="outline" size="xs" onClick={() => onReceipt(d)}>
                            <Printer />
                            In Phiếu
                          </Button>
                          {staff && typeof ApiService.downloadReceiptPdf === 'function' ? (
                            <Button
                              type="button"
                              variant="outline"
                              size="xs"
                              onClick={async () => {
                                const blob = await ApiService.downloadReceiptPdf(staff, d.id);
                                if (blob && blob.size > 0) {
                                  downloadBlobFile(`bien-lai-${d.code || d.id}.pdf`, blob);
                                } else {
                                  setCsvError('Không tải được PDF biên lai chuẩn từ transaction-service.');
                                }
                              }}
                            >
                              <Download />
                              PDF Chuẩn
                            </Button>
                          ) : null}
                          {staff && typeof ApiService.signCryptoReceipt === 'function' ? (
                            <Button
                              type="button"
                              variant="outline"
                              size="xs"
                              onClick={() => handleDownloadSignedPdf(d)}
                              disabled={signingId === d.id}
                              title="Ký số PKI Ed25519 và tải biên lai PDF"
                            >
                              <FileSignature />
                              {signingId === d.id ? 'Đang ký...' : 'PDF Ký Số'}
                            </Button>
                          ) : null}
                        </>
                      ) : null}
                    </div>
                  </TableCell>
                </TableRow>
              ))
            )}
          </TableBody>
        </Table>
      ) : (
        <Table className="text-xs [&_th]:px-2 [&_td]:px-2">
          <TableHeader>
            <TableRow>
              <TableHead>Mã giao dịch</TableHead>
              <TableHead>Loại GD</TableHead>
              <TableHead className="text-right">Số tiền</TableHead>
              <TableHead>Ví nguồn &rarr; Ví đích</TableHead>
              <TableHead>Pháp lý AML</TableHead>
            </TableRow>
          </TableHeader>
          <TableBody>
            {amlLoading ? (
              Array.from({ length: 4 }).map((_, i) => (
                <TableRow key={i}>
                  <TableCell colSpan={5}>
                    <Skeleton className="h-8 w-full" />
                  </TableCell>
                </TableRow>
              ))
            ) : filteredAmlTransactions.length === 0 ? (
              <TableRow>
                <TableCell colSpan={5}>
                  <EmptyState
                    icon={<ShieldAlert />}
                    message={`Không có giao dịch nào >= ${formatCurrency(amlThreshold)} trong hệ thống`}
                  />
                </TableCell>
              </TableRow>
            ) : (
              filteredAmlTransactions.map((tx) => (
                <TableRow key={tx.id}>
                  <TableCell>
                    <div className="font-mono text-xs font-semibold text-destructive">
                      {tx.transactionCode || tx.id}
                    </div>
                    <div className="text-muted-foreground text-[11px]">
                      {tx.createdAt ? new Date(tx.createdAt).toLocaleString('vi-VN') : ''}
                    </div>
                  </TableCell>
                  <TableCell>
                    <Badge variant="outline" className="font-mono text-[11px]">
                      {tx.type}
                    </Badge>
                  </TableCell>
                  <TableCell className="text-right font-mono font-semibold text-destructive tabular-nums">
                    {formatCurrency(tx.amount)}
                  </TableCell>
                  <TableCell className="text-xs">
                    <div className="font-mono text-muted-foreground">
                      Từ: {tx.sourceWalletId ? `${tx.sourceWalletId.substring(0, 10)}...` : 'Két quỹ chi nhánh'}
                    </div>
                    <div className="font-mono font-medium">
                      Đến: {tx.targetWalletId ? `${tx.targetWalletId.substring(0, 10)}...` : 'Ví thụ hưởng'}
                    </div>
                  </TableCell>
                  <TableCell>
                    <StatusBadge tone="negative" icon={<ShieldAlert />} label="Báo cáo NHNN" />
                  </TableCell>
                </TableRow>
              ))
            )}
          </TableBody>
        </Table>
      )}
    </SectionCard>
  );
}
