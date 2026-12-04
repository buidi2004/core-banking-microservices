import React, { useCallback, useEffect, useState } from 'react';
import {
  AlertTriangle,
  Bot,
  CheckCircle2,
  Database,
  RefreshCw,
  Send,
  ShieldAlert,
  Sparkles,
  Trash2,
} from 'lucide-react';
import { ApiService } from '../api';
import {
  ChatHistoryMessage,
  ChatbotHealth,
  ChatbotIngestResult,
  ChatbotQueryResponse,
  LoggedInStaff,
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
  const [sending, setSending] = useState(false);
  const [turns, setTurns] = useState<ChatTurn[]>([]);

  const isManager = currentStaff.role === 'MANAGER';

  const loadHealth = useCallback(async () => {
    setHealthLoading(true);
    try {
      const res = await ApiService.fetchChatbotHealth(currentStaff);
      setHealth(res);
    } finally {
      setHealthLoading(false);
    }
  }, [currentStaff]);

  useEffect(() => {
    void loadHealth();
  }, [loadHealth]);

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
            Tài khoản TELLER có thể kiểm tra sức khỏe RAG và thử nghiệm AI Chatbot. Thao tác nạp lại Vector KB (<code>/api/v1/chat/admin/ingest</code>) yêu cầu quyền Kiểm soát viên (MANAGER/ADMIN).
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
                          <Badge key={src} variant="outline" className="font-mono text-[10px]">
                            {src}
                          </Badge>
                        ))}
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

      <ConfirmDialog
        open={confirmForceOpen}
        onOpenChange={setConfirmForceOpen}
        onConfirm={() => void handleIngest(true)}
        title="Nạp lại toàn bộ Kho Tri Thức RAG (Force Re-ingest)"
        description="Hệ thống sẽ đọc toàn bộ tài liệu ngân hàng trong data/ và tính lại vector embedding vào pgvector. Quá trình có thể mất vài chục giây."
        confirmLabel="Chạy nạp lại toàn bộ"
      />
    </SectionCard>
  );
}
