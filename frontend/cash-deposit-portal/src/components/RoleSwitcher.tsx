import React from 'react';
import { Role } from '../types';
import { UserCheck, ShieldCheck } from 'lucide-react';
import { Button } from '@/components/ui/button';

interface RoleSwitcherProps {
  role: Role;
  onSwitch: (role: Role) => void;
}

export function RoleSwitcher({ role, onSwitch }: RoleSwitcherProps) {
  return (
    <div className="inline-flex items-center gap-1 rounded-lg bg-muted p-1">
      <Button
        type="button"
        size="sm"
        variant={role === 'TELLER' ? 'default' : 'ghost'}
        onClick={() => onSwitch('TELLER')}
      >
        <UserCheck />
        Giao dịch viên (Teller)
      </Button>
      <Button
        type="button"
        size="sm"
        variant={role === 'MANAGER' ? 'default' : 'ghost'}
        onClick={() => onSwitch('MANAGER')}
      >
        <ShieldCheck />
        Kiểm soát viên (Manager)
      </Button>
    </div>
  );
}
