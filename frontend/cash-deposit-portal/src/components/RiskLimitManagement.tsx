import React, { useCallback, useEffect, useState } from 'react';
import { Activity, CheckCircle2, Play, Plus, RefreshCw, ShieldCheck } from 'lucide-react';
import { LoggedInStaff, RiskDecisionRecord, RiskLimitPolicyRecord, RiskRuleRecord } from '../types';
import { ApiService } from '../api';
import { formatCurrency } from '../utils';
import { Alert, AlertDescription } from '@/components/ui/alert';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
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
import { ConfirmDialog } from '@/components/shared/ConfirmDialog';
import { SectionCard } from '@/components/shared/SectionCard';
import { StatusBadge } from '@/components/shared/StatusBadge';
import { EmptyState, ErrorAlert } from '@/components/shared/form';

interface RiskLimitManagementProps {
  currentStaff: LoggedInStaff;
}

export function RiskLimitManagement({ currentStaff }: RiskLimitManagementProps) {
  const [rules, setRules] = useState<RiskRuleRecord[]>([]);
  const [limits, setLimits] = useState<RiskLimitPolicyRecord[]>([]);
  const [decisions, setDecisions] = useState<RiskDecisionRecord[]>([]);
  const [loading, setLoading] = useState(false);
  const [simAmount, setSimAmount] = useState('3500000');
  const [simChannel, setSimChannel] = useState('CARD_ECOM');
  const [simTier, setSimTier] = useState('TIER_2');
  const [simResult, setSimResult] = useState<string | null>(null);
  const [notice, setNotice] = useState<{ type: 'success' | 'error'; text: string } | null>(null);
  const [editLimitTarget, setEditLimitTarget] = useState<RiskLimitPolicyRecord | null>(null);
  const [newRuleOpen, setNewRuleOpen] = useState(false);
  const isManager = currentStaff.role === 'MANAGER';

  const loadData = useCallback(async () => {
    setLoading(true);
    const [rulesRes, limRes, decRes] = await Promise.all([
      ApiService.fetchRiskRules(currentStaff),
      ApiService.fetchRiskLimits(currentStaff),
      ApiService.fetchRiskDecisions(currentStaff),
    ]);
    setLoading(false);
    if (rulesRes.success) setRules(rulesRes.data);
    if (limRes.success) setLimits(limRes.data);
    if (decRes.success) setDecisions(decRes.data);
    if (!rulesRes.success || !limRes.success) {
      setNotice({ type: 'error', text: rulesRes.message || limRes.message || 'Không tải được cấu hình Risk & Limit' });
    }
  }, [currentStaff]);

  useEffect(() => {
    loadData();
  }, [loadData]);

  const confirmEditLimit = async (rawDaily?: string) => {
    if (!editLimitTarget || !rawDaily) return;
    const lim = editLimitTarget;
    const daily = Number(rawDaily);
    if (!Number.isFinite(daily) || daily < 0) return;
    const res = await ApiService.upsertRiskLimit(currentStaff, {
      targetType: lim.targetType,
      targetId: lim.targetId,
      perTransactionLimitVnd: Math.min(lim.perTransactionLimitVnd, daily),
      dailyLimitVnd: daily,
      monthlyLimitVnd: Math.max(lim.monthlyLimitVnd, daily),
      reason: 'Updated via Teller Portal',
    });
    if (res.success) {
      setNotice({ type: 'success', text: `Đã cập nhật hạn mức ${lim.targetType}:${lim.targetId}.` });
      loadData();
    } else {
      setNotice({ type: 'error', text: res.message || 'Cập nhật hạn mức thất bại' });
    }
  };

  const confirmQuickRule = async (code?: string) => {
    if (!code) return;
    const res = await ApiService.createAndPublishRiskRule(currentStaff, {
      code,
      name: `Portal rule ${code}`,
      version: 1,
      priority: 15,
      action: 'REVIEW',
      scoreDelta: 50,
      condition: { minAmountVnd: 20000000 },
    });
    if (res.success) {
      setNotice({ type: 'success', text: `Đã tạo và hot-reload publish rule ${code}.` });
      loadData();
    } else {
      setNotice({ type: 'error', text: res.message || 'Không tạo được rule' });
    }
  };

  const handleSimulate = async () => {
    setSimResult(null);
    const res = await ApiService.evaluateRiskShadow(currentStaff, {
      transactionId: `portal-sim-${Date.now()}`,
      userId: currentStaff.id,
      amountVnd: Number(simAmount) || 0,
      transactionType: 'TRANSFER',
      channel: simChannel,
      kycTier: simTier,
      deviceTrusted: true,
      shadowMode: true,
    });
    if (res.success && res.data) {
      setSimResult(
        `${res.data.decision} | score=${res.data.score} | reasons=${(res.data.reasonCodes || []).join(',') || 'NONE'}`
      );
    } else {
      setSimResult(res.message || 'Lỗi giả lập');
    }
  };

  return (
    <SectionCard
      title="Quản trị rủi ro & hạn mức động (risk-limit-service Go :8086)"
      description="Cấu hình hạn mức KYC Tier, Dynamic Rule Engine hot-reload qua Redis và Audit Trail quyết định"
      icon={<ShieldCheck />}
      actions={
        <>
          {isManager ? (
            <Button type="button" size="sm" onClick={() => setNewRuleOpen(true)}>
              <Plus />
              Tạo &amp; Publish Rule
            </Button>
          ) : null}
          <Button type="button" variant="outline" size="sm" onClick={loadData} disabled={loading}>
            <RefreshCw className={loading ? 'animate-spin' : ''} />
            Làm mới
          </Button>
        </>
      }
    >
      {!isManager ? (
        <Alert>
          <AlertDescription>
            TELLER chỉ có quyền xem hạn mức, rules và audit quyết định. Quyền sửa hạn mức / publish rule thuộc MANAGER.
          </AlertDescription>
        </Alert>
      ) : null}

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

      {isManager ? (
        <div className="flex flex-wrap items-center gap-2.5 rounded-lg border bg-muted/40 p-3.5">
          <span className="flex items-center gap-1.5 text-xs font-semibold">
            <Activity className="size-4 text-muted-foreground" />
            Giả lập Shadow Check:
          </span>
          <Input
            type="number"
            value={simAmount}
            onChange={(e) => setSimAmount(e.target.value)}
            className="h-8 w-36 font-mono text-xs"
            placeholder="Số tiền VND"
          />
          <Select value={simChannel} onValueChange={setSimChannel}>
            <SelectTrigger size="sm" className="w-36">
              <SelectValue />
            </SelectTrigger>
            <SelectContent>
              <SelectItem value="APP">APP</SelectItem>
              <SelectItem value="CARD_ECOM">CARD_ECOM</SelectItem>
              <SelectItem value="CARD_POS">CARD_POS</SelectItem>
              <SelectItem value="WEB">WEB</SelectItem>
            </SelectContent>
          </Select>
          <Select value={simTier} onValueChange={setSimTier}>
            <SelectTrigger size="sm" className="w-28">
              <SelectValue />
            </SelectTrigger>
            <SelectContent>
              <SelectItem value="TIER_1">TIER_1</SelectItem>
              <SelectItem value="TIER_2">TIER_2</SelectItem>
              <SelectItem value="TIER_3">TIER_3</SelectItem>
            </SelectContent>
          </Select>
          <Button type="button" variant="outline" size="sm" onClick={handleSimulate}>
            <Play />
            Đánh giá
          </Button>
          {simResult ? (
            <Badge variant="secondary" className="font-mono text-xs">
              {simResult}
            </Badge>
          ) : null}
        </div>
      ) : null}

      <div className="flex flex-col gap-3">
        <h3 className="text-sm font-semibold">Chính sách hạn mức ({limits.length})</h3>
        <Table>
          <TableHeader>
            <TableRow>
              <TableHead>Đối tượng</TableHead>
              <TableHead className="text-right">Mỗi giao dịch</TableHead>
              <TableHead className="text-right">Ngày</TableHead>
              <TableHead className="text-right">Tháng</TableHead>
              {isManager ? <TableHead className="text-right">Thao tác</TableHead> : null}
            </TableRow>
          </TableHeader>
          <TableBody>
            {loading && limits.length === 0 ? (
              <TableRow>
                <TableCell colSpan={isManager ? 5 : 4}>
                  <Skeleton className="h-8 w-full" />
                </TableCell>
              </TableRow>
            ) : limits.length === 0 ? (
              <TableRow>
                <TableCell colSpan={isManager ? 5 : 4}>
                  <EmptyState icon={<ShieldCheck />} message="Chưa có chính sách hạn mức nào." />
                </TableCell>
              </TableRow>
            ) : (
              limits.map((lim) => (
                <TableRow key={lim.id}>
                  <TableCell className="font-mono font-semibold">
                    {lim.targetType}:{lim.targetId}
                  </TableCell>
                  <TableCell className="text-right font-mono tabular-nums">
                    {formatCurrency(lim.perTransactionLimitVnd)}
                  </TableCell>
                  <TableCell className="text-right font-mono tabular-nums">
                    {formatCurrency(lim.dailyLimitVnd)}
                  </TableCell>
                  <TableCell className="text-right font-mono tabular-nums">
                    {formatCurrency(lim.monthlyLimitVnd)}
                  </TableCell>
                  {isManager ? (
                    <TableCell className="text-right">
                      <Button
                        type="button"
                        variant="outline"
                        size="xs"
                        onClick={() => setEditLimitTarget(lim)}
                      >
                        Sửa hạn mức
                      </Button>
                    </TableCell>
                  ) : null}
                </TableRow>
              ))
            )}
          </TableBody>
        </Table>
      </div>

      <div className="flex flex-col gap-3 pt-2">
        <h3 className="text-sm font-semibold">
          Dynamic Rules ({rules.length}) &amp; Quyết định gần nhất ({decisions.length})
        </h3>
        <div className="grid grid-cols-1 gap-4 2xl:grid-cols-2">
          <Table>
            <TableHeader>
              <TableRow>
                <TableHead>Rule</TableHead>
                <TableHead>Action</TableHead>
                <TableHead>Version</TableHead>
              </TableRow>
            </TableHeader>
            <TableBody>
              {rules.length === 0 ? (
                <TableRow>
                  <TableCell colSpan={3}>
                    <EmptyState message="Chưa có rule nào." />
                  </TableCell>
                </TableRow>
              ) : (
                rules.slice(0, 15).map((r) => (
                  <TableRow key={r.id}>
                    <TableCell>
                      <div className="font-mono font-semibold text-xs">{r.code}</div>
                      <div className="text-muted-foreground text-xs">{r.name}</div>
                    </TableCell>
                    <TableCell className="whitespace-nowrap">
                      <StatusBadge
                        tone={r.action === 'BLOCK' ? 'negative' : r.action === 'REVIEW' ? 'warning' : 'info'}
                        label={`${r.action} (+${r.scoreDelta})`}
                      />
                    </TableCell>
                    <TableCell className="whitespace-nowrap font-mono text-xs">
                      v{r.version} • {r.published ? 'LIVE' : 'DRAFT'}
                    </TableCell>
                  </TableRow>
                ))
              )}
            </TableBody>
          </Table>

          <Table>
            <TableHeader>
              <TableRow>
                <TableHead>TX / Channel</TableHead>
                <TableHead className="text-right">Số tiền</TableHead>
                <TableHead>Quyết định</TableHead>
              </TableRow>
            </TableHeader>
            <TableBody>
              {decisions.length === 0 ? (
                <TableRow>
                  <TableCell colSpan={3}>
                    <EmptyState message="Chưa có quyết định nào." />
                  </TableCell>
                </TableRow>
              ) : (
                decisions.slice(0, 15).map((d) => (
                  <TableRow key={d.decisionId}>
                    <TableCell>
                      <div className="max-w-[220px] truncate font-mono text-xs font-medium" title={d.transactionId}>
                        {d.transactionId}
                      </div>
                      <div className="text-muted-foreground text-[11px]">
                        {d.channel} • {d.kycTier} {d.shadowMode ? '• SHADOW' : ''}
                      </div>
                    </TableCell>
                    <TableCell className="whitespace-nowrap text-right font-mono text-xs tabular-nums">
                      {formatCurrency(d.amountVnd)}
                    </TableCell>
                    <TableCell className="whitespace-nowrap">
                      <StatusBadge
                        status={d.decision}
                        label={`${d.decision} (${d.score})`}
                      />
                    </TableCell>
                  </TableRow>
                ))
              )}
            </TableBody>
          </Table>
        </div>
      </div>

      <ConfirmDialog
        open={Boolean(editLimitTarget)}
        onOpenChange={(open) => { if (!open) setEditLimitTarget(null); }}
        onConfirm={confirmEditLimit}
        title="Cập nhật hạn mức ngày"
        description={
          editLimitTarget
            ? `Nhập hạn mức NGÀY mới (VND) cho ${editLimitTarget.targetType}:${editLimitTarget.targetId}.`
            : ''
        }
        confirmLabel="Lưu hạn mức"
        prompt={{
          label: 'Hạn mức ngày (VND)',
          defaultValue: editLimitTarget ? String(editLimitTarget.dailyLimitVnd) : '',
          placeholder: 'Nhập số tiền VND...',
        }}
      />

      <ConfirmDialog
        open={newRuleOpen}
        onOpenChange={setNewRuleOpen}
        onConfirm={confirmQuickRule}
        title="Tạo & Publish Dynamic Rule"
        description="Rule mới sẽ được hot-reload ngay vào Redis Rule Engine."
        confirmLabel="Tạo & Publish"
        prompt={{
          label: 'Mã rule mới',
          defaultValue: `PORTAL_ECOM_${Date.now().toString().slice(-4)}`,
          placeholder: 'VD: PORTAL_ECOM_01',
        }}
      />
    </SectionCard>
  );
}
