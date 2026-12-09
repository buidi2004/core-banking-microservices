export type Role = 'TELLER' | 'MANAGER' | 'ADMIN';

export type DepositStatus = 'PENDING_APPROVAL' | 'APPROVED' | 'REJECTED' | 'COMPLETED';

export type SearchMethod = 'PHONE' | 'CITIZEN_ID' | 'ACCOUNT_NUMBER';

export interface LoggedInStaff {
  id: string;
  username: string;
  fullName: string;
  role: Role;
  branchId: string;
  branchName: string;
  token?: string;
}

export interface CashDeposit {
  id: string;
  code: string;
  customerName: string;
  accountNumber: string;
  citizenId?: string;
  phoneNumber?: string;
  amount: number;
  makerName: string;
  makerId: string;
  checkerName?: string | null;
  status: DepositStatus;
  timestamp: string;
  note?: string;
  hash?: string;
  rejectionReason?: string;
}

export interface CustomerAccount {
  userId?: string;
  accountNumber: string;
  phoneNumber: string;
  citizenId: string;
  customerName: string;
  balance: number;
  status: 'ACTIVE' | 'BLOCKED';
  kycTier: 'VERIFIED_BIOMETRIC' | 'TIER_1' | 'PENDING';
  branchName: string;
}

// --- Customer Detail View (Xem chi tiết khách hàng) ---
export interface CustomerDetail {
  userId: string;
  phoneNumber: string;
  fullName: string;
  email?: string;
  role?: string;
  status?: string;
  kycTier?: string;
  avatarUrl?: string;
  dateOfBirth?: string;
  address?: string;
  gender?: string;
  identityCardNumber?: string;
  identityCardIssuedDate?: string;
  identityCardIssuedPlace?: string;
  walletId?: string;
  accountNumber?: string;
  balance?: number;
  overdraftLimit?: number;
  branchName?: string;
  createdAt?: string;
  updatedAt?: string;
}

export interface VaultSummary {
  openingBalance: number;
  totalCashIn: number;
  currentBalance: number;
  maxLimit: number;
  successCount: number;
  pendingCount: number;
}

export interface LedgerBalance {
  debit1011: number;
  credit4211: number;
  delta: number;
}

// --- Transfer (P2P) Types ---

export type TransferStatus = 'PENDING' | 'COMPLETED' | 'FAILED' | 'REVERSED';

export interface Transfer {
  id: string;
  code: string;
  senderPhone: string;
  receiverPhone: string;
  senderAccountNumber: string;
  receiverAccountNumber: string;
  amount: number;
  currency: string;
  status: TransferStatus;
  note?: string;
  createdAt: string;
  completedAt?: string;
  failureReason?: string;
}

export interface TransferRequest {
  senderPhone: string;
  receiverPhone: string;
  amount: number;
  note?: string;
  senderAccountNumber?: string; // optional - can be derived from phone
}

export interface TransferResponse {
  success: boolean;
  transfer: Transfer;
  message: string;
  newSenderBalance: number;
  newReceiverBalance: number;
}

// --- Loan Application Types ---
export interface LoanApplication {
  id: string;
  userId: string;
  contractNumber?: string;
  customerName?: string;
  phoneNumber?: string;
  productType?: string;
  productCode?: string;
  productName?: string;
  amount: number;
  principalAmount?: number;
  annualInterestRate?: number;
  monthlyPayment?: number;
  termMonths: number;
  interestRateYear?: number;
  purpose?: string;
  status: 'PENDING_APPROVAL' | 'APPROVED' | 'DISBURSED' | 'REJECTED' | 'ACTIVE' | 'PAID' | 'SETTLED';
  monthlyEstimate?: number;
  createdAt?: string;
  approvedBy?: string;
  rejectReason?: string;
  rejectionReason?: string;
  cicGroup?: number;
  cicGroupName?: string;
  overdueDays?: number;
  riskProvisionAmount?: number;
}

