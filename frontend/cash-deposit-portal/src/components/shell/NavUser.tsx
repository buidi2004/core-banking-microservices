import {
  ChevronsUpDownIcon,
  LogOutIcon,
  ShieldCheckIcon,
  UserCheckIcon,
} from 'lucide-react';
import { LoggedInStaff } from '../../types';
import {
  Avatar,
  AvatarFallback,
} from '@/components/ui/avatar';
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuLabel,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from '@/components/ui/dropdown-menu';

type NavUserProps = {
  staff: LoggedInStaff;
  onLogout: () => void;
};

function initialsOf(fullName: string): string {
  const words = fullName.trim().split(/\s+/);
  return words
    .slice(-2)
    .map((w) => w.charAt(0))
    .join('')
    .toUpperCase();
}

export function NavUser({ staff, onLogout }: NavUserProps) {
  const isTeller = staff.role === 'TELLER';
  return (
    <DropdownMenu>
      <DropdownMenuTrigger asChild>
        <button
          type="button"
          className="flex items-center gap-2 rounded-full p-1 outline-hidden transition-colors hover:bg-accent focus-visible:ring-2 focus-visible:ring-ring"
          aria-label="Tài khoản cán bộ đang đăng nhập"
        >
          <Avatar className="size-8">
            <AvatarFallback className="bg-primary text-xs font-semibold text-primary-foreground">
              {initialsOf(staff.fullName)}
            </AvatarFallback>
          </Avatar>
          <div className="hidden grid text-left leading-tight lg:grid">
            <span className="max-w-40 truncate text-sm font-medium">
              {staff.fullName}
            </span>
            <span className="text-muted-foreground text-xs">
              {isTeller ? 'Giao dịch viên' : 'Kiểm soát viên'} •{' '}
              <span className="font-mono">{staff.branchId}</span>
            </span>
          </div>
          <ChevronsUpDownIcon className="size-4 shrink-0 text-muted-foreground" />
        </button>
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end" className="w-60">
        <DropdownMenuLabel className="pointer-events-none flex items-center gap-2">
          <Avatar className="isolate size-8">
            <AvatarFallback className="bg-primary text-xs font-semibold text-primary-foreground">
              {initialsOf(staff.fullName)}
            </AvatarFallback>
          </Avatar>
          <div className="min-w-0">
            <span className="block truncate font-medium text-foreground">
              {staff.fullName}
            </span>
            <span className="block truncate text-muted-foreground text-xs">
              {staff.branchName}
            </span>
          </div>
        </DropdownMenuLabel>
        <DropdownMenuSeparator />
        <DropdownMenuItem disabled className="pointer-events-none">
          {isTeller ? <UserCheckIcon /> : <ShieldCheckIcon />}
          <span>
            Vai trò: <b>{isTeller ? 'TELLER' : 'MANAGER'}</b> • Chi nhánh{' '}
            <span className="font-mono">{staff.branchId}</span>
          </span>
        </DropdownMenuItem>
        <DropdownMenuSeparator />
        <DropdownMenuItem variant="destructive" onClick={onLogout}>
          <LogOutIcon />
          Đăng xuất
        </DropdownMenuItem>
      </DropdownMenuContent>
    </DropdownMenu>
  );
}
