import React, { useCallback, useEffect, useState } from 'react';
import {
  AlertTriangle,
  BarChart3,
  Bot,
  CheckCircle2,
  Database,
  Download,
  FilePlus2,
  FileText,
  RefreshCw,
  Search,
  Send,
  Settings2,
  ShieldAlert,
  Sparkles,
  ThumbsDown,
  ThumbsUp,
  Trash2,
} from 'lucide-react';
import {
  Area,
  AreaChart,
  Bar,
  BarChart,
  CartesianGrid,
  Cell,
  Legend,
  Pie,
  PieChart,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from 'recharts';
import { ApiService } from '../api';
import {
  ChatbotAnalyticsResponse,
  ChatHistoryMessage,
  ChatLogItem,
  ChatbotHealth,
  ChatbotIngestResult,
  ChatbotQueryResponse,
  ChatbotRuntimeConfig,
  KbDocItem,
  LoggedInStaff,
  SemanticCacheItem,
  WeaknessReport,
} from '../types';
import { Alert, AlertDescription, AlertTitle } from '@/components/ui/alert';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { ConfirmDialog } from '@/components/shared/ConfirmDialog';
import { SectionCard } from '@/components/shared/SectionCard';
import { StatCard, StatCardTone } from '@/components/shared/StatCard';
import { StatusBadge } from '@/components/shared/StatusBadge';
import { ErrorAlert, Spinner } from '@/components/shared/form';

interface ChatbotManagementProps {
  currentStaff: LoggedInStaff;
}

interface ChatTurn {
  id: string;
  role: 'user' | 'assistant';
  content: string;
  meta?: ChatbotQueryResponse;
  userFeedback?: 1 | -1 | null;
}

const SAMPLE_QUESTIONS = [
  'Lãi suất gửi tiết kiệm kỳ hạn 6 tháng hiện tại là bao nhiêu?',
  'Hạn mức chuyển tiền bắt buộc sinh trắc học theo Quyết định 2345 là bao nhiêu?',
  'Hướng dẫn kích hoạt Smart OTP và ký số biên lai PDF?',
  'Tôi muốn mở thẻ tín dụng Sen Hồng thì cần điều kiện KYC cấp mấy?',
];

export function ChatbotManagement({ currentStaff }: ChatbotManagementProps) {
  const [health, setHealth] = useState<ChatbotHealth | null>(null);
  const [healthLoading, setHealthLoading] = useState(false);
  const [ingesting, setIngesting] = useState(false);
  const [confirmForceOpen, setConfirmForceOpen] = useState(false);
  const [ingestResult, setIngestResult] = useState<ChatbotIngestResult | null>(null);
  const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; text: string } | null>(null);

  const [question, setQuestion] = useState('');
  const [testUserId, setTestUserId] = useState('');
  const [sessionId] = useState(() => `portal-${Date.now()}`);
  const [sending, setSending] = useState(false);
  const [turns, setTurns] = useState<ChatTurn[]>([]);
  const [weaknessReport, setWeaknessReport] = useState<WeaknessReport | null>(null);
  const [learningRunning, setLearningRunning] = useState(false);
  const [draftingKb, setDraftingKb] = useState(false);

  const [activeTab, setActiveTab] = useState<'test_kb' | 'analytics' | 'logs_cache'>('test_kb');
  const [analytics, setAnalytics] = useState<ChatbotAnalyticsResponse | null>(null);
  const [analyticsError, setAnalyticsError] = useState<string | null>(null);
  const [logs, setLogs] = useState<ChatLogItem[]>([]);
  const [logSearch, setLogSearch] = useState('');
  const [logFilter, setLogFilter] = useState<'ALL' | 'THUMBS_DOWN' | 'WEAK' | 'QUARANTINED'>('ALL');
  const [cacheItems, setCacheItems] = useState<SemanticCacheItem[]>([]);
  const [runtimeCfg, setRuntimeCfg] = useState<ChatbotRuntimeConfig | null>(null);
  const [kbDocs, setKbDocs] = useState<KbDocItem[]>([]);
  const [newDocName, setNewDocName] = useState('');
  const [newDocContent, setNewDocContent] = useState('');
  const [savingDoc, setSavingDoc] = useState(false);
  const [editingDocName, setEditingDocName] = useState<string | null>(null);
  const [loadingDocName, setLoadingDocName] = useState<string | null>(null);
  const [deleteDocTarget, setDeleteDocTarget] = useState<string | null>(null);

  const isManager = currentStaff.role === 'MANAGER' || currentStaff.role === 'ADMIN';

  const loadManagerData = useCallback(async () => {
    if (!isManager) return;
    const [w, a, cfg, docs, cache] = await Promise.all([
      ApiService.fetchChatbotWeaknesses(currentStaff),
      ApiService.fetchChatbotAnalytics(currentStaff, 14),
      ApiService.fetchRuntimeConfig(currentStaff),
      ApiService.fetchKbDocs(currentStaff),
      ApiService.fetchSemanticCache(currentStaff, 30),
    ]);
    if (w.report) setWeaknessReport(w.report as WeaknessReport);
    if (a.ok && a.data && a.data.totals) {
      setAnalytics(a.data as ChatbotAnalyticsResponse);
      setAnalyticsError(null);
    } else if (a.error) {
      setAnalyticsError(a.error);
    }
    if (cfg) setRuntimeCfg(cfg as ChatbotRuntimeConfig);
    setKbDocs(docs as KbDocItem[]);
    setCacheItems(cache as SemanticCacheItem[]);
  }, [currentStaff, isManager]);

  const loadLogs = useCallback(async () => {
    if (!isManager) return;
    const items = await ApiService.fetchChatbotLogs(currentStaff, {
      limit: 50,
      feedback: logFilter === 'THUMBS_DOWN' ? -1 : undefined,
      only_weak: logFilter === 'WEAK',
      only_quarantined: logFilter === 'QUARANTINED',
      search: logSearch.trim() || undefined,
    });
    setLogs(items as ChatLogItem[]);
  }, [currentStaff, isManager, logFilter, logSearch]);

  const loadHealth = useCallback(async () => {
    setHealthLoading(true);
    try {
      const res = await ApiService.fetchChatbotHealth(currentStaff);
      setHealth(res);
      await loadManagerData();
    } finally {
      setHealthLoading(false);
    }
  }, [currentStaff, loadManagerData]);

  useEffect(() => {
    void loadLogs();
  }, [loadLogs]);

  useEffect(() => {
    if (!isManager) return;
    if (activeTab === 'analytics') {
      void loadManagerData();
    } else if (activeTab === 'logs_cache') {
      void loadLogs();
      void loadManagerData();
    }
  }, [activeTab, isManager, loadLogs, loadManagerData]);

  useEffect(() => {
    void loadHealth();
  }, [loadHealth]);

  const handleExportMarkdown = () => {
    const today = new Date().toISOString().slice(0, 10);
    const lines: string[] = [
      `# Báo Cáo Phân Tích AI Chatbot RAG (${today})`,
      '',
      `- **Trạng thái duyệt**: ${weaknessReport?.status === 'APPROVED' ? `Đã duyệt (${weaknessReport.approved_by || 'Manager'})` : 'Chờ duyệt'}`,
      '',
      '## 1. Số liệu Request & Chất lượng',
      `- Tổng lượt chat (14 ngày): **${analytics?.totals.total_logs ?? 0}**`,
      `- Tỷ lệ hài lòng trên lượt có feedback: **${analytics?.totals.satisfaction_rate ?? 0}%** (👍 ${analytics?.totals.thumbs_up ?? 0} / 👎 ${analytics?.totals.thumbs_down ?? 0})`,
      `- Bot từ chối: **${analytics?.totals.refusal_count ?? 0}** | Khách hỏi lại: **${analytics?.totals.follow_up_count ?? 0}** (có thể giao nhau)`,
      `- Chặn Spam/Injection: **${(analytics?.totals.quarantined_count ?? 0) + (analytics?.totals.spam_count ?? 0)}**`,
      `- Cặp dữ liệu ML sẵn sàng: **${analytics?.totals.training_pairs_ready ?? 0}** | FAQ Cache: **${analytics?.totals.semantic_cache_count ?? 0}**`,
      '',
      '## 2. Phân bố 5 nhóm Lỗi Không Trả Lời Chính Xác',
      ...(analytics?.failure_breakdown.length
        ? analytics.failure_breakdown.map((f) => `- \`${f.category}\`: **${f.count}** lượt`)
        : ['- Chưa có dữ liệu lỗi.']),
      '',
      '## 3. Câu hỏi chưa trả lời được gần đây',
      ...(analytics?.unanswered_samples?.length
        ? analytics.unanswered_samples.map((u) => `- [${u.failure_category}] ${u.question}`)
        : ['- Không có câu hỏi chưa trả lời.']),
      '',
      weaknessReport?.summary_markdown || '## 4. Cụm điểm yếu\nChưa có báo cáo gom cụm.',
    ];
    const blob = new Blob([lines.join('\n')], { type: 'text/markdown;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `senhong-rag-report-${today}.md`;
    a.click();
    URL.revokeObjectURL(url);
  };

  const handleExportLogsCsv = () => {
    if (logs.length === 0) {
      setFeedback({ type: 'error', text: 'Chưa có log phù hợp để xuất.' });
      return;
    }

    const escapeCsv = (value: unknown) => {
      const text = String(value ?? '');
      return `"${text.replace(/"/g, '""').replace(/\\r?\\n/g, ' ')}"`;
    };
    const headers = ['id', 'created_at', 'question', 'answer', 'feedback', 'failure_category', 'latency_ms', 'is_refusal', 'is_follow_up', 'is_quarantined'];
    const rows = logs.map((item) => [
      item.id,
      item.created_at,
      item.question_clean,
      item.answer,
      item.feedback,
      item.failure_category,
      item.latency_ms,
      item.is_refusal,
      item.is_follow_up,
      item.is_quarantined,
    ]);
    const csv = [headers, ...rows].map((row) => row.map(escapeCsv).join(',')).join('\\n');
    const blob = new Blob([`\\ufeff${csv}`], { type: 'text/csv;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = `senhong-chatbot-logs-${new Date().toISOString().slice(0, 10)}.csv`;
    link.click();
    URL.revokeObjectURL(url);
    setFeedback({ type: 'success', text: `Đã xuất ${logs.length} log đã ẩn danh ra CSV.` });
  };

  const handleIngest = async (force: boolean) => {
    if (!isManager) return;
    setIngesting(true);
    setFeedback(null);
    try {
      const res = await ApiService.triggerChatbotIngest(currentStaff, force);
      if (res.success && res.data) {
        setIngestResult(res.data);
        setFeedback({
          type: 'success',
          text: `Đã nạp tri thức KB (${force ? 'Full Re-ingest' : 'Incremental'}): ${res.data.documents_indexed} tài liệu, ${res.data.chunks_created} vector chunks.`,
        });
        void loadHealth();
      } else {
        setFeedback({ type: 'error', text: res.message || 'Nạp tri thức RAG thất bại' });
      }
    } finally {
      setIngesting(false);
    }
  };

  const submitQuestion = async (rawQuestion: string) => {
    const clean = rawQuestion.trim();
    if (!clean || sending) return;

    setFeedback(null);
    const history: ChatHistoryMessage[] = turns.slice(-20).map((t) => ({
      role: t.role,
      content: t.content,
    }));

    const userTurn: ChatTurn = {
      id: `u-${Date.now()}`,
      role: 'user',
      content: clean,
    };
    setTurns((prev) => [...prev, userTurn]);
    setQuestion('');
    setSending(true);

    try {
      const res = await ApiService.sendChatbotQuery(currentStaff, {
        question: clean,
        history,
        user_id: testUserId.trim() || undefined,
        session_id: sessionId,
        client_context: { platform: 'web-teller-portal', role: currentStaff.role },
      });
      if (res.success && res.data) {
        const botTurn: ChatTurn = {
          id: `a-${Date.now()}`,
          role: 'assistant',
          content: res.data.answer,
          meta: res.data,
        };
        setTurns((prev) => [...prev, botTurn]);
      } else {
        setFeedback({ type: 'error', text: res.message || 'Chatbot không phản hồi' });
      }
    } finally {
      setSending(false);
    }
  };

  const handleFormSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    void submitQuestion(question);
  };

  return (
    <SectionCard
      title="Trợ Lý Tài Chính AI & Kho Tri Thức RAG (chatbot-service)"
      description="Kiểm thử đối thoại trợ lý AI CSKH (PostgreSQL pgvector + Deep Thinking) và vận hành nạp lại tài liệu KB"
      icon={<Bot />}
      actions={
        <>
          <Button
            type="button"
            variant="outline"
            size="sm"
            onClick={loadHealth}
            disabled={healthLoading}
          >
            <RefreshCw className={healthLoading ? 'animate-spin' : ''} />
            Kiểm tra RAG Health
          </Button>
          {isManager ? (
            <>
              <Button
                type="button"
                variant="outline"
                size="sm"
                onClick={() => handleIngest(false)}
                disabled={ingesting}
              >
                <Database />
                {ingesting ? 'Đang nạp...' : 'Nạp tăng dần KB'}
              </Button>
              <Button
                type="button"
                size="sm"
                onClick={() => setConfirmForceOpen(true)}
                disabled={ingesting}
              >
                <Sparkles />
                Nạp lại toàn bộ KB
              </Button>
            </>
          ) : null}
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

      {!isManager ? (
        <Alert>
          <ShieldAlert className="size-4" />
          <AlertTitle>Quyền Giao dịch viên (chỉ kiểm thử)</AlertTitle>
          <AlertDescription className="text-xs">
            Tài khoản TELLER có thể kiểm tra sức khỏe RAG và thử nghiệm AI Chatbot. Thao tác nạp lại Vector KB (<code>/api/v1/chat/admin/ingest</code>) yêu cầu quyền MANAGER hoặc ADMIN.
          </AlertDescription>
        </Alert>
      ) : null}

      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
        <StatCardTone
          label="Dịch vụ AI Chatbot"
          value={health ? health.status : healthLoading ? 'Đang kiểm...' : 'OFFLINE'}
          tone={health?.status === 'UP' ? 'positive' : 'negative'}
          hint={health?.vector_db_ready ? 'pgvector Sẵn sàng' : 'Chưa có vector'}
          icon={<Bot />}
        />
        <StatCard
          label="Vector Chunks (pgvector)"
          value={health ? health.total_vectors.toLocaleString('vi-VN') : '—'}
          hint="Tổng số đoạn tri thức đã lập chỉ mục"
          icon={<Database />}
        />
        <StatCard
          label="Embedding Model"
          value={health?.embedding_model ? health.embedding_model.split('/').pop() : '—'}
          hint={health?.embedding_model || 'Chưa kết nối'}
        />
        <StatCardTone
          label="Cấu hình LLM Key"
          value={health ? (health.llm_configured ? `Sẵn sàng (${health.configured_keys_count ?? 1})` : 'CHƯA CẤU HÌNH') : '—'}
          tone={health?.llm_configured ? 'positive' : 'warning'}
        />
      </div>

      {ingestResult ? (
        <div className="flex flex-wrap items-center justify-between gap-2 rounded-lg border bg-muted/20 p-3 text-xs">
          <div className="flex items-center gap-2 font-medium">
            <Database className="size-4 text-primary" />
            <span>
              Kết quả nạp KB gần nhất: <strong>{ingestResult.status}</strong> — {ingestResult.documents_indexed} tài liệu / {ingestResult.chunks_created} chunks
            </span>
          </div>
          <Button type="button" variant="ghost" size="xs" onClick={() => setIngestResult(null)}>
            Ẩn
          </Button>
        </div>
      ) : null}

      {/* Khung kiểm thử hội thoại AI Chatbot */}
      {isManager ? (
        <div className="flex flex-wrap gap-2 border-b pb-3">
          <Button
            type="button"
            size="sm"
            variant={activeTab === 'test_kb' ? 'default' : 'outline'}
            onClick={() => setActiveTab('test_kb')}
          >
            <Bot className="mr-1.5 size-3.5" />
            Kiểm thử &amp; Tài liệu KB
          </Button>
          <Button
            type="button"
            size="sm"
            variant={activeTab === 'analytics' ? 'default' : 'outline'}
            onClick={() => setActiveTab('analytics')}
          >
            <BarChart3 className="mr-1.5 size-3.5" />
            Biểu đồ &amp; Phân tích RAG
          </Button>
          <Button
            type="button"
            size="sm"
            variant={activeTab === 'logs_cache' ? 'default' : 'outline'}
            onClick={() => setActiveTab('logs_cache')}
          >
            <Search className="mr-1.5 size-3.5" />
            Tra cứu Log &amp; Cache ({cacheItems.length})
          </Button>
        </div>
      ) : null}

      {(!isManager || activeTab === 'test_kb') ? (
        <>
          <div className="flex flex-col gap-3 rounded-lg border p-4">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div className="font-semibold text-sm">Bảng kiểm thử hội thoại AI Chatbot RAG</div>
          <div className="flex items-center gap-2">
            <Input
              value={testUserId}
              onChange={(e) => setTestUserId(e.target.value)}
              placeholder="Giả lập User ID khách hàng (tùy chọn)"
              className="h-8 w-[240px] font-mono text-xs"
              aria-label="Giả lập User ID khách hàng"
            />
            {turns.length > 0 ? (
              <Button type="button" variant="outline" size="xs" onClick={() => setTurns([])}>
                <Trash2 />
                Xóa hội thoại
              </Button>
            ) : null}
          </div>
        </div>

        <div className="flex flex-wrap gap-1.5">
          {SAMPLE_QUESTIONS.map((sample) => (
            <Button
              key={sample}
              type="button"
              variant="outline"
              size="xs"
              disabled={sending}
              onClick={() => submitQuestion(sample)}
              className="text-left"
            >
              {sample}
            </Button>
          ))}
        </div>

        <div className="flex min-h-[260px] max-h-[460px] flex-col gap-3 overflow-y-auto rounded-lg border bg-muted/20 p-3">
          {turns.length === 0 ? (
            <div className="m-auto flex flex-col items-center gap-1.5 py-8 text-center text-muted-foreground text-xs">
              <Bot className="size-7 opacity-60" />
              <span>Nhập câu hỏi hoặc chọn câu gợi ý để kiểm thử luồng Hybrid Search &amp; Grounded LLM.</span>
            </div>
          ) : (
            turns.map((turn) => (
              <div
                key={turn.id}
                className={
                  turn.role === 'user'
                    ? 'ml-auto max-w-[85%] rounded-lg border bg-primary px-3.5 py-2.5 text-primary-foreground text-sm'
                    : 'mr-auto flex w-full max-w-[92%] flex-col gap-2 rounded-lg border bg-background p-3.5 text-sm'
                }
              >
                <div className="whitespace-pre-wrap leading-relaxed">{turn.content}</div>

                {turn.role === 'assistant' && turn.meta ? (
                  <div className="flex flex-col gap-2 border-t pt-2 text-xs">
                    <div className="flex flex-wrap items-center gap-2 text-muted-foreground">
                      <StatusBadge
                        tone="neutral"
                        label={`Latency: ${Math.round(turn.meta.latency_ms)} ms`}
                      />
                      {typeof turn.meta.confidence_score === 'number' ? (
                        <StatusBadge
                          tone={turn.meta.confidence_score >= 0.8 ? 'success' : 'warning'}
                          label={`Độ tin cậy: ${Math.round(turn.meta.confidence_score * 100)}%`}
                        />
                      ) : null}
                      {turn.meta.suggested_action ? (
                        <Badge variant="secondary" className="font-mono text-[11px]">
                          {turn.meta.suggested_action.label} &rarr; {turn.meta.suggested_action.route}
                        </Badge>
                      ) : null}
                    </div>

                    {turn.meta.grounding_warnings && turn.meta.grounding_warnings.length > 0 ? (
                      <div className="flex items-start gap-1.5 rounded border border-amber-500/30 bg-amber-500/10 p-2 text-amber-700 dark:text-amber-300">
                        <AlertTriangle className="mt-0.5 size-3.5 shrink-0" />
                        <div>
                          Cảnh báo kiểm chứng dữ liệu: {turn.meta.grounding_warnings.join('; ')}
                        </div>
                      </div>
                    ) : null}

                    {turn.meta.sources && turn.meta.sources.length > 0 ? (
                      <div className="flex flex-wrap items-center gap-1">
                        <span className="text-muted-foreground">Nguồn KB:</span>
                        {turn.meta.sources.map((src) => (
                          <Badge
                            key={src}
                            variant="outline"
                            className="cursor-pointer font-mono text-[10px] hover:bg-muted"
                            onClick={() => {
                              if (turn.meta?.interaction_id) {
                                void ApiService.sendChatbotFeedback(currentStaff, {
                                  interaction_id: turn.meta.interaction_id,
                                  clicked_source: src,
                                });
                              }
                            }}
                          >
                            {src}
                          </Badge>
                        ))}
                      </div>
                    ) : null}

                    {turn.meta.interaction_id ? (
                      <div className="flex items-center gap-2 pt-1">
                        <span className="text-muted-foreground">Đánh giá câu trả lời:</span>
                        <Button
                          type="button"
                          size="xs"
                          variant={turn.userFeedback === 1 ? 'default' : 'outline'}
                          onClick={async () => {
                            if (!turn.meta?.interaction_id) return;
                            const ok = await ApiService.sendChatbotFeedback(currentStaff, {
                              interaction_id: turn.meta.interaction_id,
                              feedback: 1,
                            });
                            if (ok) {
                              setTurns((prev) =>
                                prev.map((t) => (t.id === turn.id ? { ...t, userFeedback: 1 } : t))
                              );
                            }
                          }}
                        >
                          <ThumbsUp className="mr-1 size-3" /> Hữu ích
                        </Button>
                        <Button
                          type="button"
                          size="xs"
                          variant={turn.userFeedback === -1 ? 'destructive' : 'outline'}
                          onClick={async () => {
                            if (!turn.meta?.interaction_id) return;
                            const ok = await ApiService.sendChatbotFeedback(currentStaff, {
                              interaction_id: turn.meta.interaction_id,
                              feedback: -1,
                            });
                            if (ok) {
                              setTurns((prev) =>
                                prev.map((t) => (t.id === turn.id ? { ...t, userFeedback: -1 } : t))
                              );
                            }
                          }}
                        >
                          <ThumbsDown className="mr-1 size-3" /> Chưa đạt
                        </Button>
                      </div>
                    ) : null}

                    {turn.meta.reasoning_steps && turn.meta.reasoning_steps.length > 0 ? (
                      <details className="rounded border bg-muted/30 p-2">
                        <summary className="cursor-pointer font-medium text-muted-foreground">
                          Chuỗi suy luận AI ({turn.meta.reasoning_steps.length} bước
                          {typeof turn.meta.thinking_duration_ms === 'number'
                            ? ` • ${Math.round(turn.meta.thinking_duration_ms)} ms`
                            : ''}
                          )
                        </summary>
                        <ul className="mt-1.5 list-disc space-y-1 pl-4 text-muted-foreground">
                          {turn.meta.reasoning_steps.map((step, idx) => (
                            <li key={idx}>{step}</li>
                          ))}
                        </ul>
                      </details>
                    ) : null}

                    {turn.meta.quick_replies && turn.meta.quick_replies.length > 0 ? (
                      <div className="flex flex-wrap gap-1.5">
                        {turn.meta.quick_replies.map((qr) => (
                          <Button
                            key={qr}
                            type="button"
                            variant="outline"
                            size="xs"
                            disabled={sending}
                            onClick={() => submitQuestion(qr)}
                          >
                            {qr}
                          </Button>
                        ))}
                      </div>
                    ) : null}
                  </div>
                ) : null}
              </div>
            ))
          )}
          {sending ? (
            <div className="mr-auto flex items-center gap-2 rounded-lg border bg-background px-3 py-2 text-xs text-muted-foreground">
              <Spinner />
              <span>AI đang truy vấn pgvector &amp; tổng hợp câu trả lời...</span>
            </div>
          ) : null}
        </div>

        <form onSubmit={handleFormSubmit} className="flex gap-2">
          <div className="flex-1">
            <Input
              id="chatbot-question"
              aria-label="Câu hỏi kiểm thử AI Chatbot"
              value={question}
              onChange={(e) => setQuestion(e.target.value)}
              placeholder="Nhập câu hỏi kiểm thử Trợ lý AI Sen Hồng..."
              disabled={sending}
            />
          </div>
          <Button type="submit" disabled={sending || !question.trim()}>
            <Send />
            Gửi
          </Button>
        </form>
      </div>

          {isManager ? (
            <SectionCard
              title={`Bổ sung & Quản lý Tài liệu KB (${kbDocs.length} file .md)`}
              description="Thêm tài liệu mới trực tiếp khi báo cáo điểm yếu phát hiện chủ đề bị thiếu, rồi nạp tăng dần vào pgvector."
            >
              <div className="grid gap-4 lg:grid-cols-2">
                <div className="space-y-2">
                  <div className="flex items-center justify-between gap-2">
                    <div className="text-xs font-medium text-muted-foreground">
                      {editingDocName ? `Đang chỉnh sửa: ${editingDocName}` : 'Tạo / Cập nhật tài liệu Markdown'}
                    </div>
                    {editingDocName ? (
                      <Button
                        type="button"
                        variant="ghost"
                        size="xs"
                        onClick={() => {
                          setEditingDocName(null);
                          setNewDocName('');
                          setNewDocContent('');
                        }}
                      >
                        Hủy sửa
                      </Button>
                    ) : null}
                  </div>
                  <Input
                    placeholder="Tên file (vd: 57_hoan_tien_quoc_te.md)"
                    value={newDocName}
                    onChange={(e) => setNewDocName(e.target.value)}
                    disabled={Boolean(editingDocName)}
                  />
                  <textarea
                    className="min-h-[140px] w-full rounded-md border bg-background px-3 py-2 text-xs focus:outline-none focus:ring-2 focus:ring-ring"
                    placeholder="# Tiêu đề tài liệu&#10;&#10;Nội dung chính sách, biểu phí, điều kiện áp dụng..."
                    value={newDocContent}
                    onChange={(e) => setNewDocContent(e.target.value)}
                  />
                  {newDocContent.trim().length > 0 && newDocContent.trim().length < 20 ? (
                    <div className="text-[11px] text-amber-600 dark:text-amber-400">
                      Nội dung cần tối thiểu 20 ký tự ({newDocContent.trim().length}/20).
                    </div>
                  ) : null}
                  <Button
                    type="button"
                    size="sm"
                    disabled={savingDoc || !newDocName.trim() || newDocContent.trim().length < 20}
                    onClick={async () => {
                      setSavingDoc(true);
                      try {
                        const res = await ApiService.upsertKbDoc(currentStaff, {
                          filename: newDocName.trim(),
                          content: newDocContent,
                          auto_ingest: true,
                        });
                        if (res.success) {
                          setFeedback({
                            type: 'success',
                            text: `Đã ${editingDocName ? 'cập nhật' : 'lưu'} ${res.data?.filename} và tự động nạp vào pgvector.`,
                          });
                          setEditingDocName(null);
                          setNewDocName('');
                          setNewDocContent('');
                          await Promise.all([loadHealth(), loadManagerData()]);
                        } else {
                          setFeedback({ type: 'error', text: res.message || 'Lưu tài liệu thất bại' });
                        }
                      } finally {
                        setSavingDoc(false);
                      }
                    }}
                  >
                    <FilePlus2 className="mr-1.5 size-3.5" />
                    {savingDoc
                      ? 'Đang lưu & nạp KB...'
                      : editingDocName
                        ? 'Cập nhật tài liệu & Nạp lại KB'
                        : 'Lưu tài liệu & Nạp tăng dần KB'}
                  </Button>
                </div>

                <div className="space-y-2">
                  <div className="text-xs font-medium text-muted-foreground">Danh sách tài liệu hiện có trong data/</div>
                  <div className="max-h-[220px] space-y-1 overflow-y-auto rounded-md border bg-muted/20 p-2 text-xs">
                    {kbDocs.length === 0 ? (
                      <div className="p-2 text-muted-foreground">Chưa tải được danh sách file.</div>
                    ) : (
                      kbDocs.map((doc) => (
                        <div key={doc.filename} className="flex items-center justify-between gap-2 rounded px-2 py-1 hover:bg-muted/40">
                          <span className="flex min-w-0 items-center gap-1.5 truncate font-mono">
                            <FileText className="size-3.5 shrink-0 text-muted-foreground" />
                            <span className="truncate">{doc.filename}</span>
                          </span>
                          <div className="flex shrink-0 items-center gap-1.5">
                            <span className="text-muted-foreground tabular-nums">{(doc.size_bytes / 1024).toFixed(1)} KB</span>
                            <Button
                              type="button"
                              variant="outline"
                              size="xs"
                              disabled={loadingDocName === doc.filename}
                              onClick={async () => {
                                setLoadingDocName(doc.filename);
                                try {
                                  const res = await ApiService.fetchKbDocContent(currentStaff, doc.filename);
                                  if (res.success && typeof res.content === 'string') {
                                    setEditingDocName(doc.filename);
                                    setNewDocName(doc.filename);
                                    setNewDocContent(res.content);
                                  } else {
                                    setFeedback({ type: 'error', text: res.message || `Không đọc được ${doc.filename}` });
                                  }
                                } finally {
                                  setLoadingDocName(null);
                                }
                              }}
                            >
                              {loadingDocName === doc.filename ? '...' : 'Sửa'}
                            </Button>
                            <Button
                              type="button"
                              variant="destructive"
                              size="xs"
                              onClick={() => setDeleteDocTarget(doc.filename)}
                            >
                              Xóa
                            </Button>
                          </div>
                        </div>
                      ))
                    )}
                  </div>
                </div>
              </div>
            </SectionCard>
          ) : null}
        </>
      ) : null}

      {isManager && activeTab === 'analytics' ? (
        <div className="space-y-4">
          {analyticsError ? (
            <ErrorAlert>
              Không kết nối được API phân tích BE AI ({analyticsError}). Hãy đảm bảo đã rebuild/restart container{' '}
              <code>chatbot-service</code> và <code>api-gateway</code>.
            </ErrorAlert>
          ) : null}
          <div className="grid gap-3 md:grid-cols-2 lg:grid-cols-4">
            <StatCardTone
              label="Tổng lượt chat (14 ngày)"
              value={analytics ? analytics.totals.total_logs.toLocaleString('vi-VN') : '0'}
              tone="default"
              hint={`Latency TB: ${analytics?.totals.avg_latency_ms ?? 0} ms`}
            />
            <StatCardTone
              label="Tỷ lệ hài lòng trên feedback"
              value={`${analytics?.totals.satisfaction_rate ?? 0}%`}
              tone={(analytics?.totals.satisfaction_rate ?? 0) >= 75 ? 'positive' : 'warning'}
              hint={`👍 ${analytics?.totals.thumbs_up ?? 0} / 👎 ${analytics?.totals.thumbs_down ?? 0}`}
            />
            <StatCardTone
              label="Từ chối & Hỏi lại"
              value={analytics ? `${analytics.totals.refusal_count + analytics.totals.follow_up_count}` : '0'}
              tone="warning"
              hint={`Từ chối: ${analytics?.totals.refusal_count ?? 0} • Hỏi lại: ${analytics?.totals.follow_up_count ?? 0} • có thể giao nhau`}
            />
            <StatCardTone
              label="Cặp dữ liệu ML & Cache"
              value={analytics ? analytics.totals.training_pairs_ready.toLocaleString('vi-VN') : '0'}
              tone="positive"
              hint={`FAQ Cache: ${analytics?.totals.semantic_cache_count ?? 0} • Chặn: ${analytics?.totals.quarantined_count ?? 0}`}
            />
          </div>

          <div className="grid gap-4 lg:grid-cols-2">
            <SectionCard title="Biểu đồ Xu hướng Tương tác & Phản hồi (14 ngày)" description="Theo dõi tổng lượt hỏi, 👍, 👎 và số ca bot từ chối theo ngày.">
              <div className="h-[260px] w-full">
                {analytics && analytics.daily_series.length > 0 ? (
                  <ResponsiveContainer width="100%" height="100%">
                    <AreaChart data={analytics.daily_series} margin={{ top: 8, right: 12, left: -16, bottom: 0 }}>
                      <CartesianGrid strokeDasharray="3 3" opacity={0.25} />
                      <XAxis dataKey="date" tick={{ fontSize: 11 }} />
                      <YAxis tick={{ fontSize: 11 }} />
                      <Tooltip />
                      <Legend wrapperStyle={{ fontSize: 11 }} />
                      <Area type="monotone" dataKey="total" name="Tổng lượt" stroke="#6366f1" fill="#6366f1" fillOpacity={0.15} />
                      <Area type="monotone" dataKey="thumbs_up" name="Hữu ích (👍)" stroke="#10b981" fill="#10b981" fillOpacity={0.2} />
                      <Area type="monotone" dataKey="thumbs_down" name="Chưa đạt (👎)" stroke="#ef4444" fill="#ef4444" fillOpacity={0.2} />
                      <Area type="monotone" dataKey="refusal_count" name="Từ chối" stroke="#f59e0b" fill="#f59e0b" fillOpacity={0.15} />
                    </AreaChart>
                  </ResponsiveContainer>
                ) : (
                  <div className="flex h-full items-center justify-center text-xs text-muted-foreground">
                    Chưa có dữ liệu chuỗi ngày. Hãy nhấn &ldquo;Sinh 450 mẫu (Offline)&rdquo; để khởi tạo biểu đồ.
                  </div>
                )}
              </div>
            </SectionCard>

            <SectionCard title="Phân bố 5 nhóm Lỗi Không Trả Lời Chính Xác" description="Phân loại tự động để biết cần sửa tài liệu (MISSING_DOC) hay chỉnh retrieval.">
              <div className="h-[260px] w-full">
                {analytics && analytics.failure_breakdown.length > 0 ? (
                  <ResponsiveContainer width="100%" height="100%">
                    <BarChart data={analytics.failure_breakdown} layout="vertical" margin={{ top: 8, right: 16, left: 20, bottom: 0 }}>
                      <CartesianGrid strokeDasharray="3 3" opacity={0.25} />
                      <XAxis type="number" tick={{ fontSize: 11 }} />
                      <YAxis type="category" dataKey="category" width={150} tick={{ fontSize: 10 }} />
                      <Tooltip />
                      <Bar dataKey="count" name="Số lượt" fill="#f59e0b" radius={[0, 4, 4, 0]} />
                    </BarChart>
                  </ResponsiveContainer>
                ) : (
                  <div className="flex h-full items-center justify-center text-xs text-muted-foreground">
                    Chưa có dữ liệu phân loại lỗi.
                  </div>
                )}
              </div>
            </SectionCard>
          </div>

          <div className="grid gap-4 lg:grid-cols-2">
            <SectionCard title="Tỷ lệ Trạng thái Request AI" description="Phân tách request trả lời đạt, bot từ chối, khách hỏi lại và chặn bảo mật.">
              <div className="h-[240px] w-full">
                {analytics && analytics.request_breakdown && analytics.request_breakdown.some((r) => r.value > 0) ? (
                  <ResponsiveContainer width="100%" height="100%">
                    <PieChart>
                      <Pie
                        data={analytics.request_breakdown}
                        dataKey="value"
                        nameKey="name"
                        cx="50%"
                        cy="50%"
                        innerRadius={52}
                        outerRadius={82}
                        paddingAngle={3}
                      >
                        {analytics.request_breakdown.map((entry, idx) => (
                          <Cell key={idx} fill={entry.color} />
                        ))}
                      </Pie>
                      <Tooltip />
                      <Legend wrapperStyle={{ fontSize: 11 }} />
                    </PieChart>
                  </ResponsiveContainer>
                ) : (
                  <div className="flex h-full items-center justify-center text-xs text-muted-foreground">
                    Chưa có dữ liệu request để vẽ biểu đồ tỷ lệ.
                  </div>
                )}
              </div>
            </SectionCard>

            <SectionCard title="Câu hỏi chưa trả lời được / Cần bổ sung tri thức" description="Danh sách câu hỏi bị từ chối hoặc phản hồi 👎 gần nhất.">
              <div className="max-h-[240px] space-y-2 overflow-y-auto text-xs">
                {analytics?.unanswered_samples && analytics.unanswered_samples.length > 0 ? (
                  analytics.unanswered_samples.map((u) => (
                    <div key={u.id} className="flex items-start justify-between gap-2 rounded border bg-muted/15 p-2">
                      <span className="font-medium text-foreground">{u.question}</span>
                      <Badge variant="outline" className="shrink-0 font-mono text-[10px]">
                        {u.failure_category}
                      </Badge>
                    </div>
                  ))
                ) : (
                  <div className="flex h-[200px] items-center justify-center text-muted-foreground">
                    Chưa ghi nhận câu hỏi nào chưa trả lời được.
                  </div>
                )}
              </div>
            </SectionCard>
          </div>

          <SectionCard
            title="Phân tích Điểm yếu RAG & Tự cải thiện Hằng ngày / Hằng tuần"
            description="Gom cụm câu hỏi bị 👎, bot từ chối hoặc khách hỏi lại; tự động thăng hạng FAQ/Cache an toàn."
            actions={
              <div className="flex flex-wrap gap-2">
                <Button
                  type="button"
                  size="sm"
                  variant="outline"
                  disabled={learningRunning}
                  onClick={async () => {
                    setLearningRunning(true);
                    try {
                      const res = await ApiService.triggerSeedSynthetic(currentStaff, 450, 'offline');
                      if (res.success && res.data) {
                        setFeedback({
                          type: 'success',
                          text: `Đã sinh ${res.data.inserted_count} lượt dữ liệu mẫu có nhãn & phân loại lỗi.`,
                        });
                        await loadManagerData();
                        await loadLogs();
                      } else {
                        setFeedback({ type: 'error', text: res.message || 'Không thể sinh dữ liệu mẫu' });
                      }
                    } finally {
                      setLearningRunning(false);
                    }
                  }}
                >
                  <Database className="mr-1.5 size-3.5" />
                  Sinh 450 mẫu (Offline)
                </Button>
                <Button
                  type="button"
                  size="sm"
                  variant="outline"
                  disabled={learningRunning}
                  onClick={async () => {
                    setLearningRunning(true);
                    try {
                      const res = await ApiService.triggerSeedSynthetic(currentStaff, 20, 'live');
                      if (res.success && res.data) {
                        setFeedback({
                          type: 'success',
                          text: `Đã chạy AI thật cho ${res.data.inserted_count} câu hỏi probe phân loại lỗi.`,
                        });
                        await loadManagerData();
                        await loadLogs();
                      } else {
                        setFeedback({ type: 'error', text: res.message || 'Chạy probe live thất bại' });
                      }
                    } finally {
                      setLearningRunning(false);
                    }
                  }}
                >
                  <Bot className="mr-1.5 size-3.5" />
                  Sinh 20 câu AI thật (Live)
                </Button>
                <Button
                  type="button"
                  size="sm"
                  variant="outline"
                  disabled={learningRunning}
                  onClick={async () => {
                    setLearningRunning(true);
                    try {
                      const res = await ApiService.triggerDailyLearn(currentStaff);
                      if (res.success && res.data) {
                        setFeedback({
                          type: 'success',
                          text: `Daily Learn hoàn tất: +${res.data.daily_probes_generated ?? 0} probe phân loại lỗi, +${res.data.promoted_faq_count} FAQ cache, ${res.data.updated_memories_count} user memories, ${res.data.weakness_clusters_count} cụm điểm yếu.`,
                        });
                        await loadManagerData();
                        await loadLogs();
                      } else {
                        setFeedback({ type: 'error', text: res.message || 'Không thể chạy Daily Learn' });
                      }
                    } finally {
                      setLearningRunning(false);
                    }
                  }}
                >
                  <Sparkles className="mr-1.5 size-3.5" />
                  {learningRunning ? 'Đang xử lý...' : 'Chạy Daily Learn'}
                </Button>
                <Button
                  type="button"
                  size="sm"
                  variant="outline"
                  disabled={learningRunning}
                  onClick={async () => {
                    setLearningRunning(true);
                    try {
                      const res = await ApiService.triggerAutoTrain(currentStaff);
                      if (res.success && res.data) {
                        setFeedback({
                          type: 'success',
                          text: `Tự động Training xong: +${res.data.daily?.promoted_faq_count ?? 0} FAQ cache, ${res.data.weekly?.pairs_count ?? 0} cặp ML (${res.data.weekly?.status}).`,
                        });
                        await loadManagerData();
                        await loadLogs();
                      } else {
                        setFeedback({ type: 'error', text: res.message || 'Tự động training thất bại' });
                      }
                    } finally {
                      setLearningRunning(false);
                    }
                  }}
                >
                  <Sparkles className="mr-1.5 size-3.5" />
                  Tự động Training AI
                </Button>
                <Button
                  type="button"
                  size="sm"
                  variant="outline"
                  disabled={draftingKb}
                  onClick={async () => {
                    setDraftingKb(true);
                    try {
                      const res = await ApiService.draftChatbotKbFromWeaknesses(currentStaff, 8);
                      if (res.success && res.data?.content) {
                        setNewDocName(res.data.filename || '57_faq_bo_sung_tu_nhat_ky.md');
                        setNewDocContent(res.data.content);
                        setEditingDocName(null);
                        setActiveTab('test_kb');
                        setFeedback({
                          type: 'success',
                          text: `AI đã tạo bản nháp từ ${res.data.candidate_count ?? 0} log lỗi; đã loại ${res.data.excluded_count ?? 0} log ngoài phạm vi hoặc không an toàn. Hãy kiểm tra trước khi lưu.`,
                        });
                      } else if (res.success) {
                        setFeedback({ type: 'error', text: 'Chưa có log lỗi nghiệp vụ đủ điều kiện để tạo bản nháp.' });
                      } else {
                        setFeedback({ type: 'error', text: res.message || 'AI tạo bản nháp KB thất bại' });
                      }
                    } finally {
                      setDraftingKb(false);
                    }
                  }}
                >
                  <Sparkles className="mr-1.5 size-3.5" />
                  {draftingKb ? 'AI đang tạo nháp...' : 'AI tạo bản sửa từ log'}
                </Button>
                <Button type="button" size="sm" variant="outline" onClick={handleExportMarkdown}>
                  <Download className="mr-1.5 size-3.5" />
                  Xuất Markdown
                </Button>
              </div>
            }
          >
            {weaknessReport && weaknessReport.clusters.length > 0 ? (
              <div className="space-y-2 text-xs">
                <div className="flex flex-wrap items-center justify-between gap-2 text-muted-foreground">
                  <div className="flex items-center gap-2">
                    <span>
                      Báo cáo ngày {weaknessReport.report_date} ({weaknessReport.clusters.length} cụm cần bổ sung tài liệu)
                    </span>
                    <StatusBadge
                      tone={weaknessReport.status === 'APPROVED' ? 'success' : 'warning'}
                      label={
                        weaknessReport.status === 'APPROVED'
                          ? `Đã duyệt (${weaknessReport.approved_by || 'Manager'})`
                          : 'Chờ duyệt'
                      }
                    />
                  </div>
                  {weaknessReport.status !== 'APPROVED' ? (
                    <Button
                      type="button"
                      size="xs"
                      onClick={async () => {
                        const res = await ApiService.approveWeaknessReport(currentStaff, weaknessReport.id);
                        if (res.success) {
                          setFeedback({ type: 'success', text: 'Đã duyệt báo cáo điểm yếu RAG.' });
                          await loadManagerData();
                        }
                      }}
                    >
                      <CheckCircle2 className="mr-1 size-3" />
                      Duyệt báo cáo
                    </Button>
                  ) : null}
                </div>
                <div className="grid gap-2 md:grid-cols-2">
                  {weaknessReport.clusters.slice(0, 8).map((c) => (
                    <div key={c.cluster_id} className="rounded-lg border bg-muted/20 p-3">
                      <div className="flex items-center justify-between gap-2">
                        <div className="font-medium text-foreground">
                          #{c.cluster_id + 1}: {c.topic_sample} ({c.count} lượt)
                        </div>
                        {c.primary_category ? (
                          <Badge variant="outline" className="font-mono text-[10px]">
                            {c.primary_category}
                          </Badge>
                        ) : null}
                      </div>
                      <div className="mt-1 text-muted-foreground">
                        👎 {c.negative_feedback_count} • Từ chối: {c.refusal_count} • Hỏi lại: {c.follow_up_count}
                      </div>
                      <div className="mt-1.5 text-amber-700 dark:text-amber-300">{c.recommendation}</div>
                    </div>
                  ))}
                </div>
              </div>
            ) : (
              <div className="text-xs text-muted-foreground">
                Chưa có cụm câu hỏi yếu nào được ghi nhận. Nhấn &ldquo;Chạy Daily Learn&rdquo; để tổng hợp từ log tương tác.
              </div>
            )}
          </SectionCard>
        </div>
      ) : null}

      {isManager && activeTab === 'logs_cache' ? (
        <div className="space-y-4">
          <SectionCard
            title="Tra cứu Log Hội thoại (Đã ẩn danh PII)"
            description="Tìm kiếm và lọc các câu hỏi bị 👎, từ chối hoặc bị chặn Prompt Injection."
            actions={
              <div className="flex flex-wrap items-center gap-2">
                <Input
                  className="h-8 w-52 text-xs"
                  placeholder="Tìm nội dung câu hỏi/trả lời..."
                  value={logSearch}
                  onChange={(e) => setLogSearch(e.target.value)}
                />
                <select
                  className="h-8 rounded-md border bg-background px-2 text-xs"
                  value={logFilter}
                  onChange={(e) => setLogFilter(e.target.value as typeof logFilter)}
                >
                  <option value="ALL">Tất cả log</option>
                  <option value="THUMBS_DOWN">Chỉ bị 👎</option>
                  <option value="WEAK">Từ chối / Hỏi lại / 👎</option>
                  <option value="QUARANTINED">Bị chặn Injection</option>
                </select>
                <Button type="button" size="sm" variant="outline" onClick={() => void loadLogs()}>
                  <RefreshCw className="size-3.5" />
                </Button>
                <Button type="button" size="sm" variant="outline" onClick={handleExportLogsCsv} disabled={logs.length === 0}>
                  <Download className="size-3.5" />
                  Xuất CSV
                </Button>
              </div>
            }
          >
            <div className="max-h-[340px] space-y-2 overflow-y-auto text-xs">
              {logs.length === 0 ? (
                <div className="py-6 text-center text-muted-foreground">Không có bản ghi log phù hợp.</div>
              ) : (
                logs.map((item) => (
                  <div key={item.id} className="rounded-lg border bg-muted/15 p-3">
                    <div className="flex flex-wrap items-center justify-between gap-2">
                      <span className="font-medium text-foreground">{item.question_clean}</span>
                      <div className="flex flex-wrap items-center gap-1.5">
                        {item.feedback === 1 ? <Badge variant="secondary">👍</Badge> : null}
                        {item.feedback === -1 ? <Badge variant="destructive">👎</Badge> : null}
                        {item.is_quarantined ? <Badge variant="destructive">Injection</Badge> : null}
                        {item.failure_category && item.failure_category !== 'NONE' ? (
                          <Badge variant="outline" className="font-mono text-[10px]">
                            {item.failure_category}
                          </Badge>
                        ) : null}
                        <span className="text-[11px] text-muted-foreground">{Math.round(item.latency_ms)} ms</span>
                      </div>
                    </div>
                    <div className="mt-1 line-clamp-2 text-muted-foreground">{item.answer}</div>
                  </div>
                ))
              )}
            </div>
          </SectionCard>

          <div className="grid gap-4 lg:grid-cols-2">
            <SectionCard title={`Semantic Cache / Auto-FAQ (${cacheItems.length})`} description="Các câu trả lời được thăng hạng cache; xóa nếu tài liệu gốc vừa thay đổi.">
              <div className="max-h-[260px] space-y-2 overflow-y-auto text-xs">
                {cacheItems.length === 0 ? (
                  <div className="py-4 text-center text-muted-foreground">Semantic Cache hiện đang trống.</div>
                ) : (
                  cacheItems.map((c) => (
                    <div key={c.id} className="flex items-start justify-between gap-2 rounded border bg-muted/15 p-2.5">
                      <div className="space-y-1">
                        <div className="font-medium">{c.query_text}</div>
                        <div className="line-clamp-2 text-muted-foreground">{c.answer}</div>
                      </div>
                      <Button
                        type="button"
                        size="xs"
                        variant="outline"
                        onClick={async () => {
                          const ok = await ApiService.deleteSemanticCacheItem(currentStaff, c.id);
                          if (ok) setCacheItems((prev) => prev.filter((x) => x.id !== c.id));
                        }}
                      >
                        <Trash2 className="size-3" />
                      </Button>
                    </div>
                  ))
                )}
              </div>
            </SectionCard>

            <SectionCard title="Tham số Retrieval Động (rag_runtime_config)" description="Điều chỉnh tham số truy xuất trong biên an toàn (không cần restart service).">
              {runtimeCfg ? (
                <div className="space-y-3 text-xs">
                  <div className="grid grid-cols-2 gap-3">
                    <div>
                      <label className="mb-1 block font-medium text-muted-foreground">TOP_K (3 - 6)</label>
                      <Input
                        type="number"
                        min={3}
                        max={6}
                        value={runtimeCfg.TOP_K}
                        onChange={(e) => setRuntimeCfg({ ...runtimeCfg, TOP_K: Number(e.target.value) })}
                      />
                    </div>
                    <div>
                      <label className="mb-1 block font-medium text-muted-foreground">CRAG Max Freq (0.25 - 0.45)</label>
                      <Input
                        type="number"
                        step={0.01}
                        min={0.25}
                        max={0.45}
                        value={runtimeCfg.CRAG_DISTINCTIVE_MAX_FREQ}
                        onChange={(e) =>
                          setRuntimeCfg({ ...runtimeCfg, CRAG_DISTINCTIVE_MAX_FREQ: Number(e.target.value) })
                        }
                      />
                    </div>
                  </div>
                  <div className="text-muted-foreground">
                    Active Embed Model: <span className="font-mono">{runtimeCfg.ACTIVE_EMBED_MODEL}</span> • Rerank:{' '}
                    {runtimeCfg.RERANK_ENABLED ? 'ON' : 'OFF'}
                  </div>
                  <Button
                    type="button"
                    size="sm"
                    onClick={async () => {
                      const res = await ApiService.updateRuntimeConfig(currentStaff, {
                        top_k: runtimeCfg.TOP_K,
                        crag_distinctive_max_freq: runtimeCfg.CRAG_DISTINCTIVE_MAX_FREQ,
                      });
                      if (res.success) {
                        setFeedback({ type: 'success', text: 'Đã lưu tham số Retrieval động thành công.' });
                      } else {
                        setFeedback({ type: 'error', text: res.message || 'Lưu tham số thất bại' });
                      }
                    }}
                  >
                    <Settings2 className="mr-1.5 size-3.5" />
                    Lưu tham số Retrieval
                  </Button>
                </div>
              ) : (
                <div className="text-xs text-muted-foreground">Chưa tải được cấu hình runtime.</div>
              )}
            </SectionCard>
          </div>
        </div>
      ) : null}

      <ConfirmDialog
        open={confirmForceOpen}
        onOpenChange={setConfirmForceOpen}
        onConfirm={() => void handleIngest(true)}
        title="Nạp lại toàn bộ Kho Tri Thức RAG (Force Re-ingest)"
        description="Hệ thống sẽ đọc toàn bộ tài liệu ngân hàng trong data/ và tính lại vector embedding vào pgvector. Quá trình có thể mất vài chục giây."
        confirmLabel="Chạy nạp lại toàn bộ"
      />

      <ConfirmDialog
        open={Boolean(deleteDocTarget)}
        onOpenChange={(open) => { if (!open) setDeleteDocTarget(null); }}
        onConfirm={async () => {
          if (!deleteDocTarget) return;
          const targetName = deleteDocTarget;
          const res = await ApiService.deleteKbDoc(currentStaff, targetName);
          if (res.success) {
            if (editingDocName === targetName) {
              setEditingDocName(null);
              setNewDocName('');
              setNewDocContent('');
            }
            setFeedback({ type: 'success', text: `Đã xóa tài liệu ${targetName} và các vector tương ứng.` });
            await Promise.all([loadHealth(), loadManagerData()]);
          } else {
            setFeedback({ type: 'error', text: res.message || `Xóa tài liệu ${targetName} thất bại` });
          }
          setDeleteDocTarget(null);
        }}
        title={deleteDocTarget ? `Xóa tài liệu ${deleteDocTarget}` : ''}
        description="File Markdown trong data/ và các vector chunks tương ứng trong pgvector sẽ bị xóa."
        confirmLabel="Xóa tài liệu"
        destructive
      />
    </SectionCard>
  );
}
