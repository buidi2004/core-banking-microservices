import { Landmark } from 'lucide-react';
import { LoggedInStaff } from '../../types';
import { cn } from '@/lib/utils';
import {
  Sidebar,
  SidebarContent,
  SidebarFooter,
  SidebarGroup,
  SidebarGroupLabel,
  SidebarHeader,
  SidebarMenu,
  SidebarMenuButton,
  SidebarMenuItem,
  SidebarRail,
} from '@/components/ui/sidebar';
import { CATEGORY_GROUP_LABELS, NavCategory, NavTab, TabId } from './nav';

type AppSidebarProps = {
  tabs: NavTab[];
  activeTab: TabId;
  onSelect: (tab: TabId) => void;
  staff: LoggedInStaff;
  gatewayOnline: boolean;
};

export function AppSidebar({ tabs, activeTab, onSelect, staff, gatewayOnline }: AppSidebarProps) {
  const groups = (Object.keys(CATEGORY_GROUP_LABELS) as NavCategory[])
    .map((category) => ({
      label: CATEGORY_GROUP_LABELS[category],
      items: tabs.filter((t) => t.category === category),
    }))
    .filter((g) => g.items.length > 0);

  return (
    <Sidebar collapsible="icon" variant="floating">
      <SidebarHeader className="h-14 justify-center">
        <SidebarMenu>
          <SidebarMenuItem>
            <SidebarMenuButton size="lg" tooltip="Sen Hồng Bank — Web Quản Trị Viên" onClick={() => onSelect('DEPOSIT')}>
              <div className="flex size-8 items-center justify-center rounded-lg bg-primary text-primary-foreground [&_svg]:size-4.5">
                <Landmark />
              </div>
              <div className="grid flex-1 text-left leading-tight">
                <span className="truncate font-semibold text-sm">Sen Hồng Bank</span>
                <span className="truncate text-muted-foreground text-xs">
                  Web Quản Trị Viên
                </span>
              </div>
            </SidebarMenuButton>
          </SidebarMenuItem>
        </SidebarMenu>
      </SidebarHeader>
      <SidebarContent>
        {groups.map((group) => (
          <SidebarGroup key={group.label}>
            <SidebarGroupLabel>{group.label}</SidebarGroupLabel>
            <SidebarMenu>
              {group.items.map((tab) => {
                const Icon = tab.icon;
                return (
                  <SidebarMenuItem key={tab.id}>
                    <SidebarMenuButton
                      isActive={tab.id === activeTab}
                      tooltip={tab.label}
                      onClick={() => onSelect(tab.id)}
                    >
                      <Icon />
                      <span className="flex-1 truncate">{tab.label}</span>
                      {tab.badge ? (
                        <span
                          className={cn(
                            'ml-auto flex h-5 min-w-5 items-center justify-center rounded-full bg-primary px-1.5 text-[10px] font-semibold text-primary-foreground',
                            'group-data-[collapsible=icon]:hidden'
                          )}
                        >
                          {tab.badge}
                        </span>
                      ) : null}
                    </SidebarMenuButton>
                  </SidebarMenuItem>
                );
              })}
            </SidebarMenu>
          </SidebarGroup>
        ))}
      </SidebarContent>
      <SidebarFooter>
        <div className="rounded-lg border bg-muted/40 p-2.5 text-xs group-data-[collapsible=icon]:hidden">
          <div className="flex items-center gap-2">
            <span
              className={cn(
                'relative flex size-2',
                gatewayOnline ? 'text-emerald-500' : 'text-destructive'
              )}
            >
              <span
                className={cn(
                  'absolute inline-flex h-full w-full animate-ping rounded-full opacity-60',
                  gatewayOnline ? 'bg-emerald-500' : 'bg-destructive'
                )}
              />
              <span
                className={cn(
                  'relative inline-flex size-2 rounded-full',
                  gatewayOnline ? 'bg-emerald-500' : 'bg-destructive'
                )}
              />
            </span>
            <span className="font-mono">Gateway :8080</span>
            <span className="ml-auto font-medium">
              {gatewayOnline ? 'Sẵn sàng' : 'Offline'}
            </span>
          </div>
          <div className="mt-1.5 flex items-center justify-between gap-2 text-muted-foreground">
            <span className="truncate">{staff.branchName}</span>
            <span className="shrink-0 font-mono">{staff.branchId}</span>
          </div>
        </div>
      </SidebarFooter>
      <SidebarRail />
    </Sidebar>
  );
}
