import React, { useCallback, useEffect, useState } from 'react';
import {
  CheckCircle2,
  Clock,
  Download,
  FileSignature,
  KeyRound,
  Lock,
  RefreshCw,
  ScrollText,
  ShieldCheck,
  Sparkles,
} from 'lucide-react';
import { ApiService } from '../api';
import {
  CashDeposit,
  CryptoSigningLog,
  LoggedInStaff,
  SignedReceiptResult,
  SmartOtpGenerateResult,
  SmartOtpStatus,
  SmartOtpTimeSync,
  SmartOtpVerifyResult,
} from '../types';
import { downloadBlobFile, downloadPdfFromBase64, formatCurrency } from '../utils';
import { Alert, AlertDescription, AlertTitle } from '@/components/ui/alert';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from '@/components/ui/table';
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { PkiVerifyPanel } from '@/components/shared/PkiVerifyPanel';
import { SectionCard } from '@/components/shared/SectionCard';
import { StatCard, StatCardTone } from '@/components/shared/StatCard';
import { StatusBadge } from '@/components/shared/StatusBadge';
import { EmptyState, ErrorAlert, Field, SearchInput, Spinner } from '@/components/shared/form';

interface CryptoSigningManagementProps {
  currentStaff: LoggedInStaff;
  deposits?: CashDeposit[];
}