// --- Admin Director & Ledger Types ---
export interface AdminAccount {
  id: string;
  walletId: string;
  accountNumber: string;
  userId: string;
  customerName: string;
  phoneNumber: string;
  citizenId?: string;
  balance: number;
  /** Hạn mức thấu chi cấp cho ví (tính năng 4.1). 0 = không thấu chi */
  overdraftLimit: number;
  currency: string;
  status: 'ACTIVE' | 'BLOCKED';
  kycTier: string;
  createdAt?: string;
  updatedAt?: string;
  branchName?: string;
}

export interface LedgerReconciliation {
  totalDebit: number;
  totalCredit: number;
  delta: number;
  balanced: boolean;
  generatedAt?: string;
}

export interface LedgerPostingItem {
  id: string;
  accountId: string;
  accountNumber?: string;
  accountName?: string;
  type: 'DEBIT' | 'CREDIT';
  amount: number;
  currency: string;
}

export interface LedgerJournalEntry {
  id: string;
  transactionId: string;
  transactionType: string;
  description: string;
  status: string;
  totalDebit?: number;
  totalCredit?: number;
  postings?: LedgerPostingItem[];
  createdAt: string;
}

// --- eKYC Management Types ---
export interface KycApplication {
  id: string;
  userId: string;
  documentType: string;
  documentNumber: string;
  frontImageUrl?: string;
  backImageUrl?: string;
  faceImageUrl?: string;
  // Ảnh chip CCCD (DG2) BE nhúng sẵn trong response — dùng cho portal kiểm duyệt
  chipPhotoBase64?: string;
  verificationStatus: 'PENDING' | 'CHIP_CAPTURED' | 'APPROVED' | 'REJECTED' | 'VERIFIED' | 'NOT_SUBMITTED';
  rejectReason?: string;
  currentKycTier?: string;
  livenessScore?: number;
  faceSimilarity?: number;
  ekycSessionId?: string;
  decision?: string;
  ocrExtractedData?: Record<string, any>;
  createdAt: string;
  verifiedAt?: string;
}

export interface CreateCustomerPayload {
  phoneNumber: string;
  fullName: string;
  email: string;
  password?: string;
  identityCardNumber?: string;
  dateOfBirth?: string;
  gender?: string;
  address?: string;
  identityCardIssuedDate?: string;
  identityCardIssuedPlace?: string;
  branchId?: string;
  kycTier?: 'UNVERIFIED' | 'TIER_1';
}

// --- Admin Savings Management Types ---
export interface AdminSavingsAccount {
  id: string;
  userId: string;
  walletId: string;
  accountNumber: string;
  productType: string;
  productName: string;
  principal: number;
  interestRate: number;
  termMonths: number;
  expectedInterest?: number;
  accruedInterest?: number;
  rolloverType: string;
  status: 'ACTIVE' | 'SETTLED' | 'CLOSED';
  startDate: string;
  maturityDate: string;
}

// --- Support Helpdesk Types ---
export interface TicketMessage {
  id: string;
  ticketId: string;
  senderId: string;
  senderType: 'USER' | 'STAFF' | 'SYSTEM' | 'AI_BOT';
  content: string;
  sentAt: string;
}

export interface SupportTicket {
  id: string;
  userId: string;
  subject: string;
  description: string;
  category: string;
  status: 'OPEN' | 'IN_PROGRESS' | 'RESOLVED' | 'CLOSED';
  priority: 'LOW' | 'NORMAL' | 'HIGH' | 'URGENT';
  messagesJson?: string;
  resolvedAt?: string;
  resolvedBy?: string;
  createdAt: string;
  updatedAt: string;
}

// --- Anti-Money Laundering (AML) Types (Luật PCRT 2022) ---
export interface AmlTransaction {
  id: string;
  transactionId: string;
  transactionCode?: string;
  type: string;
  status: string;
  amount: number;
  fee?: number;
  currency: string;
  note?: string;
  createdAt: string;
  timestamp?: string;
  sourceWalletId?: string;
  targetWalletId?: string;
  counterpartyWalletId?: string;
  runningBalance?: number;
}

