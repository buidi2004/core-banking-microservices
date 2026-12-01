package app_test

import (
	"context"
	"errors"
	"sync"
	"testing"
	"time"

	"github.com/alicebob/miniredis/v2"
	"github.com/redis/go-redis/v9"
	redisadapter "github.com/senhong/core-banking/risk-limit-service/internal/adapter/redis"
	"github.com/senhong/core-banking/risk-limit-service/internal/app"
	"github.com/senhong/core-banking/risk-limit-service/internal/domain"
	"github.com/stretchr/testify/require"
)

type memRepo struct {
	mu        sync.Mutex
	failLimit bool
	limits    map[string]domain.LimitPolicy
	rules     []domain.DynamicRule
	decisions []domain.RiskEvaluation
	processed map[string]bool
}

func newMemRepo() *memRepo {
	now := time.Now().UTC()
	return &memRepo{
		limits: map[string]domain.LimitPolicy{
			"KYC_TIER:TIER_2": {
				ID:                     "lim-t2",
				TargetType:             domain.TargetKycTier,
				TargetID:               "TIER_2",
				PerTransactionLimitVnd: 50_000_000,
				DailyLimitVnd:          50_000_000,
				MonthlyLimitVnd:        300_000_000,
				UpdatedBy:              "seed",
				UpdatedAt:              now,
			},
		},
		rules: []domain.DynamicRule{
			{
				ID:         "rule-vel-1",
				Code:       "VELOCITY_5M_EXCEEDED",
				Name:       "5m velocity",
				Version:    1,
				Priority:   10,
				Action:     domain.DecisionReview,
				ScoreDelta: 55,
				Enabled:    true,
				Published:  true,
				Condition:  domain.RuleCondition{MinTxCount5m: int64Ptr(5)},
			},
		},
		processed: map[string]bool{},
	}
}

func int64Ptr(v int64) *int64 { return &v }

func (m *memRepo) ResolveEffectiveLimit(ctx context.Context, userID, kycTier, channel string) (domain.LimitPolicy, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	if m.failLimit {
		return domain.LimitPolicy{}, errors.New("postgres down")
	}
	if p, ok := m.limits["USER:"+userID]; ok {
		return p, nil
	}
	if p, ok := m.limits["KYC_TIER:"+kycTier]; ok {
		return p, nil
	}
	return domain.LimitPolicy{}, domain.ErrLimitNotFound
}

func (m *memRepo) ListLimits(ctx context.Context) ([]domain.LimitPolicy, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	out := make([]domain.LimitPolicy, 0, len(m.limits))
	for _, p := range m.limits {
		out = append(out, p)
	}
	return out, nil
}

func (m *memRepo) UpsertLimit(ctx context.Context, policy domain.LimitPolicy) (domain.LimitPolicy, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	if policy.ID == "" {
		policy.ID = "lim-" + string(policy.TargetType) + "-" + policy.TargetID
	}
	policy.UpdatedAt = time.Now().UTC()
	m.limits[string(policy.TargetType)+":"+policy.TargetID] = policy
	return policy, nil
}

func (m *memRepo) ListRules(ctx context.Context) ([]domain.DynamicRule, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	return append([]domain.DynamicRule(nil), m.rules...), nil
}

func (m *memRepo) ListPublishedRules(ctx context.Context) ([]domain.DynamicRule, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	var out []domain.DynamicRule
	for _, r := range m.rules {
		if r.Published && r.Enabled {
			out = append(out, r)
		}
	}
	return out, nil
}

func (m *memRepo) CreateDraftRule(ctx context.Context, rule domain.DynamicRule) (domain.DynamicRule, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	if rule.ID == "" {
		rule.ID = "rule-draft-" + rule.Code
	}
	rule.Published = false
	m.rules = append(m.rules, rule)
	return rule, nil
}

func (m *memRepo) PublishRule(ctx context.Context, id string) (domain.DynamicRule, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	for i := range m.rules {
		if m.rules[i].ID == id {
			now := time.Now().UTC()
			m.rules[i].Published = true
			m.rules[i].PublishedAt = &now
			return m.rules[i], nil
		}
	}
	return domain.DynamicRule{}, app.ErrRuleNotFound
}

