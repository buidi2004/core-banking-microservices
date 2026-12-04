import React, { useMemo, useState } from 'react';
import {
  AlertCircle,
  CheckCircle2,
  Download,
  FileSpreadsheet,
  Plus,
  Send,
  Trash2,
  Upload,
  XCircle,
} from 'lucide-react';
import { ApiService } from '../api';
import {
  BatchTransferItemPayload,
  BatchTransferResponseData,
  CustomerAccount,
  LoggedInStaff,
} from '../types';
import { formatCurrency } from '../utils';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from '@/components/ui/select';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from '@/components/ui/table';
import { StatCard, StatCardTone } from '@/components/shared/StatCard';
import { StatusBadge } from '@/components/shared/StatusBadge';
import { ErrorAlert, Field, Spinner } from '@/components/shared/form';

interface BatchTransferPanelProps {
  accounts: CustomerAccount[];
  currentStaff?: LoggedInStaff | null;
  onBatchSuccess?: () => void;
}

interface DraftBatchRow {
  key: string;
  accountNumber: string;
  recipientName: string;
  amount: string;
  note: string;
}

function createEmptyRow(seed: number): DraftBatchRow {
  return {
    key: `row-${Date.now()}-${seed}-${Math.random().toString(36).slice(2, 6)}`,
    accountNumber: '',
    recipientName: '',
    amount: '1000000',
    note: '',
  };
}