export interface AmlReportResponse {
  content: AmlTransaction[];
  page: number;
  size: number;
  totalElements: number;
  totalPages: number;
  last: boolean;
  minThreshold: number;
  standard: string;
}

// --- Dispute & Refund Types (Tra soát & Hoàn tiền) ---
export interface DisputeCase {
  id: string;
  transactionId: string;
  customerId: string;
  disputeType: string;
  reason: string;
  status: 'OPEN' | 'UNDER_REVIEW' | 'APPROVED_REFUND' | 'REJECTED' | 'REVERSED';
  refundAmount: number;
  resolutionNote?: string;
  createdBy: string;
  assignedTo?: string;
  resolvedBy?: string;
  createdAt: string;
  updatedAt: string;
  resolvedAt?: string;
}

export interface DisputeEvent {
  id: string;
  disputeId: string;
  actorId: string;
  action: string;
  note?: string;
  createdAt: string;
}

// --- Notification Operations Types ---
export interface NotificationDlqStats {
  dlqQueueName: string;
  messageCount: number;
  mainQueueName: string;
  mainQueueMessageCount: number;
  exchange: string;
  dlqRoutingKey: string;
}

export interface NotificationProviderHealth {
  overallStatus: 'UP' | 'DOWN';
  fcm?: { status: 'UP' | 'DOWN'; initialized: boolean; message: string };
  websocket?: { status: 'UP' | 'DOWN'; path: string; broker: string; message: string };
  rabbitmq?: { status: 'UP' | 'DOWN'; message: string };
  kafka?: { status: 'UP' | 'DOWN'; message: string };
  activeDeviceTokens?: number;
}

export interface TestPushRequest {
  recipientId: string;
  title: string;
  message: string;
  channel?: 'FCM' | 'WEBSOCKET' | 'ALL';
  referenceId?: string;
}

// --- Staff IAM Administration Types ---
export interface StaffMember {
  id: string;
  username: string;
  fullName: string;
  phoneNumber: string;
  email: string;
  role: string;
  roles?: string[];
  branchId: string;
  status: 'ACTIVE' | 'BLOCKED' | 'CLOSED';
  kycTier?: string;
}

export interface CreateStaffPayload {
  username: string;
  phoneNumber: string;
  fullName: string;
  email: string;
  role: string;
  branchId: string;
  initialPassword?: string;
}

// --- Resilience & Observability Types ---
export interface ResilienceDashboardData {
  overallStatus: 'HEALTHY' | 'DEGRADED' | 'UNHEALTHY';
  timestamp: string;
  database?: {
    status: string;
    poolName: string;
    activeConnections: number;
    idleConnections: number;
    totalConnections: number;
    threadsAwaitingConnection: number;
    connectionTimeoutMs: number;
  };
  redis?: {
    status: string;
    latencyMs: number;
    mode: string;
  };
  messaging?: {
    rabbitMqStatus: string;
    rabbitMqExchange: string;
    kafkaStatus: string;
    kafkaLifecycleTopic: string;
  };
  grpc?: {
    status: string;
    targetService: string;
    port: string;
  };
  microservices?: Record<string, {
    name: string;
    status: string;
    uri: string;
    note: string;
  }>;
}

// --- AML Case Management (Luật PCRT 2022) ---
export type AmlCaseStatus = 'OPEN' | 'ASSIGNED' | 'INVESTIGATING' | 'FROZEN' | 'RELEASED' | 'CLOSED';

export interface AmlCase {
  id: string;
  transactionId: string;
  customerId?: string;
  status: AmlCaseStatus;
  reason?: string;
  assignedTo?: string;
  createdBy?: string;
  riskScore?: number;
  sourceChannel?: string;
  slaDueAt?: string;
  createdAt?: string;
  updatedAt?: string;
  closedAt?: string;
  version?: number;
}