func (m *memRepo) SaveDecision(ctx context.Context, eval domain.RiskEvaluation) error {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.decisions = append(m.decisions, eval)
	return nil
}

func (m *memRepo) ListDecisions(ctx context.Context, userID, transactionID string, limit int) ([]domain.RiskEvaluation, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	var out []domain.RiskEvaluation
	for _, d := range m.decisions {
		if userID != "" && d.UserID != userID {
			continue
		}
		if transactionID != "" && d.TransactionID != transactionID {
			continue
		}
		out = append(out, d)
	}
	return out, nil
}

func (m *memRepo) MarkEventProcessed(ctx context.Context, eventID, topic string) (bool, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	if m.processed[eventID] {
		return false, nil
	}
	m.processed[eventID] = true
	return true, nil
}

type spyPublisher struct {
	mu        sync.Mutex
	decisions []domain.RiskEvaluation
	limits    []domain.LimitPolicy
}

func (s *spyPublisher) PublishRiskDecision(ctx context.Context, eval domain.RiskEvaluation) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.decisions = append(s.decisions, eval)
	return nil
}

func (s *spyPublisher) PublishLimitChanged(ctx context.Context, policy domain.LimitPolicy, reason string) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.limits = append(s.limits, policy)
	return nil
}

type failingRuntime struct{}

func (failingRuntime) GetUsage(ctx context.Context, userID string, now time.Time) (domain.UsageSnapshot, error) {
	return domain.UsageSnapshot{}, errors.New("redis unreachable")
}
func (failingRuntime) RecordTransactionUsage(ctx context.Context, userID string, amountVnd int64, now time.Time) error {
	return errors.New("redis unreachable")
}
func (failingRuntime) GetPublishedRules(ctx context.Context) ([]domain.DynamicRule, bool, error) {
	return nil, false, errors.New("redis unreachable")
}
func (failingRuntime) SetPublishedRules(ctx context.Context, rules []domain.DynamicRule, ttl time.Duration) error {
	return errors.New("redis unreachable")
}
func (failingRuntime) InvalidateRuleCache(ctx context.Context) error {
	return errors.New("redis unreachable")
}

