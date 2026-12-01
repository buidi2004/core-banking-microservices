import React, { useState, useEffect } from 'react';
import { LoggedInStaff, AdminSavingsAccount } from '../types';
import { ApiService } from '../api';
import { formatCurrency } from '../utils';
import { PiggyBank, RefreshCw, Download, Wallet, CheckCircle2, Percent, Archive } from 'lucide-react';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Skeleton } from '@/components/ui/skeleton';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from '@/components/ui/table';
import { Tabs, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { SectionCard } from '@/components/shared/SectionCard';
import { StatCard, StatCardTone } from '@/components/shared/StatCard';
import { StatusBadge } from '@/components/shared/StatusBadge';
import { EmptyState, SearchInput } from '@/components/shared/form';

interface SavingsManagementProps {
  currentStaff: LoggedInStaff;
  onRefresh?: () => void;
}

export function SavingsManagement({ currentStaff, onRefresh }: SavingsManagementProps) {
  const [savingsList, setSavingsList] = useState<AdminSavingsAccount[]>([]);
  const [loading, setLoading] = useState(false);
  const [searchTerm, setSearchTerm] = useState('');
  const [statusFilter, setStatusFilter] = useState<'ALL' | 'ACTIVE' | 'SETTLED'>('ALL');

  const loadData = async () => {
    setLoading(true);
    try {
      const data = await ApiService.fetchAdminSavings(currentStaff);
      setSavingsList(data);
    } catch (e) {
      console.error(e);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData();
  }, []);

  const filteredList = savingsList.filter((item) => {
    const matchStatus = statusFilter === 'ALL' || item.status === statusFilter;
    const matchSearch =
      searchTerm === '' ||
      item.accountNumber.toLowerCase().includes(searchTerm.toLowerCase()) ||
      item.userId.toLowerCase().includes(searchTerm.toLowerCase()) ||
      item.productName.toLowerCase().includes(searchTerm.toLowerCase());
    return matchStatus && matchSearch;
  });

  const totalPrincipal = savingsList.reduce((sum, item) => sum + (item.principal || 0), 0);
  const activePrincipal = savingsList
    .filter((item) => item.status === 'ACTIVE')
    .reduce((sum, item) => sum + (item.principal || 0), 0);
  const activeCount = savingsList.filter((item) => item.status === 'ACTIVE').length;
  const settledCount = savingsList.filter((item) => item.status === 'SETTLED').length;

  const handleExportSavingsReport = () => {
    const now = new Date().toISOString().split('T')[0];
    const headers =
      '\ufeffSố Tài Khoản Tiết Kiệm,Mã Khách Hàng,Tên Sản Phẩm,Số Tiền Gốc (VND),Lãi Suất (%/năm),Kỳ Hạn (Tháng),Trạng Thái,Ngày Bắt Đầu,Ngày Đáo Hạn\n';
    const rows = filteredList
      .map(
        (s) =>
          `"${s.accountNumber}","${s.userId}","${s.productName}",${s.principal},${s.interestRate},${s.termMonths},"${s.status}","${s.startDate}","${s.maturityDate}"`
      )
      .join('\n');

    const blob = new Blob([headers + rows], { type: 'text/csv;charset=utf-8;' });
    const url = window.URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `danh-muc-huy-dong-tiet-kiem-${now}.csv`;
    document.body.appendChild(a);
    a.click();
    window.URL.revokeObjectURL(url);
    document.body.removeChild(a);
  };

  return (
    <SectionCard
      title="Quản lý tiền gửi tiết kiệm toàn hệ thống (Core Savings)"
      description="Theo dõi danh mục huy động vốn dân cư, kỳ hạn lãi suất và trạng thái tất toán các sổ tiết kiệm"
      icon={<PiggyBank />}
      actions={
        <>
          <Button type="button" variant="outline" size="sm" onClick={handleExportSavingsReport}>
            <Download />
            Xuất Danh Mục Tiết Kiệm (CSV)
          </Button>
          <Button
            type="button"
            variant="outline"
            size="sm"
            onClick={() => {
              loadData();
              if (onRefresh) onRefresh();
            }}
            disabled={loading}
          >
            <RefreshCw className={loading ? 'animate-spin' : ''} />
            Làm mới
          </Button>
        </>
      }
    >
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
        <StatCard
          label="Tổng huy động vốn"
          value={formatCurrency(totalPrincipal)}
          hint="Toàn bộ danh mục"
          icon={<Wallet />}
        />
        <StatCardTone
          label="Số dư đang hoạt động"
          value={formatCurrency(activePrincipal)}
          tone="positive"
          hint={`${activeCount} sổ đang sinh lãi`}
          icon={<CheckCircle2 />}
        />
        <StatCard
          label="Sổ đã tất toán"
          value={`${settledCount} sổ`}
          hint="Đã hoàn gốc + lãi"
          icon={<Archive />}
        />
        <StatCardTone
          label="Lãi suất bình quân"
          value="5.8% - 7.2%"
          tone="warning"
          hint="Kỳ hạn 1 - 24 tháng"
          icon={<Percent />}
        />
      </div>

      <div className="flex flex-col gap-3 sm:flex-row sm:items-center">
        <SearchInput
          value={searchTerm}
          onChange={setSearchTerm}
          placeholder="Tìm theo số sổ TK, mã User hoặc gói tiết kiệm..."
          className="flex-1"
        />
        <Tabs value={statusFilter} onValueChange={(v) => setStatusFilter(v as typeof statusFilter)}>
          <TabsList>
            <TabsTrigger value="ALL">Tất cả</TabsTrigger>
            <TabsTrigger value="ACTIVE">Đang hiệu lực</TabsTrigger>
            <TabsTrigger value="SETTLED">Đã tất toán</TabsTrigger>
          </TabsList>
        </Tabs>
      </div>

      {loading && savingsList.length === 0 ? (
        <div className="flex flex-col gap-2">
          {Array.from({ length: 4 }).map((_, i) => (
            <Skeleton key={i} className="h-12 w-full" />
          ))}
        </div>
      ) : filteredList.length === 0 ? (
        <EmptyState icon={<PiggyBank />} message="Không tìm thấy sổ tiết kiệm nào" />
      ) : (
        <Table className="text-xs">
          <TableHeader>
            <TableRow>
              <TableHead>Số sổ tiết kiệm</TableHead>
              <TableHead>User ID</TableHead>
              <TableHead>Gói sản phẩm</TableHead>
              <TableHead className="text-right">Gốc tiền gửi</TableHead>
              <TableHead className="text-center">Kỳ hạn / Lãi suất</TableHead>
              <TableHead className="text-right">Lãi dự kiến</TableHead>
              <TableHead>Ngày gửi &amp; đáo hạn</TableHead>
              <TableHead className="text-center">Trạng thái</TableHead>
            </TableRow>
          </TableHeader>
          <TableBody>
            {filteredList.map((item) => {
              const isActive = item.status === 'ACTIVE';
              return (
                <TableRow key={item.id}>
                  <TableCell className="whitespace-nowrap font-mono font-semibold">{item.accountNumber}</TableCell>
                  <TableCell>
                    <div className="max-w-[120px] truncate font-mono text-muted-foreground" title={item.userId}>
                      {item.userId}
                    </div>
                  </TableCell>
                  <TableCell className="max-w-[170px]">
                    <div className="font-medium">{item.productName}</div>
                    <div className="text-muted-foreground text-[11px]">{item.rolloverType}</div>
                  </TableCell>
                  <TableCell className="whitespace-nowrap text-right font-mono font-semibold tabular-nums">
                    {formatCurrency(item.principal)}
                  </TableCell>
                  <TableCell className="whitespace-nowrap text-center">
                    <Badge variant="secondary" className="font-mono text-[11px]">
                      {item.termMonths}T @ {item.interestRate}%
                    </Badge>
                  </TableCell>
                  <TableCell className="whitespace-nowrap text-right font-mono font-semibold text-emerald-600 tabular-nums dark:text-emerald-400">
                    {formatCurrency(item.expectedInterest || 0)}
                  </TableCell>
                  <TableCell className="whitespace-nowrap text-muted-foreground text-[11px]">
                    <div>Từ: {item.startDate}</div>
                    <div>Đến: {item.maturityDate}</div>
                  </TableCell>
                  <TableCell className="whitespace-nowrap text-center">
                    <StatusBadge
                      tone={isActive ? 'success' : 'neutral'}
                      label={isActive ? 'ĐANG HIỆU LỰC' : 'ĐÃ TẤT TOÁN'}
                    />
                  </TableCell>
                </TableRow>
              );
            })}
          </TableBody>
        </Table>
      )}
    </SectionCard>
  );
}