export interface AmlCaseEvent {
  id: string;
  caseId: string;
  actorId?: string;
  action: string;
  reason?: string;
  createdAt?: string;
}

export interface CreateAmlCasePayload {
  transactionId: string;
  customerId?: string;
  reason: string;
  slaHours?: number;
}

// --- Ledger Audit Log (Sổ cái kép) ---
export interface LedgerAuditLog {
  id: string;
  eventType: string;
  entityType: string;
  entityId: string;
  description?: string;
  performedBy?: string;
  performedAt?: string;
  serviceName?: string;
  actorRole?: string;
  branchId?: string;
  correlationId?: string;
  clientIp?: string;
  deviceId?: string;
}

export interface AuditLogFilter {
  actorId?: string;
  entityType?: string;
  entityId?: string;
  correlationId?: string;
}

// --- CIC 5-group report (Lending C# :8089) ---
export interface CicDebtReport {
  totalLoans: number;
  totalPrincipalOutstanding: number;
  totalRiskProvision: number;
  group1Count: number;
  group1Amount: number;
  group2Count: number;
  group2Amount: number;
  group3Count: number;
  group3Amount: number;
  group4Count: number;
  group4Amount: number;
  group5Count: number;
  group5Amount: number;
  contracts?: LoanApplication[];
}

// --- Cards CMS / ISO 8583 (Card Go :8087) ---
export interface AdminCardRecord {
  id: string;
  userId?: string;
  type: string;
  title: string;
  tier: string;
  scheme: string;
  maskedNumber: string;
  holder: string;
  expiry: string;
  limit: number;
  available: number;
  status: string;
  onlinePayment: boolean;
  intlPayment: boolean;
  contactless: boolean;
  atmWithdraw: boolean;
  physical: boolean;
}

// --- EOD Reconciliation (Reconciliation C# :8088) ---
export interface ReconciliationRunRecord {
  runId: string;
  businessDate: string;
  partnerCode: string;
  dryRun: boolean;
  totalInternalCount: number;
  totalExternalCount: number;
  matchedCount: number;
  breakCount: number;
  totalMatchedAmountVnd: number;
  reportSha256: string;
  executedBy: string;
  completedAt: string;
}

export interface ReconciliationBreakRecord {
  breakId: string;
  runId: string;
  businessDate: string;
  partnerCode: string;
  transactionId?: string;
  externalRef?: string;
  breakType: string;
  severity: string;
  internalAmountVnd?: number | null;
  externalAmountVnd?: number | null;
  status: string;
  owner?: string | null;
  slaDueAt: string;
  resolutionNote?: string | null;
  adjustmentDryRunPreview?: string | null;
  resolvedBy?: string | null;
}

// --- Risk & Limit Engine (Risk Go :8086) ---
export interface RiskRuleRecord {
  id: string;
  code: string;
  name: string;
  version: number;
  priority: number;
  action: 'APPROVE' | 'REVIEW' | 'BLOCK';
  scoreDelta: number;
  enabled: boolean;
  published: boolean;
  condition?: Record<string, unknown>;
}

export interface RiskLimitPolicyRecord {
  id: string;
  targetType: 'USER' | 'KYC_TIER' | 'CHANNEL' | 'PRODUCT';
  targetId: string;
  perTransactionLimitVnd: number;
  dailyLimitVnd: number;
  monthlyLimitVnd: number;
  updatedBy?: string;
}

export interface RiskDecisionRecord {
  decisionId: string;
  transactionId: string;
  traceId: string;
  userId: string;
  amountVnd: number;
  transactionType: string;
  channel: string;
  kycTier: string;
  decision: 'APPROVE' | 'REVIEW' | 'BLOCK';
  score: number;
  ruleVersion: string;
  reasonCodes: string[];
  shadowMode: boolean;
  evaluatedAt: string;
}

// --- Promotional Banner CMS (Notification Service :8085) ---
export type BannerPlacement = 'ALL' | 'HOME_CAROUSEL' | 'HOME_SLANTED' | 'PROMO_HUB';

