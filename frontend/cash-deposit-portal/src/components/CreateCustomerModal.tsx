import React, { useState } from 'react';
import { CreateCustomerPayload, LoggedInStaff } from '../types';
import { ApiService } from '../api';
import { UserPlus, CheckCircle2, KeyRound } from 'lucide-react';
import { Alert, AlertDescription, AlertTitle } from '@/components/ui/alert';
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
import { ErrorAlert, Field, Spinner } from '@/components/shared/form';

interface CreateCustomerModalProps {
  staff: LoggedInStaff;
  isOpen: boolean;
  onClose: () => void;
  onCreated: () => void;
}

function generateTempPassword(): string {
  const digits = Math.floor(1000 + Math.random() * 9000);
  return `SenHong@${digits}`;
}

export function CreateCustomerModal({ staff, isOpen, onClose, onCreated }: CreateCustomerModalProps) {
  const [fullName, setFullName] = useState('');
  const [phoneNumber, setPhoneNumber] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState(() => generateTempPassword());
  const [identityCardNumber, setIdentityCardNumber] = useState('');
  const [dateOfBirth, setDateOfBirth] = useState('');
  const [gender, setGender] = useState('');
  const [address, setAddress] = useState('');
  const [kycTier, setKycTier] = useState<'UNVERIFIED' | 'TIER_1'>('UNVERIFIED');
  const [branchId, setBranchId] = useState(staff.branchId || 'BR_Q1');
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [createdInfo, setCreatedInfo] = useState<{
    fullName: string;
    phoneNumber: string;
    password: string;
    userId: string;
  } | null>(null);

  const isManager = staff.role === 'MANAGER';

  const resetForm = () => {
    setFullName('');
    setPhoneNumber('');
    setEmail('');
    setPassword(generateTempPassword());
    setIdentityCardNumber('');
    setDateOfBirth('');
    setGender('');
    setAddress('');
    setKycTier('UNVERIFIED');
    setError(null);
    setCreatedInfo(null);
  };

  const handleClose = () => {
    resetForm();
    onClose();
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);

    if (!fullName.trim() || !phoneNumber.trim() || !email.trim()) {
      setError('Vui lòng nhập đầy đủ Họ và Tên, Số điện thoại và Gmail.');
      return;
    }

    const payload: CreateCustomerPayload = {
      fullName: fullName.trim(),
      phoneNumber: phoneNumber.trim(),
      email: email.trim(),
      password: password.trim() || generateTempPassword(),
      kycTier,
      branchId: isManager ? branchId : staff.branchId,
      ...(identityCardNumber.trim() ? { identityCardNumber: identityCardNumber.trim() } : {}),
      ...(dateOfBirth ? { dateOfBirth } : {}),
      ...(gender ? { gender } : {}),
      ...(address.trim() ? { address: address.trim() } : {}),
    };

    setSubmitting(true);
    const res = await ApiService.createCustomerAccount(staff, payload);
    setSubmitting(false);

    if (res.success && res.data) {
      setCreatedInfo({
        fullName: res.data.fullName,
        phoneNumber: res.data.phoneNumber,
        password: payload.password || '',
        userId: res.data.userId,
      });
      onCreated();
    } else {
      setError(res.message || 'Không thể tạo tài khoản khách hàng');
    }
  };

  return (
    <Dialog open={isOpen} onOpenChange={(open) => { if (!open) handleClose(); }}>
      <DialogContent className="max-h-[92vh] max-w-2xl overflow-y-auto sm:max-w-2xl">
        <DialogHeader>
          <DialogTitle className="flex items-center gap-2">
            <UserPlus className="size-5 text-muted-foreground" />
            Tạo Tài Khoản Khách Hàng Mới
          </DialogTitle>
          <DialogDescription>
            Khởi tạo hồ sơ định danh &amp; tự động cấp ví VND qua hệ thống Core Banking
          </DialogDescription>
        </DialogHeader>

        {createdInfo ? (
          <div className="flex flex-col gap-4">
            <Alert className="border-emerald-500/30 bg-emerald-500/5">
              <CheckCircle2 className="text-emerald-600 dark:text-emerald-400" />
              <AlertTitle className="text-emerald-700 dark:text-emerald-300">
                Tạo tài khoản &amp; ví khách hàng thành công!
              </AlertTitle>
              <AlertDescription className="mt-2 flex flex-col gap-1 text-foreground">
                <div>
                  <strong>Khách hàng:</strong> {createdInfo.fullName}
                </div>
                <div>
                  <strong>Số điện thoại:</strong> <span className="font-mono">{createdInfo.phoneNumber}</span>
                </div>
                <div>
                  <strong>Mật khẩu khởi tạo:</strong> <span className="font-mono">{createdInfo.password}</span>
                </div>
                <div>
                  <strong>Mã User ID:</strong> <span className="font-mono">{createdInfo.userId}</span>
                </div>
                <p className="mt-1 text-muted-foreground text-xs">
                  Khách hàng có thể đăng nhập ứng dụng Mobile Sen Hồng Bank và thực hiện quét CCCD + khuôn mặt để tự động duyệt eKYC lên VERIFIED.
                </p>
              </AlertDescription>
            </Alert>
            <DialogFooter>
              <Button type="button" variant="outline" onClick={resetForm}>
                Tạo thêm khách khác
              </Button>
              <Button type="button" onClick={handleClose}>
                Hoàn tất
              </Button>
            </DialogFooter>
          </div>
        ) : (
          <form onSubmit={handleSubmit} className="flex flex-col gap-4">
            {error ? <ErrorAlert>{error}</ErrorAlert> : null}

            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
              <Field label="Họ và Tên *" htmlFor="create-cust-name">
                <Input
                  id="create-cust-name"
                  type="text"
                  required
                  placeholder="VD: Nguyễn Văn An"
                  value={fullName}
                  onChange={(e) => setFullName(e.target.value)}
                />
              </Field>
              <Field label="Số Điện Thoại *" htmlFor="create-cust-phone">
                <Input
                  id="create-cust-phone"
                  type="text"
                  required
                  placeholder="VD: 0901234568"
                  value={phoneNumber}
                  onChange={(e) => setPhoneNumber(e.target.value)}
                  className="font-mono"
                />
              </Field>
              <Field label="Gmail / Email *" htmlFor="create-cust-email">
                <Input
                  id="create-cust-email"
                  type="email"
                  required
                  placeholder="khachhang@gmail.com"
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                />
              </Field>
              <Field label="Mật khẩu khởi tạo *" htmlFor="create-cust-password">
                <div className="flex gap-1.5">
                  <Input
                    id="create-cust-password"
                    type="text"
                    required
                    minLength={6}
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    className="font-mono"
                  />
                  <Button
                    type="button"
                    variant="outline"
                    size="icon"
                    onClick={() => setPassword(generateTempPassword())}
                    title="Sinh mật khẩu ngẫu nhiên"
                    aria-label="Sinh mật khẩu ngẫu nhiên"
                  >
                    <KeyRound />
                  </Button>
                </div>
              </Field>
              <Field label="Số CCCD / CMND (tùy chọn)" htmlFor="create-cust-cccd">
                <Input
                  id="create-cust-cccd"
                  type="text"
                  placeholder="12 chữ số (nếu có)"
                  value={identityCardNumber}
                  onChange={(e) => setIdentityCardNumber(e.target.value)}
                  className="font-mono"
                />
              </Field>
              <Field label="Ngày Sinh" htmlFor="create-cust-dob">
                <Input
                  id="create-cust-dob"
                  type="date"
                  value={dateOfBirth}
                  onChange={(e) => setDateOfBirth(e.target.value)}
                />
              </Field>
              <Field label="Giới Tính">
                <Select value={gender || 'NONE'} onValueChange={(v) => setGender(v === 'NONE' ? '' : v)}>
                  <SelectTrigger className="w-full">
                    <SelectValue />
                  </SelectTrigger>
                  <SelectContent>
                    <SelectItem value="NONE">-- Chưa chọn --</SelectItem>
                    <SelectItem value="MALE">Nam</SelectItem>
                    <SelectItem value="FEMALE">Nữ</SelectItem>
                    <SelectItem value="OTHER">Khác</SelectItem>
                  </SelectContent>
                </Select>
              </Field>
              <Field label="Trạng thái định danh ban đầu">
                <Select value={kycTier} onValueChange={(v) => setKycTier(v as 'UNVERIFIED' | 'TIER_1')}>
                  <SelectTrigger className="w-full">
                    <SelectValue />
                  </SelectTrigger>
                  <SelectContent>
                    <SelectItem value="UNVERIFIED">UNVERIFIED (Khách eKYC Mobile)</SelectItem>
                    <SelectItem value="TIER_1">TIER_1 (Đã đối chiếu CCCD quầy)</SelectItem>
                  </SelectContent>
                </Select>
              </Field>
            </div>

            {isManager ? (
              <Field label="Chi Nhánh Quản Lý" htmlFor="create-cust-branch">
                <Input
                  id="create-cust-branch"
                  type="text"
                  value={branchId}
                  onChange={(e) => setBranchId(e.target.value)}
                  placeholder="BR_MAIN / BR_Q1"
                />
              </Field>
            ) : null}

            <Field label="Địa Chỉ Thường Trú" htmlFor="create-cust-address">
              <Input
                id="create-cust-address"
                type="text"
                placeholder="Số nhà, Phường/Xã, Quận/Huyện, Tỉnh/TP"
                value={address}
                onChange={(e) => setAddress(e.target.value)}
              />
            </Field>

            <DialogFooter>
              <Button type="button" variant="outline" onClick={handleClose} disabled={submitting}>
                Hủy
              </Button>
              <Button type="submit" disabled={submitting}>
                {submitting ? <Spinner /> : <UserPlus />}
                {submitting ? 'Đang tạo tài khoản...' : 'Tạo Tài Khoản & Ví'}
              </Button>
            </DialogFooter>
          </form>
        )}
      </DialogContent>
    </Dialog>
  );
}
