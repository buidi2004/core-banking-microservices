import React, { useState, useMemo, useEffect } from 'react';
import { CustomerAccount, SearchMethod, LoggedInStaff } from '../types';
import { AUTO_APPROVE_LIMIT } from '../data';
import { formatCurrency, numberToVietnameseWords } from '../utils';
import { ApiService } from '../api';
import { Phone, IdCard, Wallet, Search, ShieldCheck, AlertCircle, Banknote, Zap, ShieldAlert, ArrowRight, Lock } from 'lucide-react';
import { cn } from 'cn';
import { Avatar, AvatarFallback } from '@/components/ui/avatar';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Tabs, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { SectionCard } from '@/components/shared/SectionCard';
import { StatusBadge } from '@/components/shared/StatusBadge';
import { ErrorAlert, Field, Spinner } from '@/components/shared/form';

interface TellerFormProps {
  onSubmit: (data: {
    accountNumber: string;
    customerName: string;
    citizenId: string;
    phoneNumber: string;
    amount: number;
    note: string;
  }) => void | Promise<void>;
  accounts: CustomerAccount[];
  currentStaff?: LoggedInStaff | null;
}

const MIN_DEPOSIT_AMOUNT = 100_000;

export function TellerForm({ onSubmit, accounts, currentStaff }: TellerFormProps) {
  const [searchMethod, setSearchMethod] = useState<SearchMethod>('PHONE');
  const [query, setQuery] = useState('0901234567');
  const [amount, setAmount] = useState<number>(10_000_000);
  const [note, setNote] = useState('Nộp tiền mặt tại quầy Chi nhánh Quận 1');
  const [backendCustomer, setBackendCustomer] = useState<CustomerAccount | null>(null);
  const [isSearchingBackend, setIsSearchingBackend] = useState(false);
  const [validationError, setValidationError] = useState('');
  const [isSubmitting, setIsSubmitting] = useState(false);

  // Tự động tra cứu khách hàng qua Backend thời gian thực theo SĐT / Số CCCD / Mã ví
  useEffect(() => {
    let active = true;
    const cleanQ = query.trim();
    const minLen = searchMethod === 'ACCOUNT_NUMBER' ? 4 : 9;
    if (!cleanQ || cleanQ.length < minLen) {
      setBackendCustomer(null);
      setIsSearchingBackend(false);
      return;
    }

    const localMatch = accounts.find(a => {
      if (searchMethod === 'PHONE') return a.phoneNumber.toLowerCase() === cleanQ.toLowerCase();
      if (searchMethod === 'CITIZEN_ID') return (a.citizenId || '').toLowerCase() === cleanQ.toLowerCase();
      return a.accountNumber.toLowerCase() === cleanQ.toLowerCase();
    });
    if (localMatch && localMatch.citizenId) {
      setBackendCustomer(null);
      setIsSearchingBackend(false);
      return;
    }

    setIsSearchingBackend(true);
    const timer = setTimeout(async () => {
      const res = await ApiService.lookupRecipientInfo(currentStaff, cleanQ, searchMethod);
      if (active && res && res.fullName) {
        setBackendCustomer({
          userId: res.ownerId,
          customerName: res.fullName,
          phoneNumber: res.phoneNumber || '',
          citizenId: res.citizenId || (searchMethod === 'CITIZEN_ID' ? cleanQ : 'Chưa cập nhật CCCD'),
          accountNumber: res.accountNumber || res.walletId || cleanQ,
          balance: res.balance ?? 0,
          status: res.status === 'ACTIVE' ? 'ACTIVE' : 'BLOCKED',
          kycTier: (res.kycTier as any) || 'VERIFIED_BIOMETRIC',
          branchName: 'Chi nhánh Trực tuyến (Core Banking)',
        });
      } else if (active) {
        setBackendCustomer(null);
      }
      if (active) setIsSearchingBackend(false);
    }, 250);

    return () => {
      active = false;
      clearTimeout(timer);
    };
  }, [query, searchMethod, accounts, currentStaff]);

  // Tìm kiếm khách hàng theo phương thức
  const matchedCustomer = useMemo<CustomerAccount | undefined>(() => {
    const q = query.trim().toLowerCase();
    if (!q) return undefined;
    const local = accounts.find(a => {
      if (searchMethod === 'PHONE') return a.phoneNumber.toLowerCase().includes(q);
      if (searchMethod === 'CITIZEN_ID') return (a.citizenId || '').toLowerCase().includes(q);
      return a.accountNumber.toLowerCase().includes(q);
    });
    return backendCustomer || local || undefined;
  }, [query, searchMethod, accounts, backendCustomer]);

  const isAutoApprove = amount <= AUTO_APPROVE_LIMIT;
  const isBlocked = matchedCustomer?.status === 'BLOCKED';

  const quickAmounts = [
    1_000_000, 2_000_000, 5_000_000, 10_000_000,
    20_000_000, 50_000_000, 100_000_000, 200_000_000
  ];

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setValidationError('');
    if (!matchedCustomer) {
      setValidationError('Không tìm thấy thông tin khách hàng trên hệ thống. Vui lòng tra cứu lại số điện thoại / CCCD / số tài khoản.');
      return;
    }
    if (isBlocked) {
      setValidationError('LỖI NGHIỆP VỤ: Ví của khách hàng đang ở trạng thái BỊ KHÓA (BLOCKED). Không thể thực hiện giao dịch nạp tiền.');
      return;
    }
    if (!Number.isFinite(amount) || amount <= 0) {
      setValidationError('Số tiền nộp phải lớn hơn 0 VND.');
      return;
    }
    if (amount < MIN_DEPOSIT_AMOUNT) {
      setValidationError(`Số tiền nộp tối thiểu là ${formatCurrency(MIN_DEPOSIT_AMOUNT)}.`);
      return;
    }

    setIsSubmitting(true);
    try {
      await onSubmit({
        accountNumber: matchedCustomer.accountNumber,
        customerName: matchedCustomer.customerName,
        citizenId: matchedCustomer.citizenId,
        phoneNumber: matchedCustomer.phoneNumber,
        amount,
        note,
      });
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <SectionCard
      title="Lập lệnh nộp tiền mặt vào ví điện tử"
      description="Giao dịch viên lập lệnh — hệ thống tra cứu khách hàng thời gian thực qua Core Banking"
      icon={<Banknote />}
      actions={
        <StatusBadge tone="success" icon={<ShieldCheck />} label="Quầy giao dịch: BR_Q1" />
      }
    >
      <form onSubmit={handleSubmit} noValidate className="flex flex-col gap-5">
        {validationError ? <ErrorAlert>{validationError}</ErrorAlert> : null}

        <Field label="Phương thức tra cứu khách hàng">
          <Tabs value={searchMethod} onValueChange={(v) => setSearchMethod(v as SearchMethod)}>
            <TabsList className="w-full sm:w-auto">
              <TabsTrigger
                value="PHONE"
                onClick={() => setQuery('0901234567')}
                className="gap-1.5"
              >
                <Phone /> Số điện thoại
              </TabsTrigger>
              <TabsTrigger
                value="CITIZEN_ID"
                onClick={() => { setQuery(''); setBackendCustomer(null); }}
                className="gap-1.5"
              >
                <IdCard /> Số căn cước
              </TabsTrigger>
              <TabsTrigger
                value="ACCOUNT_NUMBER"
                onClick={() => { setQuery(''); setBackendCustomer(null); }}
                className="gap-1.5"
              >
                <Wallet /> Số tài khoản
              </TabsTrigger>
            </TabsList>
          </Tabs>
        </Field>

        <Field
          label={
            searchMethod === 'PHONE' ? 'Số điện thoại liên kết ví (10 chữ số)' :
              searchMethod === 'CITIZEN_ID' ? 'Số căn cước công dân gắn chip (12 chữ số)' :
                'Số tài khoản ví khách hàng'
          }
          htmlFor="teller-query"
        >
          <div className="relative">
            <Search className="pointer-events-none absolute top-1/2 left-2.5 size-4 -translate-y-1/2 text-muted-foreground" />
            <Input
              id="teller-query"
              className="pl-8 font-mono"
              value={query}
              onChange={e => setQuery(e.target.value)}
              placeholder={
                searchMethod === 'PHONE' ? 'Ví dụ: 0901234567...' :
                  searchMethod === 'CITIZEN_ID' ? 'Ví dụ: 079090123456...' : 'Ví dụ: W-ALICE-1001...'
              }
            />
          </div>
        </Field>

        {matchedCustomer ? (
          <div className="flex flex-col gap-3 rounded-lg border bg-muted/30 p-4">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <div className="flex items-center gap-3">
                <Avatar>
                  <AvatarFallback>{matchedCustomer.customerName.charAt(0)}</AvatarFallback>
                </Avatar>
                <div>
                  <p className="font-medium text-sm">{matchedCustomer.customerName.toUpperCase()}</p>
                  <p className="text-muted-foreground text-xs">{matchedCustomer.branchName}</p>
                </div>
              </div>
              {matchedCustomer.status === 'ACTIVE' ? (
                <StatusBadge tone="success" icon={<ShieldCheck />} label="Đang hoạt động" />
              ) : (
                <StatusBadge tone="negative" icon={<Lock />} label="Tài khoản bị khóa" />
              )}
            </div>
            <div className="grid grid-cols-1 gap-x-6 gap-y-2 text-sm sm:grid-cols-2">
              <div className="flex min-w-0 items-center justify-between gap-2">
                <span className="shrink-0 text-muted-foreground">Số điện thoại</span>
                <span className="truncate font-mono">{matchedCustomer.phoneNumber}</span>
              </div>
              <div className="flex min-w-0 items-center justify-between gap-2">
                <span className="shrink-0 text-muted-foreground">Số CCCD</span>
                <span className="truncate font-mono" title={matchedCustomer.citizenId}>{matchedCustomer.citizenId}</span>
              </div>
              <div className="flex min-w-0 items-center justify-between gap-2">
                <span className="shrink-0 text-muted-foreground">Số tài khoản ví</span>
                <span className="truncate font-mono" title={matchedCustomer.accountNumber}>{matchedCustomer.accountNumber}</span>
              </div>
              <div className="flex min-w-0 items-center justify-between gap-2">
                <span className="shrink-0 text-muted-foreground">Số dư khả dụng</span>
                <span className="shrink-0 font-mono font-semibold tabular-nums">{formatCurrency(matchedCustomer.balance)}</span>
              </div>
            </div>
            <p className="flex items-center gap-1.5 text-emerald-600 text-xs dark:text-emerald-400">
              <ShieldCheck className="size-3.5" />
              Định danh điện tử: đã đối soát sinh trắc học qua C06 Bộ Công an
            </p>
          </div>
        ) : isSearchingBackend ? (
          <div className="flex items-center gap-2 rounded-lg border bg-muted/30 px-3.5 py-3 text-sm">
            <Spinner className="size-4" />
            Đang tra cứu thông tin khách hàng trên Core Banking...
          </div>
        ) : !query.trim() ? (
          <div className="flex items-center gap-2 rounded-lg border border-dashed px-3.5 py-3 text-muted-foreground text-sm">
            <Search className="size-4" />
            Nhập {searchMethod === 'PHONE' ? 'số điện thoại' : searchMethod === 'CITIZEN_ID' ? 'số CCCD/CMND (9–12 số)' : 'mã tài khoản ví'} để tra cứu thông tin khách hàng.
          </div>
        ) : (
          <div className="flex items-center gap-2 rounded-lg border border-destructive/30 bg-destructive/5 px-3.5 py-3 text-destructive text-sm">
            <AlertCircle className="size-4" />
            Không tìm thấy khách hàng khớp với thông tin tra cứu trên hệ thống Core Banking.
          </div>
        )}

        <Field label="Số tiền mặt nộp vào ví (VND)" htmlFor="teller-amount">
          <div className="relative">
            <Banknote className="pointer-events-none absolute top-1/2 left-2.5 size-4 -translate-y-1/2 text-muted-foreground" />
            <Input
              id="teller-amount"
              type="number"
              className="h-10 pl-8 font-mono text-base font-semibold tabular-nums"
              value={amount}
              onChange={e => setAmount(Number(e.target.value))}
              step={100_000}
              aria-label="Số tiền mặt nộp vào ví (VND)"
            />
          </div>
          <p className="text-muted-foreground text-xs">
            Bằng chữ: <span className="text-foreground">{numberToVietnameseWords(amount)}</span>
          </p>
          <div className="flex flex-col gap-1.5">
            <span className="text-muted-foreground text-xs font-medium uppercase tracking-wide">Mệnh giá nhanh</span>
            <div className="flex flex-wrap gap-1.5">
              {quickAmounts.map(val => (
                <Button
                  key={val}
                  type="button"
                  variant={amount === val ? 'default' : 'outline'}
                  size="sm"
                  className="font-mono"
                  onClick={() => setAmount(val)}
                >
                  {val >= 1_000_000 ? `${val / 1_000_000}M` : `${val / 1_000}K`}
                </Button>
              ))}
            </div>
          </div>
        </Field>

        <Field label="Nội dung / diễn giải nộp tiền" htmlFor="teller-note">
          <Input
            id="teller-note"
            value={note}
            onChange={e => setNote(e.target.value)}
          />
        </Field>

        <div
          className={cn(
            'flex items-start gap-3 rounded-lg border p-3.5 text-sm',
            isAutoApprove
              ? 'border-emerald-500/30 bg-emerald-500/5'
              : 'border-amber-500/30 bg-amber-500/5'
          )}
        >
          {isAutoApprove ? (
            <Zap className="mt-0.5 size-4 shrink-0 text-emerald-600 dark:text-emerald-400" />
          ) : (
            <ShieldAlert className="mt-0.5 size-4 shrink-0 text-amber-600 dark:text-amber-400" />
          )}
          <div className="flex flex-col gap-0.5">
            <span className="font-medium">
              {isAutoApprove
                ? 'Hạn mức ≤ 50.000.000 VND: tự động duyệt tức thì'
                : 'Hạn mức > 50.000.000 VND: yêu cầu Kiểm soát viên duyệt'}
            </span>
            <span className="text-muted-foreground text-xs">
              {isAutoApprove
                ? 'Hệ thống kiểm toán tự động cộng tiền ví khách hàng và xuất biên lai ngay lập tức.'
                : 'Giao dịch chuyển sang hàng đợi của Kiểm soát viên theo quy chuẩn Maker-Checker.'}
            </span>
          </div>
        </div>

        <Button type="submit" size="lg" className="w-full" disabled={!matchedCustomer || isBlocked || isSubmitting}>
          {isSubmitting ? (
            <><Spinner /><span>Đang xử lý giao dịch...</span></>
          ) : isBlocked ? (
            <><Lock /><span>Tài khoản đang bị khóa — không thể nạp tiền</span></>
          ) : isAutoApprove ? (
            <><Zap /><span>Xác nhận nạp tiền &amp; in biên lai ngay</span><ArrowRight /></>
          ) : (
            <><ShieldAlert /><span>Gửi lệnh sang Kiểm soát viên phê duyệt</span><ArrowRight /></>
          )}
        </Button>
      </form>
    </SectionCard>
  );
}
