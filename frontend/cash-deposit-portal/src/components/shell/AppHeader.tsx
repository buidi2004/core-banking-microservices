import { ClockIcon, RefreshCwIcon } from 'lucide-react';
import { LoggedInStaff } from '../../types';
import { cn } from '@/lib/utils';
import { Badge } from '@/components/ui/badge';
import { Breadcrumb, BreadcrumbItem, BreadcrumbList, BreadcrumbPage, BreadcrumbSeparator } from '@/components/ui/breadcrumb';
import { Button } from '@/components/ui/button';
import { Kbd, KbdGroup } from '@/components/ui/kbd';
import { Separator } from '@/components/ui/separator';
import { SidebarTrigger } from '@/components/ui/sidebar';
import { Tooltip, TooltipContent, TooltipTrigger } from '@/components/ui/tooltip';
import { TabId, NavTab } from './nav';
import { NavUser } from './NavUser';
import { ThemeToggle } from './ThemeToggle';

type AppHeaderProps = {
  tab?: NavTab;
  currentTime: string;
  gatewayOnline: boolean;
  isRefreshing: boolean;
  onRefresh: () => void;
  onNavigateHome: (tab: TabId) => void;
  staff: LoggedInStaff;
  onLogout: () => void;
};

export function AppHeader({
  tab,
  currentTime,
  gatewayOnline,
  isRefreshing,
  onRefresh,
  onNavigateHome,
  staff,
  onLogout,
}: AppHeaderProps) {
  const Icon = tab?.icon;
  return (
    <header className="mb-6 flex flex-wrap items-center justify-between gap-2">
      <div className="flex items-center gap-3">
        <Tooltip delayDuration={400}>
          <TooltipTrigger asChild>
            <SidebarTrigger aria-label="Thu gọn/mở sidebar" />
          </TooltipTrigger>
          <TooltipContent className="px-2 py-1" side="right">
            Thu gọn sidebar{' '}
            <KbdGroup>
              <Kbd>⌘</Kbd>
              <Kbd>b</Kbd>
            </KbdGroup>
          </TooltipContent>
        </Tooltip>
        <Separator
          className="mr-1 h-4 data-[orientation=vertical]:self-center"
          orientation="vertical"
        />
        <Breadcrumb>
          <BreadcrumbList>
            <BreadcrumbItem>
              <button
                type="button"
                onClick={() => onNavigateHome('DEPOSIT')}
                className="text-muted-foreground transition-colors hover:text-foreground"
              >
                Sen Hồng Bank
              </button>
            </BreadcrumbItem>
            {tab && (
              <>
                <BreadcrumbSeparator />
                <BreadcrumbItem>
                  <BreadcrumbPage className="flex items-center gap-2 [&>svg]:size-3.5">
                    {Icon && <Icon />}
                    {tab.label}
                  </BreadcrumbPage>
                </BreadcrumbItem>
              </>
            )}
          </BreadcrumbList>
        </Breadcrumb>
      </div>
      <div className="flex items-center gap-2">
        <Badge
          variant="outline"
          className="gap-1.5 font-normal text-muted-foreground"
          title={gatewayOnline ? 'API Gateway :8080 sẵn sàng' : 'Backend offline — đang chạy chế độ cục bộ'}
        >
          <span
            className={cn(
              'size-1.5 rounded-full',
              gatewayOnline ? 'bg-emerald-500' : 'bg-destructive'
            )}
          />
          {gatewayOnline ? 'Gateway :8080' : 'Chế độ cục bộ'}
        </Badge>
        <span className="hidden items-center gap-1.5 font-mono text-muted-foreground text-xs md:inline-flex">
          <ClockIcon className="size-3.5" />
          {currentTime} (UTC+7)
        </span>
        <Button
          variant="ghost"
          size="icon"
          aria-label="Làm mới dữ liệu từ Backend"
          title="Đồng bộ lại dữ liệu tức thời từ Backend Gateway"
          onClick={onRefresh}
        >
          <RefreshCwIcon className={cn('size-4', isRefreshing && 'animate-spin')} />
        </Button>
        <ThemeToggle />
        <Separator
          className="h-4 data-[orientation=vertical]:self-center"
          orientation="vertical"
        />
        <NavUser staff={staff} onLogout={onLogout} />
      </div>
    </header>
  );
}
