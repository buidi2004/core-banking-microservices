package app

import (
	"context"
	"errors"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/senhong/core-banking/risk-limit-service/internal/domain"
)

var (
	ErrRuleNotFound  = errors.New("risk rule not found")
	ErrUnauthorized  = errors.New("unauthorized")
	ErrForbidden     = errors.New("forbidden")
	ErrInvalidPolicy = errors.New("invalid limit policy")
)

type RiskService struct {
	repo      Repository
	runtime   RuntimeStore
	publisher EventPublisher
	cfg       ServiceConfig
	nowFn     func() time.Time
}

func NewRiskService(repo Repository, runtime RuntimeStore, publisher EventPublisher, cfg ServiceConfig) *RiskService {
	return &RiskService{
		repo:      repo,
		runtime:   runtime,
		publisher: publisher,
		cfg:       cfg,
		nowFn:     func() time.Time { return time.Now().UTC() },
	}
}

func (s *RiskService) CheckRisk(ctx context.Context, in domain.RiskInput) (domain.RiskEvaluation, error) {
	if in.AmountVnd <= 0 {
		return domain.RiskEvaluation{}, domain.ErrInvalidAmount
	}
	if strings.TrimSpace(in.Currency) == "" {
		in.Currency = "VND"
	}
	if strings.TrimSpace(in.KycTier) == "" {
		in.KycTier = "TIER_1"
	}
	if strings.TrimSpace(in.TraceID) == "" {
		in.TraceID = uuid.NewString()
	}

	now := s.nowFn()
	limit, err := s.repo.ResolveEffectiveLimit(ctx, in.UserID, in.KycTier, in.Channel)
	if err != nil {
		// Limits are strictly fail-closed: if the policy store fails, block immediately and audit.
		eval := s.buildUnavailableEvaluation(in, "LIMIT_CHECK_UNAVAILABLE", "Limit policy check unavailable (fail-closed)", false, now)
		_ = s.repo.SaveDecision(ctx, eval)
		s.publishDecision(ctx, eval)
		return eval, nil
	}

	failOpenApplied := false
	usage, usageErr := s.runtime.GetUsage(ctx, in.UserID, now)
	if usageErr != nil {
		if s.cfg.FailOpenLowRisk && in.AmountVnd <= s.cfg.LowRiskCeilingVnd {
			failOpenApplied = true
			usage = domain.UsageSnapshot{}
		} else {
			eval := s.buildUnavailableEvaluation(in, "VELOCITY_STORE_UNAVAILABLE", "Velocity/usage store unavailable (fail-closed)", false, now)
			_ = s.repo.SaveDecision(ctx, eval)
			s.publishDecision(ctx, eval)
			return eval, nil
		}
	}

	rules := s.resolvePublishedRules(ctx)
	eval, err := domain.Evaluate(in, limit, usage, rules, s.cfg.PolicyConfig)
	if err != nil {
		return domain.RiskEvaluation{}, err
	}
	eval.EvaluatedAt = now
	if failOpenApplied {
		eval.FailOpenApplied = true
		eval.ReasonCodes = append(eval.ReasonCodes, "VELOCITY_FAIL_OPEN")
	}

	_ = s.repo.SaveDecision(ctx, eval)
	s.publishDecision(ctx, eval)
	return eval, nil
}

func (s *RiskService) GetLimitSnapshot(ctx context.Context, userID, kycTier, channel string) (domain.LimitPolicy, domain.UsageSnapshot, error) {
	if strings.TrimSpace(kycTier) == "" {
		kycTier = "TIER_1"
	}
	limit, err := s.repo.ResolveEffectiveLimit(ctx, userID, kycTier, channel)
	if err != nil {
		return domain.LimitPolicy{}, domain.UsageSnapshot{}, err
	}
	usage, err := s.runtime.GetUsage(ctx, userID, s.nowFn())
	if err != nil {
		return limit, domain.UsageSnapshot{}, err
	}
	return limit, usage, nil
}

func (s *RiskService) ListRules(ctx context.Context) ([]domain.DynamicRule, error) {
	return s.repo.ListRules(ctx)
}

func (s *RiskService) CreateDraftRule(ctx context.Context, rule domain.DynamicRule) (domain.DynamicRule, error) {
	if strings.TrimSpace(rule.Code) == "" || strings.TrimSpace(rule.Name) == "" {
		return domain.DynamicRule{}, domain.ErrInvalidRuleConfig
	}
	if rule.Action != domain.DecisionApprove && rule.Action != domain.DecisionReview && rule.Action != domain.DecisionBlock {
		return domain.DynamicRule{}, domain.ErrInvalidRuleConfig
	}
	if rule.Version <= 0 {
		rule.Version = 1
	}
	if rule.CreatedAt.IsZero() {
		rule.CreatedAt = s.nowFn()
	}
	rule.Published = false
	return s.repo.CreateDraftRule(ctx, rule)
}