export function CryptoSigningManagement({
  currentStaff,
  deposits = [],
}: CryptoSigningManagementProps) {
  const [status, setStatus] = useState<SmartOtpStatus | null>(null);
  const [logs, setLogs] = useState<CryptoSigningLog[]>([]);
  const [loading, setLoading] = useState(false);
  const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; text: string } | null>(null);
  const [countdown, setCountdown] = useState<number>(30);
  const [timeSync, setTimeSync] = useState<SmartOtpTimeSync | null>(null);

  // Activate & PIN forms
  const [activatePin, setActivatePin] = useState('123456');
  const [deviceName, setDeviceName] = useState('Quầy giao dịch Sen Hồng Portal');
  const [signerName, setSignerName] = useState(currentStaff.fullName);
  const [oldPin, setOldPin] = useState('');
  const [newPin, setNewPin] = useState('');

  // Smart OTP Generate / Verify
  const [genPin, setGenPin] = useState('123456');
  const [genChallenge, setGenChallenge] = useState('');
  const [genBiometric, setGenBiometric] = useState(false);
  const [generatedOtp, setGeneratedOtp] = useState<SmartOtpGenerateResult | null>(null);
  const [verifyCode, setVerifyCode] = useState('');
  const [verifyChallenge, setVerifyChallenge] = useState('');
  const [verifyResult, setVerifyResult] = useState<SmartOtpVerifyResult | null>(null);

  // Receipt PDF Signing & Download
  const [receiptTxId, setReceiptTxId] = useState(deposits[0]?.id || 'TX-SENHONG-DEMO-001');
  const [receiptTxCode, setReceiptTxCode] = useState(deposits[0]?.code || 'GD-DEMO-001');
  const [receiptAmount, setReceiptAmount] = useState(String(deposits[0]?.amount || 5000000));
  const [receiptTxType, setReceiptTxType] = useState('CASH_DEPOSIT');
  const [receiptNote, setReceiptNote] = useState('Biên lai giao dịch điện tử có chữ ký số PKI');
  const [signedReceipt, setSignedReceipt] = useState<SignedReceiptResult | null>(null);

  // Arbitrary PKI payload signing
  const [signEntityType, setSignEntityType] = useState('TRANSACTION');
  const [signEntityId, setSignEntityId] = useState('TX-AUDIT-001');
  const [signTitle, setSignTitle] = useState('Xác nhận chứng từ giao dịch nội bộ');
  const [signPayloadText, setSignPayloadText] = useState(
    'SHB_DOCUMENT_V1|TX-AUDIT-001|5000000|VND'
  );
  const [signedLog, setSignedLog] = useState<CryptoSigningLog | null>(null);
  const [logSearch, setLogSearch] = useState('');

  const loadCryptoState = useCallback(async () => {
    setLoading(true);
    try {
      const [st, logList] = await Promise.all([
        ApiService.fetchCryptoStatus(currentStaff),
        ApiService.listCryptoSigningLogs(currentStaff),
      ]);
      setStatus(st);
      if (st?.remainingSeconds !== undefined) {
        setCountdown(st.remainingSeconds);
      }
      setLogs(logList);
    } finally {
      setLoading(false);
    }
  }, [currentStaff]);

  useEffect(() => {
    void loadCryptoState();
  }, [loadCryptoState]);

  useEffect(() => {
    const timer = window.setInterval(() => {
      setCountdown((prev) => (prev <= 1 ? 30 : prev - 1));
    }, 1000);
    return () => window.clearInterval(timer);
  }, []);

  const handleActivate = async (e: React.FormEvent) => {
    e.preventDefault();
    setFeedback(null);
    const res = await ApiService.activateSmartOtp(currentStaff, {
      smartOtpPin: activatePin.trim(),
      deviceId: `portal-${currentStaff.branchId}-${currentStaff.username}`,
      deviceName: deviceName.trim(),
      biometricBinding: true,
      signerName: signerName.trim(),
    });
    if (res.success && res.data) {
      setStatus(res.data);
      setFeedback({ type: 'success', text: res.message || 'Kích hoạt Smart OTP & Chứng thư PKI thành công' });
      void loadCryptoState();
    } else {
      setFeedback({ type: 'error', text: res.message || 'Kích hoạt thất bại' });
    }
  };

  const handleToggleSetting = async (field: 'smartOtpEnabled' | 'biometricBinding') => {
    if (!status) return;
    setFeedback(null);
    const nextVal = !status[field];
    const res = await ApiService.toggleSmartOtpSettings(currentStaff, { [field]: nextVal });
    if (res.success && res.data) {
      setStatus(res.data);
      setFeedback({ type: 'success', text: res.message || 'Đã cập nhật cấu hình Smart OTP' });
    } else {
      setFeedback({ type: 'error', text: res.message || 'Cập nhật cấu hình thất bại' });
    }
  };

  const handleChangePin = async (e: React.FormEvent) => {
    e.preventDefault();
    setFeedback(null);
    const res = await ApiService.changeSmartOtpPin(currentStaff, {
      oldPin: oldPin.trim(),
      newPin: newPin.trim(),
    });
    if (res.success) {
      setOldPin('');
      setNewPin('');
      setFeedback({ type: 'success', text: res.message || 'Đổi mã PIN Smart OTP thành công' });
    } else {
      setFeedback({ type: 'error', text: res.message || 'Đổi mã PIN thất bại' });
    }
  };

  const handleSyncTime = async () => {
    setFeedback(null);
    const res = await ApiService.syncSmartOtpTime(currentStaff);
    if (res.success && res.data) {
      setTimeSync(res.data);
      setCountdown(res.data.remainingSeconds);
      setFeedback({
        type: 'success',
        text: `Đã đồng bộ đồng hồ HSM (${res.data.serverIsoTime}, drift ${res.data.driftSeconds}s)`,
      });
    } else {
      setFeedback({ type: 'error', text: res.message || 'Đồng bộ thời gian thất bại' });
    }
  };

  const handleGenerateOtp = async (e: React.FormEvent) => {
    e.preventDefault();
    setFeedback(null);
    const res = await ApiService.generateSmartOtp(currentStaff, {
      smartOtpPin: genPin.trim() || undefined,
      transactionChallenge: genChallenge.trim() || undefined,
      biometricVerified: genBiometric,
    });
    if (res.success && res.data) {
      setGeneratedOtp(res.data);
      setVerifyCode(res.data.otpCode);
      setVerifyChallenge(genChallenge.trim());
      setCountdown(res.data.remainingSeconds);
      setFeedback({ type: 'success', text: `Đã sinh mã Smart OTP (${res.data.algorithm})` });
    } else {
      setFeedback({ type: 'error', text: res.message || 'Sinh mã Smart OTP thất bại' });
    }
  };

  const handleVerifyOtp = async (e: React.FormEvent) => {
    e.preventDefault();
    setFeedback(null);
    const res = await ApiService.verifySmartOtp(currentStaff, {
      otpCode: verifyCode.trim(),
      transactionChallenge: verifyChallenge.trim() || undefined,
    });
    if (res.success && res.data) {
      setVerifyResult(res.data);
      setFeedback({ type: 'success', text: res.message || 'Xác thực Smart OTP thành công' });
    } else {
      setVerifyResult(null);
      setFeedback({ type: 'error', text: res.message || 'Mã Smart OTP không hợp lệ' });
    }
  };

  const handleSignReceipt = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!receiptTxId.trim()) return;
    setFeedback(null);
    const amt = Number(receiptAmount);
    const res = await ApiService.signCryptoReceipt(currentStaff, receiptTxId.trim(), {
      transactionCode: receiptTxCode.trim() || receiptTxId.trim(),
      amountVnd: Number.isFinite(amt) ? Math.round(amt) : 0,
      currency: 'VND',
      txType: receiptTxType.trim() || 'TRANSFER',
      note: receiptNote.trim() || undefined,
      signerName: currentStaff.fullName,
    });
    if (res.success && res.data) {
      setSignedReceipt(res.data);
      setFeedback({
        type: 'success',
        text: `Đã ký số biên lai PDF (${res.data.pdfSizeBytes.toLocaleString('vi-VN')} bytes, serial ${res.data.log.certificateSerial})`,
      });
      void loadCryptoState();
    } else {
      setFeedback({ type: 'error', text: res.message || 'Ký số biên lai PDF thất bại' });
    }
  };

  const handleDownloadPdf = async (txId: string) => {
    if (!txId.trim()) return;
    setFeedback(null);
    const res = await ApiService.downloadSignedReceiptPdf(currentStaff, txId.trim());
    if (res.success && res.blob) {
      downloadBlobFile(`signed-receipt-${txId.trim()}.pdf`, res.blob);
      setFeedback({ type: 'success', text: `Đã tải biên lai PDF ký số cho ${txId.trim()}` });
      void loadCryptoState();
    } else {
      setFeedback({ type: 'error', text: res.message || 'Không thể tải PDF ký số' });
    }
  };

  const handleSignPayload = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!signPayloadText.trim()) return;
    setFeedback(null);
    const res = await ApiService.signCryptoPayload(currentStaff, {
      entityType: signEntityType.trim() || 'TRANSACTION',
      entityId: signEntityId.trim() || undefined,
      title: signTitle.trim() || undefined,
      payloadText: signPayloadText,
      amountVnd: 0,
    });
    if (res.success && res.data) {
      setSignedLog(res.data);
      setFeedback({ type: 'success', text: `Ký số Ed25519 thành công (${res.data.algorithm})` });
      void loadCryptoState();
    } else {
      setFeedback({ type: 'error', text: res.message || 'Ký số dữ liệu PKI thất bại' });
    }
  };

  const filteredLogs = logs.filter((item) => {
    const q = logSearch.trim().toLowerCase();
    if (!q) return true;
    return (
      item.entityId.toLowerCase().includes(q) ||
      item.entityType.toLowerCase().includes(q) ||
      item.title.toLowerCase().includes(q) ||
      item.payloadSha256.toLowerCase().includes(q) ||
      item.certificateSerial.toLowerCase().includes(q)
    );
  });

  return (
    <SectionCard
      title="Chữ Ký Số PKI & Smart OTP (crypto-signing-otp-service)"
      description="Cấp phát chứng thư số Ed25519 HSM, sinh/xác thực mã OCRA Smart OTP, ký & xuất biên lai điện tử PDF"
      icon={<KeyRound />}
      actions={
        <>
          <Button type="button" variant="outline" size="sm" onClick={handleSyncTime} disabled={loading}>
            <Clock />
            Đồng bộ giờ HSM
          </Button>
          <Button type="button" variant="outline" size="sm" onClick={loadCryptoState} disabled={loading}>
            <RefreshCw className={loading ? 'animate-spin' : ''} />
            Làm mới
          </Button>
        </>
      }
    >
      {feedback ? (
        feedback.type === 'error' ? (
          <ErrorAlert>{feedback.text}</ErrorAlert>
        ) : (
          <Alert className="border-emerald-500/40 bg-emerald-500/10 text-emerald-700 dark:text-emerald-300">
            <CheckCircle2 className="size-4" />
            <AlertDescription>{feedback.text}</AlertDescription>
          </Alert>
        )
      ) : null}

      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
        <StatCardTone
          label="Chứng thư số PKI"
          value={status?.activated ? 'ĐÃ KÍCH HOẠT' : 'CHƯA KÍCH HOẠT'}
          tone={status?.activated ? 'positive' : 'warning'}
          hint={status?.certificateSerial ? `Serial: ${status.certificateSerial}` : 'Chưa có chứng thư'}
          icon={<ShieldCheck />}
        />
        <StatCard
          label="Thuật toán & CA"
          value={status?.algorithm || 'Ed25519-SHA256'}
          hint={status?.caProvider || 'Sen Hồng Cloud PKI'}
          icon={<FileSignature />}
        />
        <StatCard
          label="Chu kỳ TOTP / OCRA"
          value={`${countdown}s`}
          hint={timeSync ? `Drift: ${timeSync.driftSeconds}s` : 'Bước chuẩn 30 giây'}
          icon={<Clock />}
        />
        <StatCard
          label="Nhật ký ký số"
          value={`${logs.length} chứng từ`}
          hint={`Tài khoản: ${currentStaff.username}`}
          icon={<ScrollText />}
        />
      </div>

      <Tabs defaultValue="smart-otp" className="w-full">
        <TabsList className="w-full flex-wrap sm:w-auto">
          <TabsTrigger value="smart-otp">Smart OTP &amp; Chứng thư</TabsTrigger>
          <TabsTrigger value="receipts">Biên lai PDF &amp; Ký số PKI</TabsTrigger>
          <TabsTrigger value="logs">Nhật ký ký số ({logs.length})</TabsTrigger>
        </TabsList>

        <TabsContent value="smart-otp" className="mt-4 flex flex-col gap-4">
          {!status?.activated ? (
            <form
              onSubmit={handleActivate}
              className="flex flex-col gap-4 rounded-lg border bg-muted/20 p-4"
            >
              <div className="flex items-center gap-2 text-sm font-semibold">
                <KeyRound className="size-4 text-primary" />
                Kích hoạt Smart OTP &amp; Cấp phát chứng thư số PKI cho cán bộ ({currentStaff.username})
              </div>
              <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
                <Field label="Mã PIN Smart OTP (6 chữ số)" htmlFor="crypto-activate-pin">
                  <Input
                    id="crypto-activate-pin"
                    type="password"
                    maxLength={6}
                    value={activatePin}
                    onChange={(e) => setActivatePin(e.target.value)}
                    placeholder="123456"
                    className="font-mono"
                  />
                </Field>
                <Field label="Tên thiết bị / Quầy ký" htmlFor="crypto-device-name">
                  <Input
                    id="crypto-device-name"
                    value={deviceName}
                    onChange={(e) => setDeviceName(e.target.value)}
                  />
                </Field>
                <Field label="Chủ thể chứng thư (Signer Name)" htmlFor="crypto-signer-name">
                  <Input
                    id="crypto-signer-name"
                    value={signerName}
                    onChange={(e) => setSignerName(e.target.value)}
                  />
                </Field>
              </div>
              <div>
                <Button type="submit" disabled={loading}>
                  <Sparkles />
                  Kích hoạt Smart OTP &amp; Cấp Chứng thư PKI
                </Button>
              </div>
            </form>
          ) : (
            <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
              <div className="flex flex-col gap-3 rounded-lg border bg-muted/20 p-4">
                <div className="flex items-center justify-between gap-2">
                  <span className="font-semibold text-sm">Thông tin Chứng thư số HSM</span>
                  <StatusBadge
                    tone={status.smartOtpEnabled ? 'success' : 'warning'}
                    label={status.smartOtpEnabled ? 'Smart OTP BẬT' : 'Smart OTP TẮT'}
                  />
                </div>
                <div className="grid grid-cols-1 gap-2 text-xs sm:grid-cols-2">
                  <div>
                    <span className="text-muted-foreground">Chủ thể:</span>{' '}
                    <span className="font-medium">{status.signerName || currentStaff.fullName}</span>
                  </div>
                  <div>
                    <span className="text-muted-foreground">Thiết bị:</span>{' '}
                    <span className="font-medium">{status.deviceName || status.deviceId}</span>
                  </div>
                  <div>
                    <span className="text-muted-foreground">Serial PKI:</span>{' '}
                    <span className="font-mono">{status.certificateSerial}</span>
                  </div>
                  <div>
                    <span className="text-muted-foreground">Hiệu lực tới:</span>{' '}
                    <span>
                      {status.validUntil ? new Date(status.validUntil).toLocaleDateString('vi-VN') : '—'}
                    </span>
                  </div>
                </div>
                {status.publicKeyBase64 ? (
                  <div className="rounded border bg-background p-2">
                    <div className="mb-1 text-[11px] font-medium text-muted-foreground">
                      Public Key Ed25519 (Base64)
                    </div>
                    <div className="break-all font-mono text-[11px]">{status.publicKeyBase64}</div>
                  </div>
                ) : null}
                <div className="flex flex-wrap gap-2">
                  <Button
                    type="button"
                    variant="outline"
                    size="xs"
                    onClick={() => handleToggleSetting('smartOtpEnabled')}
                  >
                    {status.smartOtpEnabled ? 'Tạm tắt Smart OTP' : 'Bật Smart OTP'}
                  </Button>
                  <Button
                    type="button"
                    variant="outline"
                    size="xs"
                    onClick={() => handleToggleSetting('biometricBinding')}
                  >
                    {status.biometricBinding ? 'Hủy gắn sinh trắc học' : 'Gắn sinh trắc học'}
                  </Button>
                </div>
              </div>

              <form
                onSubmit={handleChangePin}
                className="flex flex-col gap-3 rounded-lg border bg-muted/20 p-4"
              >
                <div className="flex items-center gap-2 font-semibold text-sm">
                  <Lock className="size-4 text-muted-foreground" />
                  Đổi mã PIN Smart OTP
                </div>
                <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                  <Field label="PIN hiện tại (6 số)" htmlFor="crypto-old-pin">
                    <Input
                      id="crypto-old-pin"
                      type="password"
                      maxLength={6}
                      value={oldPin}
                      onChange={(e) => setOldPin(e.target.value)}
                      className="font-mono"
                    />
                  </Field>
                  <Field label="PIN mới (6 số)" htmlFor="crypto-new-pin">
                    <Input
                      id="crypto-new-pin"
                      type="password"
                      maxLength={6}
                      value={newPin}
                      onChange={(e) => setNewPin(e.target.value)}
                      className="font-mono"
                    />
                  </Field>
                </div>
                <div>
                  <Button
                    type="submit"
                    variant="outline"
                    size="sm"
                    disabled={oldPin.trim().length !== 6 || newPin.trim().length !== 6}
                  >
                    Cập nhật mã PIN
                  </Button>
                </div>
              </form>
            </div>
          )}

          <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
            <form
              onSubmit={handleGenerateOtp}
              className="flex flex-col gap-3 rounded-lg border p-4"
            >
              <div className="font-semibold text-sm">Sinh mã Smart OTP (OCRA-HMAC-SHA256-6D)</div>
              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <Field label="PIN Smart OTP" htmlFor="otp-gen-pin">
                  <Input
                    id="otp-gen-pin"
                    type="password"
                    maxLength={6}
                    value={genPin}
                    onChange={(e) => setGenPin(e.target.value)}
                    disabled={genBiometric}
                    className="font-mono"
                  />
                </Field>
                <Field label="Challenge giao dịch (tùy chọn)" htmlFor="otp-gen-challenge">
                  <Input
                    id="otp-gen-challenge"
                    value={genChallenge}
                    onChange={(e) => setGenChallenge(e.target.value)}
                    placeholder="targetUserId:amount"
                    className="font-mono text-xs"
                  />
                </Field>
              </div>
              <label className="flex items-center gap-2 text-xs text-muted-foreground">
                <input
                  type="checkbox"
                  checked={genBiometric}
                  onChange={(e) => setGenBiometric(e.target.checked)}
                />
                Bỏ qua PIN nếu đã xác thực sinh trắc học (biometricVerified)
              </label>
              <div>
                <Button type="submit" size="sm" disabled={!status?.activated}>
                  <KeyRound />
                  Sinh mã Smart OTP
                </Button>
              </div>
              {generatedOtp ? (
                <div className="rounded-lg border border-emerald-500/30 bg-emerald-500/5 p-3">
                  <div className="text-muted-foreground text-xs">Mã Smart OTP vừa cấp</div>
                  <div className="mt-1 font-mono text-2xl font-bold tracking-[0.25em] tabular-nums">
                    {generatedOtp.otpCode}
                  </div>
                  <div className="mt-1 font-mono text-[11px] text-muted-foreground">
                    Còn {generatedOtp.remainingSeconds}s • Step #{generatedOtp.step} • {generatedOtp.algorithm}
                  </div>
                </div>
              ) : null}
            </form>

            <form
              onSubmit={handleVerifyOtp}
              className="flex flex-col gap-3 rounded-lg border p-4"
            >
              <div className="font-semibold text-sm">Xác thực mã Smart OTP (Anti-Replay)</div>
              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <Field label="Mã OTP 6 chữ số" htmlFor="otp-verify-code">
                  <Input
                    id="otp-verify-code"
                    value={verifyCode}
                    onChange={(e) => setVerifyCode(e.target.value)}
                    placeholder="Nhập 6 số OTP..."
                    className="font-mono"
                  />
                </Field>
                <Field label="Challenge đối chiếu" htmlFor="otp-verify-challenge">
                  <Input
                    id="otp-verify-challenge"
                    value={verifyChallenge}
                    onChange={(e) => setVerifyChallenge(e.target.value)}
                    placeholder="Khớp với lúc sinh (nếu có)"
                    className="font-mono text-xs"
                  />
                </Field>
              </div>
              <div>
                <Button
                  type="submit"
                  variant="outline"
                  size="sm"
                  disabled={!status?.activated || verifyCode.trim().length < 6}
                >
                  <ShieldCheck />
                  Kiểm tra OTP
                </Button>
              </div>
              {verifyResult ? (
                <Alert className="border-emerald-500/40 bg-emerald-500/10">
                  <CheckCircle2 className="size-4 text-emerald-600" />
                  <AlertTitle>Xác thực thành công</AlertTitle>
                  <AlertDescription className="font-mono text-xs">
                    Token: {verifyResult.verifiedToken} (Step #{verifyResult.step})
                  </AlertDescription>
                </Alert>
              ) : null}
            </form>
          </div>
        </TabsContent>

        <TabsContent value="receipts" className="mt-4 flex flex-col gap-4">
          <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
            <form
              onSubmit={handleSignReceipt}
              className="flex flex-col gap-3 rounded-lg border p-4"
            >
              <div className="font-semibold text-sm">
                Ký số Biên lai Giao dịch Điện tử &amp; Xuất PDF (`receipts/&#123;txId&#125;/sign`)
              </div>
              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <Field label="Mã giao dịch (Transaction ID)" htmlFor="receipt-tx-id">
                  <Input
                    id="receipt-tx-id"
                    value={receiptTxId}
                    onChange={(e) => setReceiptTxId(e.target.value)}
                    className="font-mono text-xs"
                  />
                </Field>
                <Field label="Số hiệu chứng từ (Code)" htmlFor="receipt-tx-code">
                  <Input
                    id="receipt-tx-code"
                    value={receiptTxCode}
                    onChange={(e) => setReceiptTxCode(e.target.value)}
                    className="font-mono text-xs"
                  />
                </Field>
                <Field label="Số tiền (VND)" htmlFor="receipt-amount">
                  <Input
                    id="receipt-amount"
                    type="number"
                    value={receiptAmount}
                    onChange={(e) => setReceiptAmount(e.target.value)}
                    className="font-mono text-xs tabular-nums"
                  />
                </Field>
                <Field label="Loại giao dịch" htmlFor="receipt-type">
                  <Input
                    id="receipt-type"
                    value={receiptTxType}
                    onChange={(e) => setReceiptTxType(e.target.value)}
                    className="font-mono text-xs"
                  />
                </Field>
              </div>
              <Field label="Diễn giải biên lai" htmlFor="receipt-note">
                <Input
                  id="receipt-note"
                  value={receiptNote}
                  onChange={(e) => setReceiptNote(e.target.value)}
                />
              </Field>
              <div className="flex flex-wrap gap-2">
                <Button type="submit" size="sm" disabled={!receiptTxId.trim()}>
                  <FileSignature />
                  Ký số Biên lai &amp; Sinh PDF
                </Button>
                <Button
                  type="button"
                  variant="outline"
                  size="sm"
                  disabled={!receiptTxId.trim()}
                  onClick={() => handleDownloadPdf(receiptTxId)}
                >
                  <Download />
                  Tải PDF trực tiếp (`signed.pdf`)
                </Button>
              </div>

              {signedReceipt ? (
                <div className="flex flex-col gap-2 rounded-lg border bg-muted/30 p-3 text-xs">
                  <div className="flex items-center justify-between gap-2">
                    <span className="font-semibold">Biên lai đã ký Ed25519</span>
                    <Badge variant="outline" className="font-mono">
                      {signedReceipt.pdfSizeBytes.toLocaleString('vi-VN')} bytes
                    </Badge>
                  </div>
                  <div className="break-all font-mono text-[11px] text-muted-foreground">
                    SHA-256: {signedReceipt.log.payloadSha256}
                  </div>
                  <div className="break-all font-mono text-[11px]">
                    Chữ ký: {signedReceipt.log.signatureBase64}
                  </div>
                  <div>
                    <Button
                      type="button"
                      size="xs"
                      onClick={() =>
                        downloadPdfFromBase64(
                          `bien-lai-ky-so-${signedReceipt.log.entityId}.pdf`,
                          signedReceipt.pdfBase64
                        )
                      }
                    >
                      <Download />
                      Lưu file PDF vừa ký
                    </Button>
                  </div>
                </div>
              ) : null}
            </form>

            <form
              onSubmit={handleSignPayload}
              className="flex flex-col gap-3 rounded-lg border p-4"
            >
              <div className="font-semibold text-sm">Ký số Dữ liệu Chuẩn hóa (`pki/sign`)</div>
              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <Field label="Loại đối tượng" htmlFor="sign-entity-type">
                  <Input
                    id="sign-entity-type"
                    value={signEntityType}
                    onChange={(e) => setSignEntityType(e.target.value)}
                    className="font-mono text-xs"
                  />
                </Field>
                <Field label="Mã đối tượng" htmlFor="sign-entity-id">
                  <Input
                    id="sign-entity-id"
                    value={signEntityId}
                    onChange={(e) => setSignEntityId(e.target.value)}
                    className="font-mono text-xs"
                  />
                </Field>
              </div>
              <Field label="Tiêu đề chứng từ" htmlFor="sign-title">
                <Input
                  id="sign-title"
                  value={signTitle}
                  onChange={(e) => setSignTitle(e.target.value)}
                />
              </Field>
              <Field label="Canonical Payload cần ký Ed25519" htmlFor="sign-payload">
                <textarea
                  id="sign-payload"
                  rows={3}
                  value={signPayloadText}
                  onChange={(e) => setSignPayloadText(e.target.value)}
                  className="w-full rounded-md border bg-background px-3 py-2 font-mono text-xs focus:outline-none focus:ring-2 focus:ring-ring"
                />
              </Field>
              <div>
                <Button type="submit" size="sm" disabled={!signPayloadText.trim()}>
                  <FileSignature />
                  Ký số Payload PKI
                </Button>
              </div>

              {signedLog ? (
                <div className="flex flex-col gap-1.5 rounded-lg border bg-muted/30 p-3 text-xs">
                  <div className="font-semibold">Kết quả ký số ({signedLog.algorithm})</div>
                  <div className="break-all font-mono text-[11px]">
                    Signature: {signedLog.signatureBase64}
                  </div>
                  <div className="break-all font-mono text-[11px] text-muted-foreground">
                    Public Key: {signedLog.publicKeyBase64}
                  </div>
                </div>
              ) : null}
            </form>
          </div>

          <PkiVerifyPanel currentStaff={currentStaff} className="mt-0" />
        </TabsContent>

        <TabsContent value="logs" className="mt-4 flex flex-col gap-3">
          <SearchInput
            value={logSearch}
            onChange={setLogSearch}
            placeholder="Tìm nhật ký ký số: mã giao dịch, tiêu đề, SHA-256, certificate serial..."
          />
          {loading && logs.length === 0 ? (
            <div className="flex items-center gap-2 py-6 text-muted-foreground text-sm">
              <Spinner /> Đang tải nhật ký ký số PKI...
            </div>
          ) : filteredLogs.length === 0 ? (
            <EmptyState icon={<ScrollText />} message="Chưa có nhật ký ký số PKI nào cho tài khoản này" />
          ) : (
            <Table className="text-xs">
              <TableHeader>
                <TableRow>
                  <TableHead>Thời điểm</TableHead>
                  <TableHead>Loại / Mã GD</TableHead>
                  <TableHead>Tiêu đề</TableHead>
                  <TableHead className="text-right">Số tiền</TableHead>
                  <TableHead>SHA-256 &amp; Serial</TableHead>
                  <TableHead className="text-right">Thao tác</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {filteredLogs.map((log) => (
                  <TableRow key={log.id}>
                    <TableCell className="whitespace-nowrap text-muted-foreground">
                      {log.signedAt ? new Date(log.signedAt).toLocaleString('vi-VN') : '—'}
                    </TableCell>
                    <TableCell>
                      <Badge variant="outline" className="font-mono text-[10px]">
                        {log.entityType}
                      </Badge>
                      <div className="mt-1 max-w-[140px] truncate font-mono font-medium" title={log.entityId}>
                        {log.entityId}
                      </div>
                    </TableCell>
                    <TableCell className="max-w-[200px] break-words">{log.title}</TableCell>
                    <TableCell className="text-right font-mono tabular-nums">
                      {log.amountVnd > 0 ? formatCurrency(log.amountVnd) : '—'}
                    </TableCell>
                    <TableCell>
                      <div className="max-w-[160px] truncate font-mono text-[11px]" title={log.payloadSha256}>
                        {log.payloadSha256}
                      </div>
                      <div className="font-mono text-[10px] text-muted-foreground">
                        {log.certificateSerial}
                      </div>
                    </TableCell>
                    <TableCell className="text-right">
                      <Button
                        type="button"
                        variant="outline"
                        size="xs"
                        onClick={() => handleDownloadPdf(log.entityId)}
                      >
                        <Download />
                        PDF
                      </Button>
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          )}
        </TabsContent>
      </Tabs>
    </SectionCard>
  );
}