export type BannerTextTone = 'AUTO' | 'DARK' | 'LIGHT';

export type BannerStatusFilter = 'NON_DELETED' | 'ALL' | 'ACTIVE' | 'INACTIVE' | 'SCHEDULED' | 'EXPIRED' | 'DELETED';

export interface PromoBannerCampaign {
  id: string;
  name: string;
  description?: string;
  type: string;
  category?: string;
  placement: BannerPlacement | string;
  displayOrder: number;
  badgeText?: string;
  highlightText?: string;
  buttonText?: string;
  targetRoute?: string;
  imageUrl?: string;
  overlayOpacity?: number;
  overlayColor?: string | null;
  textTone?: BannerTextTone | string;
  targetAmount: number;
  rewardAmount: number;
  maxRewardPerUser: number;
  totalRewardBudget: number;
  rewardClaimed: number;
  participantLimit: number;
  participantsCount: number;
  startDate: string;
  endDate: string;
  active: boolean;
  deleted?: boolean;
  deletedAt?: string | null;
  rulesJson?: string;
  createdBy?: string | null;
  updatedBy?: string | null;
  createdAt?: string;
  updatedAt?: string;
}

export interface PromoBannerPayload {
  name?: string;
  description?: string;
  type?: string;
  category?: string;
  placement: BannerPlacement | string;
  displayOrder?: number;
  badgeText?: string;
  highlightText?: string;
  buttonText?: string;
  targetRoute: string;
  imageUrl: string;
  cardImageUrl?: string;
  overlayOpacity?: number;
  overlayColor?: string;
  textTone?: BannerTextTone | string;
  targetAmount?: number;
  rewardAmount?: number;
  maxRewardPerUser?: number;
  totalRewardBudget?: number;
  participantLimit?: number;
  startDate: string;
  endDate: string;
  active: boolean;
}

export interface BannerImagePreset {
  id: string;
  label: string;
  mobileAssetPath: string;
  webPreviewPath: string;
}

export interface BannerRouteOption {
  route: string;
  label: string;
}

export interface BannerOptionItem {
  value: string;
  label: string;
}

export interface BannerPresetsResponse {
  imagePresets: BannerImagePreset[];
  routeOptions: BannerRouteOption[];
  placementOptions: BannerOptionItem[];
  categoryOptions: BannerOptionItem[];
}

export interface BannerMediaUploadResult {
  id: string;
  url: string;
  fileName: string;
  contentType: string;
  byteSize: number;
  sha256: string;
  createdAt: string;
}

// --- FX & SWIFT Remittance (fx-remittance-service TypeScript :8094) ---
export type SwiftTransferStatus =
  | 'DEBITED'
  | 'COMPLIANCE_HOLD'
  | 'TRANSMITTED'
  | 'SETTLED'
  | 'REVERSED';

export interface FxRate {
  currency: string;
  countryName: string;
  buyRateVnd: string;
  sellRateVnd: string;
  defaultSwift: string;
  defaultBankName: string;
  source: string;
  updatedAt: string;
}

export interface SwiftTransfer {
  id: string;
  uetr: string;
  mt103Ref: string;
  quoteId?: string | null;
  userId: string;
  walletTransactionId?: string | null;
  currency: string;
  foreignAmount: string;
  appliedRateVnd: string;
  vndAmount: number;
  feeVnd: number;
  totalVnd: number;
  beneficiaryName: string;
  beneficiaryAccount: string;
  swiftCode: string;
  bankName: string;
  countryCode: string;
  purpose: string;
  amlScreeningStatus: 'CLEAR' | 'REVIEW' | 'BLOCK' | string;
  status: SwiftTransferStatus;
  failureReason?: string | null;
  createdAt: string;
  updatedAt: string;
}

// --- Lifestyle & Partner VAS (lifestyle-vas-service PHP :8096) ---
export type VasOrderStatus = 'PENDING' | 'PROCESSING' | 'FULFILLED' | 'FAILED' | 'REFUNDED';