func TestRiskService_FailClosedFailOpenAndHotReload(t *testing.T) {
	mr := miniredis.RunT(t)
	rc := redis.NewClient(&redis.Options{Addr: mr.Addr()})
	defer rc.Close()

	rt := redisadapter.NewRuntimeStore(rc)
	repo := newMemRepo()
	pub := &spyPublisher{}

	svc := app.NewRiskService(repo, rt, pub, app.DefaultServiceConfig())
	ctx := context.Background()

	t.Run("normal evaluation persists audit trail and publishes decision event", func(t *testing.T) {
		ev, err := svc.CheckRisk(ctx, domain.RiskInput{
			TransactionID:   "tx-100",
			TraceID:         "trace-100",
			UserID:          "u-100",
			WalletID:        "w-100",
			AmountVnd:       500_000,
			Currency:        "VND",
			TransactionType: "TRANSFER",
			Channel:         "APP",
			KycTier:         "TIER_2",
			DeviceTrusted:   true,
		})
		require.NoError(t, err)
		require.Equal(t, domain.DecisionApprove, ev.Decision)
		require.NotEmpty(t, ev.DecisionID)
		require.Equal(t, int64(49_500_000), ev.DailyLimitRemainingVnd)

		decs, err := svc.ListDecisions(ctx, "u-100", "tx-100", 10)
		require.NoError(t, err)
		require.Len(t, decs, 1)
		require.Len(t, pub.decisions, 1)
	})

	t.Run("idempotent lifecycle event updates Redis usage once", func(t *testing.T) {
		require.NoError(t, svc.HandleLifecycleEvent(ctx, "evt-1", "banking.payment.transaction-lifecycle.v1", "u-100", 40_000_000, "COMPLETED"))
		// Duplicate event ID must be ignored
		require.NoError(t, svc.HandleLifecycleEvent(ctx, "evt-1", "banking.payment.transaction-lifecycle.v1", "u-100", 40_000_000, "COMPLETED"))

		ev, err := svc.CheckRisk(ctx, domain.RiskInput{
			TransactionID: "tx-101",
			UserID:        "u-100",
			AmountVnd:     15_000_000, // 40M + 15M > 50M daily limit
			KycTier:       "TIER_2",
			DeviceTrusted: true,
		})
		require.NoError(t, err)
		require.Equal(t, domain.DecisionBlock, ev.Decision)
		require.Contains(t, ev.ReasonCodes, "DAILY_LIMIT_EXCEEDED")
	})

	t.Run("hot-reload rule publish takes effect without restart", func(t *testing.T) {
		// Prime cache first
		_, err := svc.CheckRisk(ctx, domain.RiskInput{TransactionID: "tx-pre", UserID: "u-200", AmountVnd: 2_000_000, Channel: "CARD_ECOM", KycTier: "TIER_2", DeviceTrusted: true})
		require.NoError(t, err)

		draft, err := svc.CreateDraftRule(ctx, domain.DynamicRule{
			Code:       "BLOCK_ECOM_2M",
			Name:       "Block ECOM >= 2M",
			Version:    2,
			Priority:   1,
			Action:     domain.DecisionBlock,
			ScoreDelta: 95,
			Enabled:    true,
			Condition:  domain.RuleCondition{MinAmountVnd: int64Ptr(2_000_000), Channels: []string{"CARD_ECOM"}},
		})
		require.NoError(t, err)
		_, err = svc.PublishRule(ctx, draft.ID)
		require.NoError(t, err)

		ev, err := svc.CheckRisk(ctx, domain.RiskInput{TransactionID: "tx-post", UserID: "u-200", AmountVnd: 2_000_000, Channel: "CARD_ECOM", KycTier: "TIER_2", DeviceTrusted: true})
		require.NoError(t, err)
		require.Equal(t, domain.DecisionBlock, ev.Decision)
		require.Contains(t, ev.ReasonCodes, "BLOCK_ECOM_2M")
	})

	t.Run("limit DB outage is fail-closed", func(t *testing.T) {
		repo.failLimit = true
		defer func() { repo.failLimit = false }()

		ev, err := svc.CheckRisk(ctx, domain.RiskInput{TransactionID: "tx-db-down", UserID: "u-300", AmountVnd: 100_000, KycTier: "TIER_2"})
		require.NoError(t, err)
		require.Equal(t, domain.DecisionBlock, ev.Decision)
		require.Contains(t, ev.ReasonCodes, "LIMIT_CHECK_UNAVAILABLE")
		require.False(t, ev.FailOpenApplied)
	})

	t.Run("Redis down with failOpenLowRisk=true allows low-risk tx and records failOpenApplied audit", func(t *testing.T) {
		cfg := app.DefaultServiceConfig()
		cfg.FailOpenLowRisk = true
		cfg.LowRiskCeilingVnd = 1_000_000
		svcFailOpen := app.NewRiskService(repo, failingRuntime{}, pub, cfg)

		ev, err := svcFailOpen.CheckRisk(ctx, domain.RiskInput{
			TransactionID: "tx-fo-low",
			UserID:        "u-400",
			AmountVnd:     500_000,
			KycTier:       "TIER_2",
			DeviceTrusted: true,
		})
		require.NoError(t, err)
		require.Equal(t, domain.DecisionApprove, ev.Decision)
		require.True(t, ev.FailOpenApplied)
		require.Contains(t, ev.ReasonCodes, "VELOCITY_FAIL_OPEN")

		// High-value tx still blocks fail-closed when Redis down
		evHigh, err := svcFailOpen.CheckRisk(ctx, domain.RiskInput{
			TransactionID: "tx-fo-high",
			UserID:        "u-400",
			AmountVnd:     5_000_000,
			KycTier:       "TIER_2",
			DeviceTrusted: true,
		})
		require.NoError(t, err)
		require.Equal(t, domain.DecisionBlock, evHigh.Decision)
		require.False(t, evHigh.FailOpenApplied)
	})
}
