import React, { useState, useEffect, useRef } from 'react';
import { LoggedInStaff, SupportTicket, TicketMessage } from '../types';
import { ApiService } from '../api';
import { realtimeNotificationManager } from '../realtime';
import { Headphones, RefreshCw, CheckCircle2, Send, Clock, Inbox, MessageSquare } from 'lucide-react';
import { cn } from 'cn';
import { Alert, AlertDescription } from '@/components/ui/alert';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Skeleton } from '@/components/ui/skeleton';
import { Tabs, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { ConfirmDialog } from '@/components/shared/ConfirmDialog';
import { SectionCard } from '@/components/shared/SectionCard';
import { StatCard, StatCardTone } from '@/components/shared/StatCard';
import { StatusBadge } from '@/components/shared/StatusBadge';
import { EmptyState, ErrorAlert, SearchInput, Spinner } from '@/components/shared/form';

interface SupportDeskManagementProps {
  currentStaff: LoggedInStaff;
  onRefresh?: () => void;
}

function formatMessageTime(m: TicketMessage): string {
  const raw = m.sentAt || (m as unknown as { createdAt?: string; timestamp?: string }).createdAt || (m as unknown as { timestamp?: string }).timestamp;
  if (!raw) return 'Vừa xong';
  const d = new Date(raw);
  if (Number.isNaN(d.getTime())) return 'Vừa xong';
  return d.toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit' });
}

export function SupportDeskManagement({ currentStaff, onRefresh }: SupportDeskManagementProps) {
  const [tickets, setTickets] = useState<SupportTicket[]>([]);
  const [selectedTicketId, setSelectedTicketId] = useState<string | null>(null);
  const [selectedTicket, setSelectedTicket] = useState<SupportTicket | null>(null);
  const [messages, setMessages] = useState<TicketMessage[]>([]);
  const [replyText, setReplyText] = useState('');
  const [resolutionNote, setResolutionNote] = useState('');
  const [loading, setLoading] = useState(false);
  const [sending, setSending] = useState(false);
  const [assigning, setAssigning] = useState(false);
  const [searchTerm, setSearchTerm] = useState('');
  const [statusFilter, setStatusFilter] = useState<'ALL' | 'OPEN' | 'IN_PROGRESS' | 'RESOLVED' | 'CLOSED'>('ALL');
  const [channelSource, setChannelSource] = useState<'ALL' | 'LIVE_CHAT'>('ALL');
  const [notice, setNotice] = useState<{ type: 'success' | 'error'; text: string } | null>(null);
  const [resolveOpen, setResolveOpen] = useState(false);
  const [closeOpen, setCloseOpen] = useState(false);
  const [wsChatConnected, setWsChatConnected] = useState(false);
  const [onlineCount, setOnlineCount] = useState<number>(0);
  const selectedTicketIdRef = useRef<string | null>(null);
  const messagesEndRef = useRef<HTMLDivElement | null>(null);
  selectedTicketIdRef.current = selectedTicketId;

  const loadPresence = async () => {
    try {
      const p = await ApiService.fetchLiveChatPresence?.(currentStaff);
      if (p) setOnlineCount(p.onlineCount || 0);
    } catch {}
  };

  const loadTickets = async (silent = false) => {
    if (!silent) setLoading(true);
    try {
      const data =
        channelSource === 'LIVE_CHAT' && typeof ApiService.fetchLiveChatAdminRooms === 'function'
          ? await ApiService.fetchLiveChatAdminRooms(currentStaff)
          : await ApiService.fetchSupportTickets(currentStaff);
      setTickets(data);
      if (data.length > 0 && !selectedTicketIdRef.current) {
        selectTicket(data[0].id);
      }
      await loadPresence();
    } catch (e) {
      console.error(e);
    } finally {
      if (!silent) setLoading(false);
    }
  };

  const selectTicket = async (ticketId: string) => {
    setSelectedTicketId(ticketId);
    selectedTicketIdRef.current = ticketId;
    try {
      const detail = await ApiService.fetchTicketDetail(currentStaff, ticketId);
      if (detail) {
        setSelectedTicket(detail.ticket);
        setMessages(detail.messages || []);
      }
    } catch (e) {
      console.error('Error fetching ticket detail:', e);
      setNotice({ type: 'error', text: 'Không thể tải nội dung cuộc hội thoại hỗ trợ.' });
    }
  };

  useEffect(() => {
    if (typeof messagesEndRef.current?.scrollIntoView === 'function') {
      messagesEndRef.current.scrollIntoView({ behavior: 'smooth' });
    }
  }, [messages.length, selectedTicketId]);

  useEffect(() => {
    loadTickets();
    const unsub = realtimeNotificationManager.subscribe((payload) => {
      if (
        payload.type === 'LIVE_CHAT_MESSAGE' ||
        payload.type === 'LIVE_CHAT_HANDOVER' ||
        payload.type === 'SUPPORT_TICKET_CREATED'
      ) {
        loadTickets(true);
        if (payload.ticketId && payload.ticketId === selectedTicketIdRef.current) {
          selectTicket(payload.ticketId);
        }
      }
    });

    let wsChat: WebSocket | null = null;
    try {
      if (typeof window !== 'undefined' && typeof WebSocket !== 'undefined' && !window.location.host.includes('localhost:3000')) {
        const wsProto = window.location.protocol === 'https:' ? 'wss:' : 'ws:';
        wsChat = new WebSocket(`${wsProto}//${window.location.host}/ws-chat`);
        wsChat.onopen = () => {
          setWsChatConnected(true);
          wsChat?.send(JSON.stringify({
            type: 'auth',
            userId: currentStaff.id,
            role: currentStaff.role === 'MANAGER' ? 'ROLE_MANAGER' : 'ROLE_TELLER',
          }));
        };
        wsChat.onmessage = (ev) => {
          try {
            const msg = JSON.parse(String(ev.data || '{}'));
            if (Array.isArray(msg.online)) {
              setOnlineCount(msg.online.length);
            }
            if (msg.ticketId && msg.ticketId === selectedTicketIdRef.current) {
              void selectTicket(String(msg.ticketId));
            }
          } catch {}
        };
        wsChat.onclose = () => setWsChatConnected(false);
      }
    } catch {}

    return () => {
      unsub();
      try {
        wsChat?.close();
      } catch {}
    };
  }, [channelSource]);

  const handleSendReply = async () => {
    if (!selectedTicketId || !replyText.trim() || sending) return;
    setSending(true);
    setNotice(null);
    try {
      const res = await ApiService.sendTicketReply(currentStaff, selectedTicketId, replyText.trim());
      if (res.success && res.data) {
        setMessages((prev) => [...prev, res.data!]);
        setReplyText('');
        const updated = await ApiService.fetchTicketDetail(currentStaff, selectedTicketId);
        if (updated) {
          setSelectedTicket(updated.ticket);
          setTickets((prev) => prev.map((t) => (t.id === selectedTicketId ? updated.ticket : t)));
        }
      } else {
        setNotice({ type: 'error', text: 'Lỗi: ' + res.message });
      }
    } catch (e: any) {
      setNotice({ type: 'error', text: 'Không thể gửi tin nhắn: ' + e.message });
    } finally {
      setSending(false);
    }
  };

  const confirmResolveTicket = async () => {
    if (!selectedTicketId) return;
    const notes = resolutionNote.trim() || 'Cán bộ hỗ trợ đã kiểm tra và giải quyết yêu cầu.';
    setNotice(null);
    try {
      const res = await ApiService.resolveSupportTicket(currentStaff, selectedTicketId, notes);
      if (res.success) {
        setNotice({ type: 'success', text: res.message || 'Đã hoàn tất giải quyết ticket.' });
        setResolutionNote('');
        selectTicket(selectedTicketId);
        loadTickets(true);
      } else {
        setNotice({ type: 'error', text: 'Lỗi: ' + res.message });
      }
    } catch (e: any) {
      setNotice({ type: 'error', text: 'Lỗi: ' + e.message });
    }
  };

  const confirmCloseTicket = async () => {
    if (!selectedTicketId || typeof ApiService.closeSupportTicket !== 'function') return;
    setNotice(null);
    const res = await ApiService.closeSupportTicket(currentStaff, selectedTicketId);
    if (res.success) {
      setNotice({ type: 'success', text: res.message || 'Đã đóng ticket hỗ trợ.' });
      selectTicket(selectedTicketId);
      loadTickets();
    } else {
      setNotice({ type: 'error', text: res.message || 'Không thể đóng ticket' });
    }
  };

  const filteredTickets = tickets.filter((t) => {
    const matchStatus = statusFilter === 'ALL' || t.status === statusFilter;
    const matchSearch =
      searchTerm === '' ||
      t.id.toLowerCase().includes(searchTerm.toLowerCase()) ||
      t.userId.toLowerCase().includes(searchTerm.toLowerCase()) ||
      t.subject.toLowerCase().includes(searchTerm.toLowerCase());
    return matchStatus && matchSearch;
  });

  const openCount = tickets.filter((t) => t.status === 'OPEN').length;
  const inProgressCount = tickets.filter((t) => t.status === 'IN_PROGRESS').length;
  const resolvedCount = tickets.filter((t) => t.status === 'RESOLVED' || t.status === 'CLOSED').length;

  const handleExportSupportCsv = () => {
    if (tickets.length === 0) {
      setNotice({ type: 'error', text: 'Không có dữ liệu hỗ trợ để xuất CSV' });
      return;
    }
    const bom = '\ufeff';
    const header = 'STT,Mã Ticket,Mã Khách Hàng,Tiêu Đề,Danh Mục,Mức Độ Ưu Tiên,Trạng Thái,Thời Gian Tạo\n';
    const rows = tickets
      .map(
        (t, idx) =>
          `${idx + 1},"${t.id}","${t.userId}","${(t.subject || '').replace(/"/g, '""')}","${t.category}","${t.priority}","${t.status}","${t.createdAt || ''}"`
      )
      .join('\n');
    const blob = new Blob([bom + header + rows], { type: 'text/csv;charset=utf-8;' });
    const url = window.URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `nhat_ky_cskh_${new Date().toISOString().split('T')[0]}.csv`;
    document.body.appendChild(a);
    a.click();
    window.URL.revokeObjectURL(url);
    document.body.removeChild(a);
  };

  return (
    <SectionCard
      title="Tổng đài hỗ trợ khách hàng & xử lý khiếu nại (Support Desk)"
      description="Tiếp nhận, tư vấn trực tuyến và giải quyết tra soát khiếu nại giao dịch cho khách hàng"
      icon={<Headphones />}
      actions={
        <>
          <span className="inline-flex items-center gap-1.5 rounded-full border border-emerald-200 bg-emerald-50 px-2.5 py-1 text-xs font-medium text-emerald-700">
            <span className="h-2 w-2 rounded-full bg-emerald-500" />
            {onlineCount} trực tuyến {wsChatConnected ? '(/ws-chat)' : ''}
          </span>
          <Button
            type="button"
            variant={channelSource === 'LIVE_CHAT' ? 'default' : 'outline'}
            size="sm"
            onClick={() => setChannelSource((prev) => (prev === 'ALL' ? 'LIVE_CHAT' : 'ALL'))}
          >
            {channelSource === 'LIVE_CHAT' ? 'Đang lọc: Live Chat Rooms' : 'Live Chat Rooms'}
          </Button>
          <Button
            type="button"
            variant="outline"
            size="sm"
            onClick={handleExportSupportCsv}
            disabled={loading || tickets.length === 0}
          >
            Xuất Nhật Ký CSKH (CSV)
          </Button>
          <Button
            type="button"
            variant="outline"
            size="sm"
            onClick={() => {
              loadTickets();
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
        <StatCard label="Tổng yêu cầu gửi đến" value={tickets.length} icon={<Inbox />} />
        <StatCardTone label="Chờ tiếp nhận (Mới)" value={openCount} tone="negative" icon={<MessageSquare />} />
        <StatCardTone label="Đang xử lý / Tra soát" value={inProgressCount} tone="warning" icon={<Clock />} />
        <StatCardTone label="Đã giải quyết xong" value={resolvedCount} tone="positive" icon={<CheckCircle2 />} />
      </div>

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

      <div className="flex flex-col gap-3 lg:flex-row lg:items-center">
        <SearchInput
          value={searchTerm}
          onChange={setSearchTerm}
          placeholder="Tìm theo Mã vé, User ID hoặc Nội dung khiếu nại..."
          className="flex-1"
        />
        <Tabs value={statusFilter} onValueChange={(v) => setStatusFilter(v as typeof statusFilter)}>
          <TabsList className="flex-wrap">
            <TabsTrigger value="ALL">Tất cả</TabsTrigger>
            <TabsTrigger value="OPEN">Chờ tiếp nhận</TabsTrigger>
            <TabsTrigger value="IN_PROGRESS">Đang giải quyết</TabsTrigger>
            <TabsTrigger value="RESOLVED">Đã xử lý</TabsTrigger>
            <TabsTrigger value="CLOSED">Đã đóng</TabsTrigger>
          </TabsList>
        </Tabs>
      </div>

      {/* Split View */}
      <div className="grid min-h-[520px] grid-cols-1 gap-4 lg:grid-cols-[380px_1fr]">
        {/* Left: Ticket List */}
        <div className="max-h-[600px] overflow-y-auto rounded-lg border bg-muted/20">
          {loading && tickets.length === 0 ? (
            <div className="flex flex-col gap-2 p-3">
              {Array.from({ length: 4 }).map((_, i) => (
                <Skeleton key={i} className="h-20 w-full" />
              ))}
            </div>
          ) : filteredTickets.length === 0 ? (
            <EmptyState icon={<Headphones />} message="Không tìm thấy yêu cầu hỗ trợ nào phù hợp" />
          ) : (
            filteredTickets.map((t) => {
              const isSelected = selectedTicketId === t.id;
              return (
                <button
                  key={t.id}
                  type="button"
                  onClick={() => selectTicket(t.id)}
                  className={cn(
                    'flex w-full flex-col gap-1.5 border-b border-l-4 px-4 py-3.5 text-left transition-colors hover:bg-muted/40',
                    isSelected ? 'border-l-primary bg-muted/50' : 'border-l-transparent'
                  )}
                >
                  <div className="flex w-full items-center justify-between gap-2">
                    <StatusBadge
                      tone={t.status === 'OPEN' ? 'negative' : t.status === 'IN_PROGRESS' ? 'warning' : 'success'}
                      label={
                        t.status === 'OPEN'
                          ? 'CHỜ XỬ LÝ'
                          : t.status === 'IN_PROGRESS'
                            ? 'ĐANG TRA SOÁT'
                            : 'ĐÃ GIẢI QUYẾT'
                      }
                    />
                    <span className="text-muted-foreground text-[11px]">
                      {new Date(t.createdAt).toLocaleDateString('vi-VN')}{' '}
                      {new Date(t.createdAt).toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit' })}
                    </span>
                  </div>
                  <div className="font-semibold text-sm">{t.subject}</div>
                  <div className="flex w-full items-center justify-between text-muted-foreground text-xs">
                    <span>
                      Khách: <b className="font-mono">{t.userId.substring(0, 10)}...</b>
                    </span>
                    <span className="font-medium text-foreground">{t.category}</span>
                  </div>
                </button>
              );
            })
          )}
        </div>

        {/* Right: Ticket Conversation & Resolution */}
        <div className="flex flex-col overflow-hidden rounded-lg border bg-card">
          {selectedTicket ? (
            <>
              <div className="flex flex-wrap items-center justify-between gap-3 border-b bg-muted/30 px-5 py-4">
                <div>
                  <h3 className="text-sm font-semibold">{selectedTicket.subject}</h3>
                  <div className="mt-1 flex flex-wrap gap-4 text-muted-foreground text-xs">
                    <span>
                      Mã ticket: <b className="font-mono text-foreground">{selectedTicket.id}</b>
                    </span>
                    <span>
                      User ID: <b className="font-mono text-foreground">{selectedTicket.userId}</b>
                    </span>
                    <span>
                      Ưu tiên: <b className="text-foreground">{selectedTicket.priority}</b>
                    </span>
                  </div>
                </div>
                {selectedTicket.status !== 'RESOLVED' && selectedTicket.status !== 'CLOSED' ? (
                  <div className="flex flex-wrap gap-2">
                    <Button
                      type="button"
                      variant="outline"
                      size="sm"
                      disabled={assigning}
                      onClick={async () => {
                        if (assigning) return;
                        setAssigning(true);
                        setNotice(null);
                        try {
                          const res = await ApiService.assignSupportAgent?.(currentStaff, selectedTicket.id);
                          if (res?.success) {
                            setNotice({ type: 'success', text: res.message || 'Đã tiếp nhận hỗ trợ' });
                            await selectTicket(selectedTicket.id);
                            await loadTickets(true);
                          } else {
                            setNotice({
                              type: 'error',
                              text: res?.message || 'Không thể tiếp nhận yêu cầu hỗ trợ.',
                            });
                          }
                        } catch (e: any) {
                          setNotice({
                            type: 'error',
                            text: e?.message || 'Không thể tiếp nhận yêu cầu hỗ trợ.',
                          });
                        } finally {
                          setAssigning(false);
                        }
                      }}
                    >
                      <Headphones />
                      {assigning ? 'Đang tiếp nhận...' : 'Tiếp nhận CSKH'}
                    </Button>
                    <Button type="button" size="sm" onClick={() => setResolveOpen(true)}>
                      <CheckCircle2 />
                      Hoàn Tất &amp; Đóng Ticket
                    </Button>
                    {typeof ApiService.closeSupportTicket === 'function' ? (
                      <Button type="button" variant="outline" size="sm" onClick={() => setCloseOpen(true)}>
                        Đóng Ticket
                      </Button>
                    ) : null}
                  </div>
                ) : null}
              </div>

              <div className="flex max-h-[380px] flex-1 flex-col gap-3.5 overflow-y-auto p-5">
                {messages.length === 0 ? (
                  <EmptyState icon={<MessageSquare />} message="Chưa có tin nhắn nào trong luồng hỗ trợ này." />
                ) : (
                  messages.map((m) => {
                    const isStaff = m.senderType === 'STAFF';
                    const isAi = m.senderType === 'AI_BOT';
                    const isSystem = m.senderType === 'SYSTEM';
                    const senderLabel = isStaff
                      ? 'Cán bộ ngân hàng'
                      : isAi
                        ? 'Trợ lý AI Sen Hồng'
                        : isSystem
                          ? 'Hệ thống'
                          : 'Khách hàng';
                    return (
                      <div
                        key={m.id}
                        className={cn(
                          'flex max-w-[75%] flex-col',
                          isStaff ? 'self-end items-end' : 'self-start items-start'
                        )}
                      >
                        <div className="mb-1 text-muted-foreground text-[11px]">
                          {senderLabel} • {formatMessageTime(m)}
                        </div>
                        <div
                          className={cn(
                            'rounded-2xl px-3.5 py-2.5 text-sm leading-relaxed break-words',
                            isStaff
                              ? 'rounded-br-xs bg-primary text-primary-foreground'
                              : isAi
                                ? 'rounded-bl-xs border border-indigo-200 bg-indigo-50/70 text-foreground'
                                : 'rounded-bl-xs border bg-muted/50 text-foreground'
                          )}
                        >
                          {m.content}
                        </div>
                      </div>
                    );
                  })
                )}
                <div ref={messagesEndRef} />
              </div>

              {selectedTicket.status !== 'CLOSED' ? (
                <div className="flex gap-2 border-t bg-muted/30 px-5 py-3.5">
                  <Input
                    type="text"
                    placeholder="Nhập nội dung phản hồi, tư vấn hoặc kết quả tra soát cho khách hàng..."
                    value={replyText}
                    onChange={(e) => setReplyText(e.target.value)}
                    onKeyDown={(e) => {
                      if (e.key === 'Enter') handleSendReply();
                    }}
                    disabled={sending}
                    className="flex-1"
                  />
                  <Button type="button" onClick={handleSendReply} disabled={sending || !replyText.trim()}>
                    {sending ? <Spinner /> : <Send />}
                    Gửi phản hồi
                  </Button>
                </div>
              ) : (
                <div className="border-t px-5 py-3.5 text-center text-muted-foreground text-xs">
                  Ticket này đã được đóng hoàn tất. Không thể gửi thêm tin nhắn.
                </div>
              )}
            </>
          ) : (
            <EmptyState
              icon={<Headphones />}
              message="Chọn một yêu cầu hỗ trợ ở danh sách bên trái để xem chi tiết và phản hồi"
              className="flex-1"
            />
          )}
        </div>
      </div>

      <ConfirmDialog
        open={resolveOpen}
        onOpenChange={setResolveOpen}
        onConfirm={confirmResolveTicket}
        title="Hoàn tất & đóng ticket hỗ trợ"
        description="Xác nhận hoàn tất và giải quyết khiếu nại/hỗ trợ này?"
        confirmLabel="Hoàn tất ticket"
      />

      <ConfirmDialog
        open={closeOpen}
        onOpenChange={setCloseOpen}
        onConfirm={confirmCloseTicket}
        title="Đóng yêu cầu hỗ trợ"
        description="Đóng ticket sau khi đã xác nhận với khách hàng."
        confirmLabel="Đóng ticket"
      />
    </SectionCard>
  );
}