export interface VasProvider {
  id: string;
  code: string;
  name: string;
  category: string;
  commissionBps: number;
  active: boolean;
}

export interface VasProduct {
  id: string;
  providerId: string;
  providerCode: string;
  sku: string;
  name: string;
  category: string;
  priceVnd: number;
  commissionBps: number;
  metadata?: Record<string, unknown>;
}

export interface VasOrder {
  id: string;
  orderCode: string;
  userId: string;
  providerCode: string;
  productSku: string;
  category: string;
  amountVnd: number;
  commissionVnd: number;
  status: VasOrderStatus;
  idempotencyKey: string;
  walletTransactionId?: string | null;
  refundTransactionId?: string | null;
  providerRef?: string | null;
  failureReason?: string | null;
  createdAt: string;
  updatedAt: string;
}

// --- Rust Crypto Signing & Smart OTP (crypto-signing-otp-service :8098) ---
export interface CryptoSigningLog {
  id: string;
  userId: string;
  entityType: string;
  entityId: string;
  title: string;
  payloadSha256: string;
  signatureBase64: string;
  publicKeyBase64: string;
  certificateSerial: string;
  amountVnd: number;
  algorithm: string;
  status: string;
  signedAt: string;
}

export interface SmartOtpStatus {
  activated: boolean;
  userId: string;
  smartOtpEnabled: boolean;
  biometricBinding: boolean;
  deviceId?: string;
  deviceName?: string;
  signerName?: string;
  caProvider?: string;
  algorithm?: string;
  certificateSerial?: string;
  publicKeyBase64?: string;
  validFrom?: string;
  validUntil?: string;
  serverEpochMs: number;
  remainingSeconds: number;
  signingLogs: CryptoSigningLog[];
}

export interface SmartOtpTimeSync {
  serverEpochMs: number;
  serverIsoTime: string;
  stepSeconds: number;
  remainingSeconds: number;
  driftSeconds: number;
}

export interface SmartOtpGenerateResult {
  otpCode: string;
  remainingSeconds: number;
  step: number;
  serverEpochMs: number;
  challengeId: string;
  deviceId: string;
  algorithm: string;
}

export interface SmartOtpVerifyResult {
  valid: boolean;
  step: number;
  verifiedAt: string;
  verifiedToken: string;
}

export interface SignedReceiptResult {
  log: CryptoSigningLog;
  pdfSizeBytes: number;
  pdfBase64: string;
}

// --- AI Chatbot & RAG Knowledge Base (chatbot-service :8000) ---
export interface ChatbotHealth {
  status: string;
  vector_db_ready: boolean;
  embedding_model: string;
  llm_configured: boolean;
  total_vectors: number;
  configured_keys_count?: number;
}

export interface ChatbotIngestResult {
  status: string;
  documents_indexed: number;
  chunks_created: number;
  details: Array<Record<string, unknown>>;
}

export interface ChatHistoryMessage {
  role: 'user' | 'assistant';
  content: string;
}

export interface ChatSuggestedAction {
  type: string;
  label: string;
  route: string;
}

export interface ChatbotQueryResponse {
  interaction_id?: string | null;
  answer: string;
  sources: string[];
  quick_replies: string[];
  suggested_action?: ChatSuggestedAction | null;
  latency_ms: number;
  thought_process?: string | null;
  reasoning_steps?: string[];
  thinking_duration_ms?: number | null;
  confidence_score?: number | null;
  grounding_warnings?: string[];
}

export interface WeaknessCluster {
  cluster_id: number;
  topic_sample: string;
  primary_category?: string;
  category_breakdown?: Record<string, number>;
  count: number;
  negative_feedback_count: number;
  refusal_count: number;
  follow_up_count: number;
  sample_questions: string[];
  recommendation: string;
}

export interface WeaknessReport {
  id: string;
  report_date: string;
  clusters: WeaknessCluster[];
  summary_markdown: string;
  status?: string;
  approved_by?: string | null;
  approved_at?: string | null;
  created_at: string;
}