export function BatchTransferPanel({
  accounts,
  currentStaff,
  onBatchSuccess,
}: BatchTransferPanelProps) {
  const senderAccounts = useMemo(() => {
    const seen = new Set<string>();
    return accounts.filter((acc) => {
      const phone = (acc.phoneNumber || '').trim();
      if (!phone || phone === 'N/A' || seen.has(phone)) return false;
      seen.add(phone);
      return true;
    });
  }, [accounts]);

  const [senderPhone, setSenderPhone] = useState(
    senderAccounts[0]?.phoneNumber || '0909876543'
  );
  const [batchName, setBatchName] = useState(
    `Chi lương theo lô ${new Date().toLocaleDateString('vi-VN')}`
  );
  const [rows, setRows] = useState<DraftBatchRow[]>([
    {
      key: 'initial-1',
      accountNumber: '0901234567',
      recipientName: 'ALICE NGUYEN',
      amount: '2500000',
      note: 'Chi lương kỳ 1',
    },
  ]);
  const [csvOpen, setCsvOpen] = useState(false);
  const [csvText, setCsvText] = useState(
    '0901234567, Alice Nguyen, 2500000, Luong thang\n0987654322, Bui Van Di, 3000000, Thuong doanh so'
  );
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState('');
  const [result, setResult] = useState<BatchTransferResponseData | null>(null);

  const senderAccount = senderAccounts.find((a) => a.phoneNumber === senderPhone);

  const parsedTotalAmount = useMemo(
    () =>
      rows.reduce((acc, row) => {
        const val = Number(row.amount);
        return Number.isFinite(val) && val > 0 ? acc + val : acc;
      }, 0),
    [rows]
  );

  const addRow = () => {
    setRows((prev) => [...prev, createEmptyRow(prev.length + 1)]);
  };

  const removeRow = (key: string) => {
    setRows((prev) => (prev.length > 1 ? prev.filter((r) => r.key !== key) : prev));
  };

  const updateRow = (key: string, field: keyof DraftBatchRow, value: string) => {
    setRows((prev) =>
      prev.map((row) => (row.key === key ? { ...row, [field]: value } : row))
    );
  };

  const handleImportCsv = () => {
    const lines = csvText
      .split(/\r?\n/)
      .map((l) => l.trim())
      .filter(Boolean);
    if (lines.length === 0) {
      setError('Không có dòng dữ liệu CSV nào để nhập.');
      return;
    }

    const imported: DraftBatchRow[] = [];
    for (let i = 0; i < lines.length; i += 1) {
      const parts = lines[i].split(/[,\t;]/).map((p) => p.trim());
      const accountNumber = parts[0] || '';
      if (!accountNumber) continue;
      // Bỏ qua dòng tiêu đề nếu có
      if (
        i === 0 &&
        /account|sdt|phone|tai khoan/i.test(accountNumber) &&
        !/^\d+$/.test(accountNumber)
      ) {
        continue;
      }
      const recipientName = parts[1] || '';
      const rawAmount = (parts[2] || '0').replace(/[^\d]/g, '');
      const note = parts[3] || '';
      imported.push({
        key: `csv-${Date.now()}-${i}`,
        accountNumber,
        recipientName,
        amount: rawAmount || '1000',
        note,
      });
    }

    if (imported.length === 0) {
      setError('Không đọc được dòng hợp lệ nào. Định dạng: SĐT/Mã ví, Tên người nhận, Số tiền, Ghi chú');
      return;
    }
    setError('');
    setRows(imported);
    setCsvOpen(false);
  };

  const handleExportResultCsv = () => {
    if (!result) return;
    const header =
      '\ufeffBatchID,BatchName,TaiKhoanNhan,NguoiNhan,SoTienVND,TrangThai,TransactionID,Loi\n';
    const body = result.items
      .map(
        (item) =>
          `"${result.batchId}","${result.batchName}","${item.accountNumber}","${item.recipientName || ''}",${item.amount},"${item.status}","${item.transactionId || ''}","${item.errorMessage || ''}"`
      )
      .join('\n');
    const blob = new Blob([header + body], { type: 'text/csv;charset=utf-8;' });
    const url = window.URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = `ket_qua_chi_lo_${result.batchId}.csv`;
    document.body.appendChild(link);
    link.click();
    window.URL.revokeObjectURL(url);
    document.body.removeChild(link);
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError('');
    setResult(null);

    if (!senderPhone.trim()) {
      setError('Vui lòng chọn ví nguồn trích nợ cho lệnh chi theo lô.');
      return;
    }

    const items: BatchTransferItemPayload[] = [];
    for (let i = 0; i < rows.length; i += 1) {
      const r = rows[i];
      const acct = r.accountNumber.trim();
      const amt = Number(r.amount);
      if (!acct) {
        setError(`Dòng #${i + 1}: Số tài khoản / SĐT người nhận không được để trống.`);
        return;
      }
      if (!Number.isFinite(amt) || amt < 1000) {
        setError(`Dòng #${i + 1}: Số tiền chuyển tối thiểu là 1.000 VND.`);
        return;
      }
      items.push({
        accountNumber: acct,
        recipientName: r.recipientName.trim() || undefined,
        amount: Math.round(amt),
        note: r.note.trim() || undefined,
      });
    }

    if (senderAccount && parsedTotalAmount > senderAccount.balance) {
      setError(
        `Số dư ví nguồn không đủ (${formatCurrency(senderAccount.balance)}) cho tổng chi theo lô ${formatCurrency(parsedTotalAmount)}.`
      );
      return;
    }

    setSubmitting(true);
    try {
      const res = await ApiService.executeBatchTransfer(currentStaff ?? null, {
        sourceWalletId: senderAccount?.userId,
        sourcePhone: senderPhone.trim(),
        batchName: batchName.trim() || undefined,
        items,
      });
      if (res.success && res.data) {
        setResult(res.data);
        onBatchSuccess?.();
      } else {
        setError(res.message || 'Không thể thực thi chuyển tiền theo lô.');
      }
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div className="flex flex-col gap-4">
      <form onSubmit={handleSubmit} noValidate className="flex flex-col gap-4">
        {error ? <ErrorAlert>{error}</ErrorAlert> : null}

        <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
          <Field label="Ví nguồn chi hộ (trích nợ)" htmlFor="batch-sender">
            <Select value={senderPhone} onValueChange={setSenderPhone}>
              <SelectTrigger id="batch-sender" className="w-full">
                <SelectValue placeholder="Chọn ví nguồn" />
              </SelectTrigger>
              <SelectContent>
                {senderAccounts.map((acc, idx) => (
                  <SelectItem
                    key={acc.userId || `${acc.accountNumber}-${acc.phoneNumber}-${idx}`}
                    value={acc.phoneNumber}
                  >
                    {acc.customerName} ({acc.phoneNumber}) — {formatCurrency(acc.balance)}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
            {senderAccount ? (
              <p className="text-muted-foreground text-xs">
                Khả dụng:{' '}
                <span className="font-mono font-medium text-foreground tabular-nums">
                  {formatCurrency(senderAccount.balance)}
                </span>
              </p>
            ) : null}
          </Field>

          <Field label="Tên đợt chi / Diễn giải lô" htmlFor="batch-name">
            <Input
              id="batch-name"
              value={batchName}
              onChange={(e) => setBatchName(e.target.value)}
              placeholder="Ví dụ: Chi lương tháng 12/2026"
            />
          </Field>
        </div>

        <div className="flex flex-wrap items-center justify-between gap-2">
          <div className="flex items-center gap-2 text-xs font-medium text-muted-foreground">
            <FileSpreadsheet className="size-4 text-primary" />
            <span>Danh sách người nhận ({rows.length} dòng)</span>
            <Badge variant="secondary" className="font-mono tabular-nums">
              Tổng: {formatCurrency(parsedTotalAmount)}
            </Badge>
          </div>
          <div className="flex flex-wrap gap-2">
            <Button
              type="button"
              variant="outline"
              size="xs"
              onClick={() => setCsvOpen((v) => !v)}
            >
              <Upload />
              {csvOpen ? 'Ẩn nhập CSV' : 'Nhập nhanh CSV'}
            </Button>
            <Button type="button" variant="outline" size="xs" onClick={addRow}>
              <Plus />
              Thêm người nhận
            </Button>
          </div>
        </div>

        {csvOpen ? (
          <div className="flex flex-col gap-2 rounded-lg border bg-muted/30 p-3">
            <p className="text-muted-foreground text-xs">
              Dán từng dòng theo định dạng: <code className="font-mono">SĐT hoặc UserID, Tên người nhận, Số tiền (VND), Nội dung</code>
            </p>
            <textarea
              rows={4}
              value={csvText}
              onChange={(e) => setCsvText(e.target.value)}
              className="w-full rounded-md border bg-background px-3 py-2 font-mono text-xs focus:outline-none focus:ring-2 focus:ring-ring"
              aria-label="Dữ liệu CSV danh sách chi theo lô"
            />
            <div className="flex justify-end gap-2">
              <Button type="button" variant="outline" size="xs" onClick={() => setCsvOpen(false)}>
                Hủy
              </Button>
              <Button type="button" size="xs" onClick={handleImportCsv}>
                Áp dụng vào danh sách
              </Button>
            </div>
          </div>
        ) : null}

        <div className="flex flex-col gap-2">
          {rows.map((row, idx) => (
            <div
              key={row.key}
              className="grid grid-cols-1 gap-2 rounded-lg border bg-muted/20 p-2.5 sm:grid-cols-12"
            >
              <div className="sm:col-span-3">
                <Input
                  value={row.accountNumber}
                  onChange={(e) => updateRow(row.key, 'accountNumber', e.target.value)}
                  placeholder="SĐT / UserID nhận"
                  aria-label={`Tài khoản nhận #${idx + 1}`}
                  className="font-mono text-xs"
                />
              </div>
              <div className="sm:col-span-3">
                <Input
                  value={row.recipientName}
                  onChange={(e) => updateRow(row.key, 'recipientName', e.target.value)}
                  placeholder="Tên người nhận"
                  aria-label={`Tên người nhận #${idx + 1}`}
                  className="text-xs"
                />
              </div>
              <div className="sm:col-span-3">
                <Input
                  type="number"
                  min={1000}
                  step={10000}
                  value={row.amount}
                  onChange={(e) => updateRow(row.key, 'amount', e.target.value)}
                  placeholder="Số tiền VND"
                  aria-label={`Số tiền #${idx + 1}`}
                  className="font-mono text-xs tabular-nums"
                />
              </div>
              <div className="flex gap-1.5 sm:col-span-3">
                <Input
                  value={row.note}
                  onChange={(e) => updateRow(row.key, 'note', e.target.value)}
                  placeholder="Nội dung"
                  aria-label={`Nội dung #${idx + 1}`}
                  className="text-xs"
                />
                <Button
                  type="button"
                  variant="ghost"
                  size="icon-sm"
                  onClick={() => removeRow(row.key)}
                  disabled={rows.length <= 1}
                  title="Xóa dòng"
                  aria-label={`Xóa dòng #${idx + 1}`}
                >
                  <Trash2 className="size-4 text-muted-foreground" />
                </Button>
              </div>
            </div>
          ))}
        </div>

        {senderAccount && parsedTotalAmount > senderAccount.balance ? (
          <div className="flex items-center gap-2 rounded-lg border border-destructive/30 bg-destructive/5 px-3 py-2 text-xs text-destructive">
            <AlertCircle className="size-4 shrink-0" />
            <span>
              Tổng lệnh chi ({formatCurrency(parsedTotalAmount)}) đang vượt số dư khả dụng của ví nguồn ({formatCurrency(senderAccount.balance)}).
            </span>
          </div>
        ) : null}

        <Button
          type="submit"
          size="lg"
          className="w-full"
          disabled={submitting || rows.length === 0}
        >
          {submitting ? (
            <>
              <Spinner />
              <span>Đang thực thi Saga chi theo lô ({rows.length} lệnh)...</span>
            </>
          ) : (
            <>
              <Send />
              <span>
                Thực thi chi theo lô ({rows.length} giao dịch — {formatCurrency(parsedTotalAmount)})
              </span>
            </>
          )}
        </Button>
      </form>

      {result ? (
        <div className="flex flex-col gap-3 rounded-lg border bg-muted/20 p-4">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div>
              <p className="font-mono text-xs font-semibold">{result.batchId}</p>
              <p className="text-muted-foreground text-xs">{result.batchName}</p>
            </div>
            <Button type="button" variant="outline" size="xs" onClick={handleExportResultCsv}>
              <Download />
              Xuất kết quả CSV
            </Button>
          </div>

          <div className="grid grid-cols-1 gap-2 sm:grid-cols-3">
            <StatCardTone
              label="Thành công"
              value={`${result.successCount}/${result.totalCount}`}
              tone="positive"
              icon={<CheckCircle2 />}
            />
            <StatCardTone
              label="Thất bại"
              value={`${result.failedCount}/${result.totalCount}`}
              tone={result.failedCount > 0 ? 'negative' : 'default'}
              icon={<XCircle />}
            />
            <StatCard
              label="Giá trị đã chi"
              value={formatCurrency(result.successAmount)}
              hint={`Tổng yêu cầu: ${formatCurrency(result.totalAmount)}`}
            />
          </div>

          <Table className="text-xs">
            <TableHeader>
              <TableRow>
                <TableHead>Người nhận</TableHead>
                <TableHead className="text-right">Số tiền</TableHead>
                <TableHead>Trạng thái</TableHead>
                <TableHead>Mã GD / Ghi chú</TableHead>
              </TableRow>
            </TableHeader>
            <TableBody>
              {result.items.map((item, idx) => (
                <TableRow key={`${item.accountNumber}-${idx}`}>
                  <TableCell>
                    <div className="font-mono font-medium">{item.accountNumber}</div>
                    {item.recipientName ? (
                      <div className="text-muted-foreground text-[11px]">{item.recipientName}</div>
                    ) : null}
                  </TableCell>
                  <TableCell className="text-right font-mono font-semibold tabular-nums">
                    {formatCurrency(item.amount)}
                  </TableCell>
                  <TableCell>
                    <StatusBadge
                      tone={item.status === 'SUCCESS' ? 'success' : 'negative'}
                      label={item.status}
                    />
                  </TableCell>
                  <TableCell className="font-mono text-[11px]">
                    {item.transactionId ? (
                      <span className="text-emerald-600 dark:text-emerald-400">{item.transactionId}</span>
                    ) : (
                      <span className="text-destructive">{item.errorMessage || '—'}</span>
                    )}
                  </TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        </div>
      ) : null}
    </div>
  );
}
