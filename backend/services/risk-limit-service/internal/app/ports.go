package app

import (
	"context"
	"time"

	"github.com/senhong/core-banking/risk-limit-service/internal/domain"
)

type Repository interface {
	ResolveEffectiveLimit(ctx context.Context, userID, kycTier, channel string) (domain.LimitPolicy, error)
	ListLimits(ctx context.Context) ([]domain.LimitPolicy, error)
	UpsertLimit(ctx context.Context, policy domain.LimitPolicy) (domain.LimitPolicy, error)
	ListRules(ctx context.Context) ([]domain.DynamicRule, error)
	ListPublishedRules(ctx context.Context) ([]domain.DynamicRule, error)
	CreateDraftRule(ctx context.Context, rule domain.DynamicRule) (domain.DynamicRule, error)
	PublishRule(ctx context.Context, id string) (domain.DynamicRule, error)
	SaveDecision(ctx context.Context, eval domain.RiskEvaluation) error
	ListDecisions(ctx context.Context, userID, transactionID string, limit int) ([]domain.RiskEvaluation, error)
	MarkEventProcessed(ctx context.Context, eventID, topic string) (bool, error)
}

type RuntimeStore interface {
	GetUsage(ctx context.Context, userID string, now time.Time) (domain.UsageSnapshot, error)
	RecordTransactionUsage(ctx context.Context, userID string, amountVnd int64, now time.Time) error
	GetPublishedRules(ctx context.Context) ([]domain.DynamicRule, bool, error)
	SetPublishedRules(ctx context.Context, rules []domain.DynamicRule, ttl time.Duration) error
	InvalidateRuleCache(ctx context.Context) error
}

type EventPublisher interface {
	PublishRiskDecision(ctx context.Context, eval domain.RiskEvaluation) error
	PublishLimitChanged(ctx context.Context, policy domain.LimitPolicy, reason string) error
}

type ServiceConfig struct {
	PolicyConfig      domain.PolicyConfig
	FailOpenLowRisk   bool
	LowRiskCeilingVnd int64
	RuleCacheTTL      time.Duration
	AuditPersistSync  bool
	EventPublishAsync bool
}

func DefaultServiceConfig() ServiceConfig {
	return ServiceConfig{
		PolicyConfig:      domain.DefaultPolicyConfig(),
		FailOpenLowRisk:   false,
		LowRiskCeilingVnd: 1_000_000,
		RuleCacheTTL:      30 * time.Second,
		AuditPersistSync:  true,
		EventPublishAsync: false,
	}
}