export interface DailyLearnResult {
  status: string;
  promoted_faq_count: number;
  updated_memories_count: number;
  tuned_params: Record<string, unknown>;
  weakness_clusters_count: number;
  daily_probes_generated?: number;
}

export interface ChatbotAnalyticsTotals {
  total_logs: number;
  thumbs_up: number;
  thumbs_down: number;
  refusal_count: number;
  follow_up_count: number;
  quarantined_count: number;
  spam_count: number;
  avg_latency_ms: number;
  satisfaction_rate: number;
  semantic_cache_count: number;
  training_pairs_ready: number;
}

export interface ChatbotDailySeriesPoint {
  date: string;
  total: number;
  thumbs_up: number;
  thumbs_down: number;
  refusal_count: number;
  follow_up_count: number;
  avg_latency_ms: number;
}

export interface ChatbotFailureBreakdownItem {
  category: string;
  count: number;
}

export interface ChatbotRequestBreakdownItem {
  name: string;
  value: number;
  color: string;
}

export interface ChatbotUnansweredSample {
  id: string;
  question: string;
  failure_category: string;
  is_refusal: boolean;
  is_follow_up: boolean;
  feedback?: number | null;
  created_at: string;
}

export interface ChatbotAnalyticsResponse {
  status: string;
  totals: ChatbotAnalyticsTotals;
  daily_series: ChatbotDailySeriesPoint[];
  failure_breakdown: ChatbotFailureBreakdownItem[];
  request_breakdown?: ChatbotRequestBreakdownItem[];
  unanswered_samples?: ChatbotUnansweredSample[];
}

export interface ChatLogItem {
  id: string;
  question_clean: string;
  answer: string;
  feedback?: number | null;
  is_refusal: boolean;
  is_follow_up: boolean;
  is_quarantined: boolean;
  is_spam: boolean;
  failure_category: string;
  retrieval_scores: number[];
  clicked_sources: string[];
  latency_ms: number;
  created_at: string;
}

export interface SemanticCacheItem {
  id: number;
  query_text: string;
  answer: string;
  sources: string[];
  created_at: string;
}

export interface ChatbotRuntimeConfig {
  TOP_K: number;
  CRAG_DISTINCTIVE_MAX_FREQ: number;
  RERANK_MIN_SCORE: number;
  RERANK_ENABLED: boolean;
  ACTIVE_EMBED_MODEL: string;
}

export interface KbDocItem {
  filename: string;
  size_bytes: number;
  updated_at: number;
}

// --- eKYC AI Engine Health & SLA Metrics (ekyc-service :8091) ---
export interface EkycAiHealth {
  service: string;
  status: string;
  redisBacked: boolean;
  aiStatus: string;
  provider: string;
  loadedModels: string[];
  faceMatchThreshold: number;
  sessionTtlSeconds: number;
}

export interface EkycAiMetrics {
  service: string;
  windowSize: number;
  uptimeSeconds: number;
  decisions: {
    approved: number;
    manualReview: number;
    rejected: number;
    autoApproved: number;
  };
  latencyMs: {
    p50: number;
    p95: number;
    max: number;
    slaTargetMs: number;
    slaBreaches: number;
  };
  errorCodes: Record<string, number>;
}

// --- Batch Payroll Transfer (payment-service :8083) ---
export interface BatchTransferItemPayload {
  accountNumber: string;
  recipientName?: string;
  amount: number;
  note?: string;
}

export interface BatchTransferPayload {
  sourceWalletId?: string;
  sourcePhone?: string;
  batchName?: string;
  pinToken?: string;
  items: BatchTransferItemPayload[];
}

export interface BatchTransferItemOutcome {
  accountNumber: string;
  recipientName?: string;
  amount: number;
  status: string;
  transactionId?: string | null;
  errorMessage?: string | null;
}

export interface BatchTransferResponseData {
  batchId: string;
  batchName: string;
  totalCount: number;
  successCount: number;
  failedCount: number;
  totalAmount: number;
  successAmount: number;
  items: BatchTransferItemOutcome[];
}

