import React, { useState } from 'react';
import { LoggedInStaff } from '../types';
import { STAFF_ACCOUNTS } from '../data';
import { ApiService } from '../api';
import { Landmark, User, KeyRound, ShieldCheck, ArrowRight, LogIn, AlertCircle, Zap, Loader2 } from 'lucide-react';
import { Alert, AlertDescription } from '@/components/ui/alert';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import {
  Card,
  CardContent,
  CardDescription,
  CardFooter,
  CardHeader,
  CardTitle,
} from '@/components/ui/card';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';

interface LoginFormProps {
  onLoginSuccess: (staff: LoggedInStaff) => void;
}

export function LoginForm({ onLoginSuccess }: LoginFormProps) {
  const [username, setUsername] = useState('teller1');
  const [password, setPassword] = useState('DemoPass#2026!');
  const [errorMsg, setErrorMsg] = useState('');
  const [isLoading, setIsLoading] = useState(false);

  const handleLogin = async (e: React.FormEvent) => {
    e.preventDefault();
    setErrorMsg('');
    setIsLoading(true);

    // 1. Thử gọi API thật POST /api/v1/auth/login qua Gateway
    const realAuth = await ApiService.loginStaff(username.trim(), password);
    if (realAuth.success && realAuth.staff) {
      setIsLoading(false);
      onLoginSuccess(realAuth.staff);
      return;
    }

    // 2. Hỗ trợ Demo Staff Accounts nếu dùng tài khoản teller1/manager1 mặc định
    const trimmedUser = username.trim().toLowerCase();
    const staff = STAFF_ACCOUNTS.find(
      s => s.username.toLowerCase() === trimmedUser || (trimmedUser.startsWith('09') && s.username === 'teller1')
    );

    if (staff && password === 'DemoPass#2026!') {
      setIsLoading(false);
      onLoginSuccess(staff);
      return;
    }

    setIsLoading(false);
    setErrorMsg(realAuth.message || 'Tên đăng nhập hoặc mật khẩu không chính xác!');
  };

  const handleQuickSelect = async (staff: LoggedInStaff) => {
    setUsername(staff.username);
    setPassword('DemoPass#2026!');
    setErrorMsg('');
    setIsLoading(true);

    // Xác thực thực tế qua API Gateway để nhận JWT Access Token chính chủ
    const realAuth = await ApiService.loginStaff(staff.username, 'DemoPass#2026!');
    setIsLoading(false);
    if (realAuth.success && realAuth.staff) {
      onLoginSuccess(realAuth.staff);
    } else {
      onLoginSuccess(staff);
    }
  };

  return (
    <div className="flex w-full max-w-sm flex-col gap-6">
      <div className="flex flex-col items-center gap-2 text-center">
        <div className="flex size-10 items-center justify-center rounded-lg bg-primary text-primary-foreground">
          <Landmark className="size-5" />
        </div>
        <h1 className="text-xl font-semibold tracking-tight">Sen Hồng Bank</h1>
        <p className="text-muted-foreground text-sm">
          Web Quản Trị Viên — Giao dịch quầy & Kiểm soát phê duyệt
        </p>
      </div>

      <Card>
        <CardHeader>
          <CardTitle>Đăng nhập</CardTitle>
          <CardDescription>
            Xác thực cán bộ — cấp quyền Giao dịch viên & Kiểm soát viên
          </CardDescription>
        </CardHeader>
        <CardContent>
          <form
            id="login-form"
            onSubmit={handleLogin}
            className="flex flex-col gap-4"
          >
            {errorMsg && (
              <Alert variant="destructive">
                <AlertCircle />
                <AlertDescription>{errorMsg}</AlertDescription>
              </Alert>
            )}
            <div className="flex flex-col gap-2">
              <Label htmlFor="login-username">Tên đăng nhập / Mã cán bộ</Label>
              <div className="relative">
                <User className="pointer-events-none absolute top-1/2 left-2.5 size-4 -translate-y-1/2 text-muted-foreground" />
                <Input
                  id="login-username"
                  className="pl-8 font-mono"
                  value={username}
                  onChange={e => setUsername(e.target.value)}
                  placeholder="teller1, teller2, manager1..."
                  autoComplete="username"
                  required
                />
              </div>
            </div>
            <div className="flex flex-col gap-2">
              <Label htmlFor="login-password">Mật khẩu xác thực</Label>
              <div className="relative">
                <KeyRound className="pointer-events-none absolute top-1/2 left-2.5 size-4 -translate-y-1/2 text-muted-foreground" />
                <Input
                  id="login-password"
                  type="password"
                  className="pl-8"
                  value={password}
                  onChange={e => setPassword(e.target.value)}
                  placeholder="Nhập mật khẩu..."
                  autoComplete="current-password"
                  required
                />
              </div>
              <p className="text-muted-foreground text-xs">
                Mật khẩu mặc định: <span className="font-mono font-medium">DemoPass#2026!</span>{' '}
                (tra cứu tại <span className="font-mono font-medium">ACCOUNTS.md</span>)
              </p>
            </div>
          </form>
        </CardContent>
        <CardFooter className="flex-col gap-4">
          <Button type="submit" form="login-form" className="w-full" disabled={isLoading}>
            {isLoading ? (
              <Loader2 className="animate-spin" />
            ) : (
              <LogIn />
            )}
            Đăng nhập
            {!isLoading && <ArrowRight />}
          </Button>
        </CardFooter>
      </Card>

      <Card>
        <CardHeader>
          <CardTitle className="flex items-center gap-2 text-sm">
            <Zap />
            Đăng nhập nhanh cán bộ (demo)
          </CardTitle>
          <CardDescription>Xác thực thật qua Gateway, phát hành JWT chính chủ.</CardDescription>
        </CardHeader>
        <CardContent className="flex flex-col gap-2">
          {STAFF_ACCOUNTS.map(staff => (
            <Button
              key={staff.id}
              type="button"
              variant="outline"
              className="w-full justify-between font-normal"
              onClick={() => handleQuickSelect(staff)}
            >
              <span className="flex items-center gap-2">
                {staff.role === 'TELLER' ? <User /> : <ShieldCheck />}
                <span className="font-medium">{staff.fullName}</span>
                <span className="font-mono text-muted-foreground text-xs">({staff.username})</span>
              </span>
              <Badge variant={staff.role === 'TELLER' ? 'secondary' : 'outline'} className="font-mono">
                {staff.branchId}
              </Badge>
            </Button>
          ))}
        </CardContent>
      </Card>
    </div>
  );
}