func (s *RiskService) PublishRule(ctx context.Context, id string) (domain.DynamicRule, error) {
	rule, err := s.repo.PublishRule(ctx, id)
	if err != nil {
		return domain.DynamicRule{}, err
	}
	_ = s.runtime.InvalidateRuleCache(ctx)
	return rule, nil
}

func (s *RiskService) ListLimits(ctx context.Context) ([]domain.LimitPolicy, error) {
	return s.repo.ListLimits(ctx)
}

func (s *RiskService) UpsertLimit(ctx context.Context, policy domain.LimitPolicy, reason string) (domain.LimitPolicy, error) {
	if strings.TrimSpace(policy.TargetID) == "" || policy.PerTransactionLimitVnd < 0 || policy.DailyLimitVnd < 0 || policy.MonthlyLimitVnd < 0 {
		return domain.LimitPolicy{}, ErrInvalidPolicy
	}
	if policy.TargetType == "" {
		policy.TargetType = domain.TargetUser
	}
	if policy.UpdatedBy == "" {
		policy.UpdatedBy = "admin"
	}
	policy.UpdatedAt = s.nowFn()
	saved, err := s.repo.UpsertLimit(ctx, policy)
	if err != nil {
		return domain.LimitPolicy{}, err
	}
	if s.publisher != nil {
		_ = s.publisher.PublishLimitChanged(ctx, saved, reason)
	}
	return saved, nil
}

func (s *RiskService) ListDecisions(ctx context.Context, userID, transactionID string, limit int) ([]domain.RiskEvaluation, error) {
	if limit <= 0 || limit > 200 {
		limit = 50
	}
	return s.repo.ListDecisions(ctx, userID, transactionID, limit)
}

func (s *RiskService) HandleLifecycleEvent(ctx context.Context, eventID, topic, userID string, amountVnd int64, status string) error {
	if strings.TrimSpace(eventID) == "" || strings.TrimSpace(userID) == "" || amountVnd <= 0 {
		return nil
	}
	upper := strings.ToUpper(strings.TrimSpace(status))
	if upper != "COMPLETED" && upper != "SUCCESS" {
		return nil
	}
	fresh, err := s.repo.MarkEventProcessed(ctx, eventID, topic)
	if err != nil {
		return err
	}
	if !fresh {
		return nil
	}
	return s.runtime.RecordTransactionUsage(ctx, userID, amountVnd, s.nowFn())
}

func (s *RiskService) resolvePublishedRules(ctx context.Context) []domain.DynamicRule {
	if s.runtime != nil {
		if cached, hit, err := s.runtime.GetPublishedRules(ctx); err == nil && hit {
			return cached
		}
	}
	rules, err := s.repo.ListPublishedRules(ctx)
	if err != nil {
		return nil
	}
	if s.runtime != nil {
		ttl := s.cfg.RuleCacheTTL
		if ttl <= 0 {
			ttl = 30 * time.Second
		}
		_ = s.runtime.SetPublishedRules(ctx, rules, ttl)
	}
	return rules
}

func (s *RiskService) buildUnavailableEvaluation(in domain.RiskInput, reasonCode, msg string, failOpen bool, now time.Time) domain.RiskEvaluation {
	decision := domain.DecisionBlock
	if failOpen {
		decision = domain.DecisionApprove
	}
	return domain.RiskEvaluation{
		DecisionID:      uuid.NewString(),
		TransactionID:   in.TransactionID,
		TraceID:         in.TraceID,
		UserID:          in.UserID,
		WalletID:        in.WalletID,
		AmountVnd:       in.AmountVnd,
		TransactionType: in.TransactionType,
		Channel:         in.Channel,
		KycTier:         in.KycTier,
		Decision:        decision,
		Score:           100,
		RuleVersion:     "v0",
		ReasonCodes:     []string{reasonCode},
		ShadowMode:      in.ShadowMode,
		FailOpenApplied: failOpen,
		Message:         msg,
		EvaluatedAt:     now,
	}
}

func (s *RiskService) publishDecision(ctx context.Context, eval domain.RiskEvaluation) {
	if s.publisher == nil {
		return
	}
	_ = s.publisher.PublishRiskDecision(ctx, eval)
}