// --- Section 2 Operational Extensions ---
export interface CreateVaultTransferPayload {
  fromBranchId: string;
  toBranchId: string;
  amount: number;
  currency?: string;
  transportStaffName: string;
  sealNumber: string;
  note?: string;
}

export interface VaultTransferRecord {
  id: string;
  orderCode: string;
  fromBranchId: string;
  toBranchId: string;
  amount: number;
  currency: string;
  transportStaffName: string;
  sealNumber: string;
  note?: string;
  status: string;
  createdBy?: string;
  approvedBy?: string | null;
  approvedAt?: string | null;
  createdAt?: string;
}

export interface LedgerCashSummary {
  totalDebit1011: number;
  totalCredit4211: number;
  debit1011: number;
  credit4211: number;
  delta: number;
  balanced: boolean;
  currency: string;
  totalEntries: number;
  totalPostings: number;
  timestamp?: string;
}

export interface LedgerAccountRecord {
  id: string;
  code: string;
  name: string;
  type: string;
  balance: number;
  currency: string;
}

export interface EodBatchRecord {
  id: string;
  batchId: string;
  valueDate: string;
  nextValueDate: string;
  totalDebit: number;
  totalCredit: number;
  delta: number;
  balanced?: boolean;
  totalEntries: number;
  totalPostings: number;
  checksumPassed: boolean;
  corruptedAccounts: number;
  makerCheckerPending: number;
  outboxPending: number;
  status: string;
  executedBy: string;
  notes?: string;
  createdAt?: string;
}

export interface LedgerStatementPosting {
  id?: string;
  journalEntryId?: string;
  transactionId?: string;
  accountId: string;
  type?: string;
  side?: string;
  amount: number;
  currency: string;
  description?: string;
  createdAt?: string;
}

export interface AccountChecksumReport {
  totalAccountsChecked: number;
  validAccountsCount: number;
  corruptedAccountsCount: number;
  mismatchedAccountCodes: string[];
  allChecksumsValid: boolean;
}

export interface LoanScheduleItem {
  termNumber: number;
  dueDate: string;
  principalAmount: number;
  interestAmount: number;
  totalAmount: number;
  remainingBalance: number;
  status: string;
  paidDate?: string | null;
}

export interface LoanScheduleDetail {
  contractNumber: string;
  principalAmount: number;
  termMonths: number;
  schedule: LoanScheduleItem[];
}

export interface ReconciliationRunReport {
  runId: string;
  businessDate: string;
  partnerCode: string;
  dryRun: boolean;
  format: string;
  reportSha256: string;
  report: any;
  rawContent?: string;
}

export interface CardIssuePayload {
  userId?: string;
  targetUserId?: string;
  holderName?: string;
  type: 'credit' | 'debit' | 'virtual';
  physical?: boolean;
  deliveryAddress?: string;
}

export interface CardSettingsPayload {
  onlinePayment?: boolean;
  intlPayment?: boolean;
  contactless?: boolean;
  atmWithdraw?: boolean;
  limit?: number;
}

export interface CardAuthorizePayload {
  amountVnd: number;
  currency?: string;
  channel: 'POS' | 'ATM' | 'ECOM' | 'CONTACTLESS';
  merchantId?: string;
  mcc?: string;
  stan: string;
  rrn: string;
  pinBlockVerified?: boolean;
  international?: boolean;
}

export interface CardAuthorizeResult {
  approved: boolean;
  isoResponseCode: string;
  authCode?: string | null;
  declineReason?: string | null;
  authorizationId?: string;
  riskDecision?: string;
  walletReservationId?: string | null;
  availableLimitAfterVnd?: number;
}

export interface FxQuoteResult {
  id: string;
  currency: string;
  foreignAmount: number;
  appliedRateVnd: number;
  vndAmount: number;
  feeVnd: number;
  totalVnd: number;
  expiresAt: string;
}





