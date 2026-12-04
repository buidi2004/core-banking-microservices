import React, { useCallback, useEffect, useMemo, useState } from 'react';
import { CreditCard, Lock, Plus, RefreshCw, Settings2, ShieldAlert, Unlock, CheckCircle2, ShieldCheck, Terminal } from 'lucide-react';
import { AdminCardRecord, CardAuthorizeResult, LoggedInStaff } from '../types';
import { ApiService } from '../api';
import { formatCurrency } from '../utils';
import { Alert, AlertDescription } from '@/components/ui/alert';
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
import { SectionCard } from '@/components/shared/SectionCard';
import { StatCard, StatCardTone } from '@/components/shared/StatCard';
import { StatusBadge } from '@/components/shared/StatusBadge';
import { EmptyState, ErrorAlert, Field, SearchInput, Spinner } from '@/components/shared/form';

interface CardManagementProps {
  currentStaff: LoggedInStaff;
}

export function CardManagement({ currentStaff }: CardManagementProps) {
  const [cards, setCards] = useState<AdminCardRecord[]>([]);
  const [loading, setLoading] = useState(false);
  const [query, setQuery] = useState('');
  const [statusFilter, setStatusFilter] = useState('ALL');
  const [busyId, setBusyId] = useState<string | null>(null);
  const [notice, setNotice] = useState<{ type: 'success' | 'error'; text: string } | null>(null);
  const [issueOpen, setIssueOpen] = useState(false);
  const [issueUserId, setIssueUserId] = useState('');
  const [issueHolder, setIssueHolder] = useState('');
  const [issueType, setIssueType] = useState<'debit' | 'credit' | 'virtual'>('debit');
  const [issuePhysical, setIssuePhysical] = useState(true);
  const [issueAddress, setIssueAddress] = useState('Chi nhánh Quận 1, TP.HCM');
  const [settingsCard, setSettingsCard] = useState<AdminCardRecord | null>(null);
  const [setOnline, setSetOnline] = useState(true);
  const [setIntl, setSetIntl] = useState(false);
  const [setContactless, setSetContactless] = useState(true);
  const [setAtm, setSetAtm] = useState(true);
  const [setLimit, setSetLimit] = useState('50000000');
  const [authCard, setAuthCard] = useState<AdminCardRecord | null>(null);
  const [authAmount, setAuthAmount] = useState('250000');
  const [authChannel, setAuthChannel] = useState<'POS' | 'ATM' | 'ECOM' | 'CONTACTLESS'>('POS');
  const [authMerchant, setAuthMerchant] = useState('SENHONG-POS-01');
  const [authPinVerified, setAuthPinVerified] = useState(true);
  const [authResult, setAuthResult] = useState<CardAuthorizeResult | null>(null);

  const loadCards = useCallback(async () => {
    setLoading(true);
    const res = await ApiService.fetchAdminCards(currentStaff);
    setLoading(false);
    if (res.success) {
      setCards(res.data);
    } else {
      setNotice({ type: 'error', text: res.message || 'Không tải được danh sách thẻ từ card-service' });
    }
  }, [currentStaff]);

  useEffect(() => {
    loadCards();
  }, [loadCards]);

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase();
    return cards.filter((c) => {
      if (statusFilter !== 'ALL' && c.status !== statusFilter) return false;
      if (!q) return true;
      return (
        c.maskedNumber.toLowerCase().includes(q) ||
        c.holder.toLowerCase().includes(q) ||
        (c.userId || '').toLowerCase().includes(q) ||
        c.scheme.toLowerCase().includes(q) ||
        c.title.toLowerCase().includes(q)
      );
    });
  }, [cards, query, statusFilter]);

  const handleStatusChange = async (card: AdminCardRecord, status: 'ACTIVE' | 'LOCKED' | 'BLOCKED') => {
    setBusyId(card.id);
    setNotice(null);
    const res = await ApiService.updateAdminCardStatus(currentStaff, card.id, status);
    setBusyId(null);
    if (res.success && res.data) {
      setCards((prev) => prev.map((c) => (c.id === card.id ? res.data! : c)));
      setNotice({ type: 'success', text: `Đã cập nhật trạng thái thẻ ${card.maskedNumber} sang ${res.data.status}.` });
    } else {
      setNotice({ type: 'error', text: res.message || 'Lỗi cập nhật trạng thái thẻ' });
    }
  };

  const handleIssueCard = async (e: React.FormEvent) => {
    e.preventDefault();
    setNotice(null);
    const res = await ApiService.issueCard(currentStaff, {
      userId: issueUserId.trim() || undefined,
      targetUserId: issueUserId.trim() || undefined,
      holderName: issueHolder.trim() || undefined,
      type: issueType,
      physical: issuePhysical,
      deliveryAddress: issueAddress.trim() || undefined,
    });
    if (res.success && res.data) {
      setCards((prev) => [res.data!, ...prev]);
      setNotice({ type: 'success', text: `Đã phát hành thẻ ${res.data.maskedNumber} (${res.data.scheme}) cho ${res.data.holder}.` });
      setIssueOpen(false);
    } else {
      setNotice({ type: 'error', text: res.message || 'Phát hành thẻ thất bại' });
    }
  };

  const openSettingsDialog = (c: AdminCardRecord) => {
    setSettingsCard(c);
    setSetOnline(c.onlinePayment);
    setSetIntl(c.intlPayment);
    setSetContactless(c.contactless);
    setSetAtm(c.atmWithdraw);
    setSetLimit(String(c.limit || 0));
  };

  const handleSaveSettings = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!settingsCard) return;
    setBusyId(settingsCard.id);
    const res = await ApiService.updateCardSettings(currentStaff, settingsCard.id, {
      onlinePayment: setOnline,
      intlPayment: setIntl,
      contactless: setContactless,
      atmWithdraw: setAtm,
      limit: Math.max(0, Number(setLimit) || 0),
    });
    setBusyId(null);
    if (res.success && res.data) {
      setCards((prev) => prev.map((c) => (c.id === settingsCard.id ? res.data! : c)));
      setNotice({ type: 'success', text: `Đã cập nhật kênh & hạn mức cho thẻ ${settingsCard.maskedNumber}.` });
      setSettingsCard(null);
    } else {
      setNotice({ type: 'error', text: res.message || 'Cập nhật tính năng thẻ thất bại' });
    }
  };

  const handleTestAuthorize = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!authCard) return;
    setBusyId(authCard.id);
    setAuthResult(null);
    const nowNum = String(Date.now());
    const res = await ApiService.authorizeCardIso8583(currentStaff, authCard.id, {
      amountVnd: Math.max(1, Number(authAmount) || 0),
      currency: 'VND',
      channel: authChannel,
      merchantId: authMerchant.trim() || 'SENHONG-MERCHANT',
      mcc: '5411',
      stan: nowNum.slice(-6),
      rrn: nowNum.slice(-12),
      pinBlockVerified: authPinVerified,
      international: false,
    });
    setBusyId(null);
    if (res.success && res.data) {
      setAuthResult(res.data);
      void loadCards();
    } else {
      setNotice({ type: 'error', text: res.message || 'Kiểm thử chuẩn chi ISO 8583 thất bại' });
    }
  };

  return (
    <SectionCard
      title="Quản lý thẻ & Switch ISO 8583 (card-service Go :8087)"
      description="Giám sát toàn bộ thẻ VISA / NAPAS / Virtual của khách hàng và khóa khẩn cấp theo chuẩn vận hành"
      icon={<CreditCard />}
      actions={
        <>
          {typeof ApiService.issueCard === 'function' ? (
            <Button type="button" size="sm" onClick={() => setIssueOpen(true)}>
              <Plus />
              Phát hành thẻ
            </Button>
          ) : null}
          <Button type="button" variant="outline" size="sm" onClick={loadCards} disabled={loading}>
            <RefreshCw className={loading ? 'animate-spin' : ''} />
            Làm mới
          </Button>
        </>
      }
    >
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
        <StatCard label="Tổng số thẻ" value={cards.length} icon={<CreditCard />} />
        <StatCardTone
          label="Đang hoạt động (ACTIVE)"
          value={cards.filter((c) => c.status === 'ACTIVE').length}
          tone="positive"
          icon={<ShieldCheck />}
        />
        <StatCardTone
          label="Đang khóa / Chặn"
          value={cards.filter((c) => c.status !== 'ACTIVE').length}
          tone="warning"
          icon={<Lock />}
        />
      </div>

      <div className="flex flex-col gap-3 sm:flex-row">
        <SearchInput
          value={query}
          onChange={setQuery}
          placeholder="Tìm theo tên chủ thẻ, 4 số cuối, userId, VISA/NAPAS..."
          className="flex-1"
        />
        <Select value={statusFilter} onValueChange={setStatusFilter}>
          <SelectTrigger className="w-full sm:w-48">
            <SelectValue />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="ALL">Tất cả trạng thái</SelectItem>
            <SelectItem value="ACTIVE">ACTIVE</SelectItem>
            <SelectItem value="LOCKED">LOCKED</SelectItem>
            <SelectItem value="BLOCKED">BLOCKED</SelectItem>
          </SelectContent>
        </Select>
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

      <Table>
        <TableHeader>
          <TableRow>
            <TableHead>Số thẻ / Loại</TableHead>
            <TableHead>Chủ thẻ / User ID</TableHead>
            <TableHead className="text-right">Hạn mức / Khả dụng</TableHead>
            <TableHead>Kênh thanh toán</TableHead>
            <TableHead>Trạng thái</TableHead>
            <TableHead className="text-right">Thao tác</TableHead>
          </TableRow>
        </TableHeader>
        <TableBody>
          {loading && cards.length === 0 ? (
            Array.from({ length: 4 }).map((_, i) => (
              <TableRow key={i}>
                <TableCell colSpan={6}>
                  <Skeleton className="h-8 w-full" />
                </TableCell>
              </TableRow>
            ))
          ) : filtered.length === 0 ? (
            <TableRow>
              <TableCell colSpan={6}>
                <EmptyState icon={<CreditCard />} message="Không có thẻ nào khớp bộ lọc." />
              </TableCell>
            </TableRow>
          ) : (
            filtered.map((c) => (
              <TableRow key={c.id}>
                <TableCell>
                  <div className="font-mono font-semibold">{c.maskedNumber}</div>
                  <div className="text-muted-foreground text-xs">
                    {c.scheme} • {c.type.toUpperCase()} • {c.expiry}
                  </div>
                </TableCell>
                <TableCell>
                  <div className="font-medium">{c.holder}</div>
                  <div className="font-mono text-muted-foreground text-xs">{c.userId || c.id.slice(0, 12)}</div>
                </TableCell>
                <TableCell className="text-right">
                  <div className="font-mono font-semibold tabular-nums">{formatCurrency(c.available)}</div>
                  <div className="font-mono text-muted-foreground text-xs tabular-nums">
                    / {formatCurrency(c.limit)}
                  </div>
                </TableCell>
                <TableCell>
                  <span className="font-mono text-muted-foreground text-xs">
                    {c.onlinePayment ? 'ECOM' : '—'} • {c.intlPayment ? 'INTL' : 'DOM'} •{' '}
                    {c.atmWithdraw ? 'ATM' : '—'} • {c.contactless ? 'NFC' : '—'}
                  </span>
                </TableCell>
                <TableCell>
                  <StatusBadge status={c.status} />
                </TableCell>
                <TableCell className="text-right">
                  <div className="inline-flex flex-wrap justify-end gap-1.5">
                    {c.status !== 'ACTIVE' ? (
                      <Button
                        type="button"
                        variant="outline"
                        size="xs"
                        disabled={busyId === c.id}
                        onClick={() => handleStatusChange(c, 'ACTIVE')}
                      >
                        {busyId === c.id ? <Spinner /> : <Unlock />}
                        Mở khóa
                      </Button>
                    ) : (
                      <Button
                        type="button"
                        variant="outline"
                        size="xs"
                        disabled={busyId === c.id}
                        onClick={() => handleStatusChange(c, 'LOCKED')}
                      >
                        {busyId === c.id ? <Spinner /> : <Lock />}
                        Khóa tạm
                      </Button>
                    )}
                    {c.status !== 'BLOCKED' ? (
                      <Button
                        type="button"
                        variant="destructive"
                        size="xs"
                        disabled={busyId === c.id}
                        onClick={() => handleStatusChange(c, 'BLOCKED')}
                      >
                        <ShieldAlert />
                        Chặn vĩnh viễn
                      </Button>
                    ) : null}
                    {typeof ApiService.updateCardSettings === 'function' ? (
                      <Button
                        type="button"
                        variant="outline"
                        size="xs"
                        disabled={busyId === c.id}
                        onClick={() => openSettingsDialog(c)}
                      >
                        <Settings2 />
                        Cấu hình
                      </Button>
                    ) : null}
                    {typeof ApiService.authorizeCardIso8583 === 'function' ? (
                      <Button
                        type="button"
                        variant="outline"
                        size="xs"
                        disabled={busyId === c.id}
                        onClick={() => { setAuthCard(c); setAuthResult(null); }}
                      >
                        <Terminal />
                        Test ISO 8583
                      </Button>
                    ) : null}
                  </div>
                </TableCell>
              </TableRow>
            ))
          )}
        </TableBody>
      </Table>

      <Dialog open={issueOpen} onOpenChange={setIssueOpen}>
        <DialogContent className="sm:max-w-md">
          <DialogHeader>
            <DialogTitle>Phát hành thẻ mới (`/api/v1/cards/issue`)</DialogTitle>
            <DialogDescription>Cấp thẻ VISA / NAPAS / Virtual eCard cho khách hàng</DialogDescription>
          </DialogHeader>
          <form onSubmit={handleIssueCard} className="flex flex-col gap-3">
            <Field label="User ID khách hàng (để trống = tài khoản hiện tại)">
              <Input value={issueUserId} onChange={(e) => setIssueUserId(e.target.value)} className="font-mono text-xs" placeholder="UUID khách hàng..." />
            </Field>
            <Field label="Tên in trên thẻ (Holder)">
              <Input value={issueHolder} onChange={(e) => setIssueHolder(e.target.value)} placeholder="NGUYEN VAN A" />
            </Field>
            <Field label="Loại thẻ">
              <Select value={issueType} onValueChange={(v) => setIssueType(v as 'debit' | 'credit' | 'virtual')}>
                <SelectTrigger><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="debit">NAPAS Debit Chip</SelectItem>
                  <SelectItem value="credit">VISA Signature Credit</SelectItem>
                  <SelectItem value="virtual">Virtual eCard</SelectItem>
                </SelectContent>
              </Select>
            </Field>
            <label className="flex items-center gap-2 text-xs">
              <input type="checkbox" checked={issuePhysical} onChange={(e) => setIssuePhysical(e.target.checked)} />
              Phát hành thẻ vật lý giao tận nơi
            </label>
            <Field label="Địa chỉ nhận thẻ">
              <Input value={issueAddress} onChange={(e) => setIssueAddress(e.target.value)} />
            </Field>
            <DialogFooter>
              <Button type="button" variant="outline" onClick={() => setIssueOpen(false)}>Hủy</Button>
              <Button type="submit">Xác nhận phát hành</Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>

      <Dialog open={Boolean(settingsCard)} onOpenChange={(open) => { if (!open) setSettingsCard(null); }}>
        <DialogContent className="sm:max-w-md">
          <DialogHeader>
            <DialogTitle>Cấu hình thẻ {settingsCard?.maskedNumber}</DialogTitle>
            <DialogDescription>Bật/tắt kênh thanh toán &amp; cập nhật hạn mức thẻ (`PUT /settings`)</DialogDescription>
          </DialogHeader>
          <form onSubmit={handleSaveSettings} className="flex flex-col gap-3 text-xs">
            <label className="flex items-center gap-2"><input type="checkbox" checked={setOnline} onChange={(e) => setSetOnline(e.target.checked)} /> Thanh toán trực tuyến (ECOM)</label>
            <label className="flex items-center gap-2"><input type="checkbox" checked={setIntl} onChange={(e) => setSetIntl(e.target.checked)} /> Thanh toán quốc tế (INTL)</label>
            <label className="flex items-center gap-2"><input type="checkbox" checked={setContactless} onChange={(e) => setSetContactless(e.target.checked)} /> Chạm không tiếp xúc (NFC Contactless)</label>
            <label className="flex items-center gap-2"><input type="checkbox" checked={setAtm} onChange={(e) => setSetAtm(e.target.checked)} /> Rút tiền tại cây ATM</label>
            <Field label="Hạn mức chi tiêu (VND)">
              <Input type="number" value={setLimit} onChange={(e) => setSetLimit(e.target.value)} className="font-mono" />
            </Field>
            <DialogFooter>
              <Button type="button" variant="outline" onClick={() => setSettingsCard(null)}>Hủy</Button>
              <Button type="submit">Lưu cấu hình</Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>

      <Dialog open={Boolean(authCard)} onOpenChange={(open) => { if (!open) setAuthCard(null); }}>
        <DialogContent className="sm:max-w-md">
          <DialogHeader>
            <DialogTitle>Test Chuẩn chi ISO 8583 — {authCard?.maskedNumber}</DialogTitle>
            <DialogDescription>Gửi giả lập MTI 0100 tới `card-auth-switch` gRPC qua `/authorize`</DialogDescription>
          </DialogHeader>
          <form onSubmit={handleTestAuthorize} className="flex flex-col gap-3 text-xs">
            <Field label="Số tiền giao dịch (VND)">
              <Input type="number" value={authAmount} onChange={(e) => setAuthAmount(e.target.value)} className="font-mono" />
            </Field>
            <Field label="Kênh giao dịch">
              <Select value={authChannel} onValueChange={(v) => setAuthChannel(v as typeof authChannel)}>
                <SelectTrigger><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="POS">POS</SelectItem>
                  <SelectItem value="ATM">ATM</SelectItem>
                  <SelectItem value="ECOM">ECOM</SelectItem>
                  <SelectItem value="CONTACTLESS">CONTACTLESS</SelectItem>
                </SelectContent>
              </Select>
            </Field>
            <Field label="Merchant ID">
              <Input value={authMerchant} onChange={(e) => setAuthMerchant(e.target.value)} className="font-mono" />
            </Field>
            <label className="flex items-center gap-2">
              <input type="checkbox" checked={authPinVerified} onChange={(e) => setAuthPinVerified(e.target.checked)} />
              Đã xác thực PIN Block (PIN_VERIFIED)
            </label>
            {authResult ? (
              <Alert className={authResult.approved ? 'border-emerald-500/40 bg-emerald-500/10' : 'border-destructive/40 bg-destructive/10'}>
                <AlertDescription className="font-mono text-xs">
                  {authResult.approved ? 'APPROVED' : 'DECLINED'} • ISO Code: {authResult.isoResponseCode}
                  {authResult.authCode ? ` • AuthCode: ${authResult.authCode}` : ''}
                  {authResult.declineReason ? ` • Lý do: ${authResult.declineReason}` : ''}
                </AlertDescription>
              </Alert>
            ) : null}
            <DialogFooter>
              <Button type="button" variant="outline" onClick={() => setAuthCard(null)}>Đóng</Button>
              <Button type="submit">Gửi chuẩn chi 0100</Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </SectionCard>
  );
}
