package postgresadapter

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/senhong/core-banking/risk-limit-service/internal/app"
	"github.com/senhong/core-banking/risk-limit-service/internal/domain"
)

type Store struct {
	pool *pgxpool.Pool
}

func NewStore(pool *pgxpool.Pool) *Store {
	return &Store{pool: pool}
}

func (s *Store) RunMigrations(ctx context.Context, sqlText string) error {
	_, err := s.pool.Exec(ctx, sqlText)
	return err
}

func (s *Store) Ping(ctx context.Context) error {
	return s.pool.Ping(ctx)
}

func (s *Store) ResolveEffectiveLimit(ctx context.Context, userID, kycTier, channel string) (domain.LimitPolicy, error) {
	const q = `
SELECT id, target_type, target_id, per_transaction_limit, daily_limit, monthly_limit, updated_by, updated_at
FROM limit_policies
WHERE (target_type = 'USER' AND target_id = $1)
   OR (target_type = 'KYC_TIER' AND target_id = $2)
   OR (target_type = 'CHANNEL' AND target_id = $3)
ORDER BY CASE target_type
    WHEN 'USER' THEN 1
    WHEN 'CHANNEL' THEN 2
    WHEN 'KYC_TIER' THEN 3
    ELSE 4
END
LIMIT 1`
	var p domain.LimitPolicy
	var targetType string
	err := s.pool.QueryRow(ctx, q, userID, kycTier, channel).Scan(
		&p.ID, &targetType, &p.TargetID,
		&p.PerTransactionLimitVnd, &p.DailyLimitVnd, &p.MonthlyLimitVnd,
		&p.UpdatedBy, &p.UpdatedAt,
	)
	if errors.Is(err, pgx.ErrNoRows) {
		return domain.LimitPolicy{}, domain.ErrLimitNotFound
	}
	if err != nil {
		return domain.LimitPolicy{}, err
	}
	p.TargetType = domain.TargetType(targetType)
	return p, nil
}

func (s *Store) ListLimits(ctx context.Context) ([]domain.LimitPolicy, error) {
	rows, err := s.pool.Query(ctx, `
SELECT id, target_type, target_id, per_transaction_limit, daily_limit, monthly_limit, updated_by, updated_at
FROM limit_policies ORDER BY target_type, target_id`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var out []domain.LimitPolicy
	for rows.Next() {
		var p domain.LimitPolicy
		var tt string
		if err := rows.Scan(&p.ID, &tt, &p.TargetID, &p.PerTransactionLimitVnd, &p.DailyLimitVnd, &p.MonthlyLimitVnd, &p.UpdatedBy, &p.UpdatedAt); err != nil {
			return nil, err
		}
		p.TargetType = domain.TargetType(tt)
		out = append(out, p)
	}
	return out, rows.Err()
}

func (s *Store) UpsertLimit(ctx context.Context, policy domain.LimitPolicy) (domain.LimitPolicy, error) {
	if policy.ID == "" {
		policy.ID = "lim-" + uuid.NewString()
	}
	const q = `
INSERT INTO limit_policies (id, target_type, target_id, per_transaction_limit, daily_limit, monthly_limit, updated_by, updated_at)
VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
ON CONFLICT (target_type, target_id) DO UPDATE SET
    per_transaction_limit = EXCLUDED.per_transaction_limit,
    daily_limit = EXCLUDED.daily_limit,
    monthly_limit = EXCLUDED.monthly_limit,
    updated_by = EXCLUDED.updated_by,
    updated_at = EXCLUDED.updated_at
RETURNING id, updated_at`
	err := s.pool.QueryRow(ctx, q,
		policy.ID, string(policy.TargetType), policy.TargetID,
		policy.PerTransactionLimitVnd, policy.DailyLimitVnd, policy.MonthlyLimitVnd,
		policy.UpdatedBy, time.Now().UTC(),
	).Scan(&policy.ID, &policy.UpdatedAt)
	return policy, err
}

func (s *Store) ListRules(ctx context.Context) ([]domain.DynamicRule, error) {
	return s.queryRules(ctx, `SELECT id, code, name, version, priority, action, score_delta, enabled, published, condition_json, created_by, created_at, published_at FROM risk_rules ORDER BY priority ASC, code ASC, version DESC`)
}

func (s *Store) ListPublishedRules(ctx context.Context) ([]domain.DynamicRule, error) {
	return s.queryRules(ctx, `SELECT id, code, name, version, priority, action, score_delta, enabled, published, condition_json, created_by, created_at, published_at FROM risk_rules WHERE published = TRUE AND enabled = TRUE ORDER BY priority ASC, code ASC, version DESC`)
}

func (s *Store) queryRules(ctx context.Context, q string) ([]domain.DynamicRule, error) {
	rows, err := s.pool.Query(ctx, q)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var out []domain.DynamicRule
	for rows.Next() {
		var r domain.DynamicRule
		var action string
		var condRaw []byte
		if err := rows.Scan(&r.ID, &r.Code, &r.Name, &r.Version, &r.Priority, &action, &r.ScoreDelta, &r.Enabled, &r.Published, &condRaw, &r.CreatedBy, &r.CreatedAt, &r.PublishedAt); err != nil {
			return nil, err
		}
		r.Action = domain.Decision(action)
		cond, err := domain.ParseRuleCondition(condRaw)
		if err != nil {
			return nil, err
		}
		r.Condition = cond
		out = append(out, r)
	}
	return out, rows.Err()
}

func (s *Store) CreateDraftRule(ctx context.Context, rule domain.DynamicRule) (domain.DynamicRule, error) {
	if rule.ID == "" {
		rule.ID = fmt.Sprintf("rule-%s", uuid.NewString())
	}
	condRaw, err := json.Marshal(rule.Condition)
	if err != nil {
		return domain.DynamicRule{}, err
	}
	const q = `
INSERT INTO risk_rules (id, code, name, version, priority, action, score_delta, enabled, published, condition_json, created_by, created_at)
VALUES ($1, $2, $3, $4, $5, $6, $7, $8, FALSE, $9::jsonb, $10, $11)
RETURNING created_at`
	err = s.pool.QueryRow(ctx, q,
		rule.ID, rule.Code, rule.Name, rule.Version, rule.Priority,
		string(rule.Action), rule.ScoreDelta, rule.Enabled, string(condRaw),
		rule.CreatedBy, time.Now().UTC(),
	).Scan(&rule.CreatedAt)
	rule.Published = false
	return rule, err
}

func (s *Store) PublishRule(ctx context.Context, id string) (domain.DynamicRule, error) {
	const q = `
UPDATE risk_rules SET published = TRUE, published_at = NOW()
WHERE id = $1
RETURNING id, code, name, version, priority, action, score_delta, enabled, published, condition_json, created_by, created_at, published_at`
	var r domain.DynamicRule
	var action string
	var condRaw []byte
	err := s.pool.QueryRow(ctx, q, id).Scan(
		&r.ID, &r.Code, &r.Name, &r.Version, &r.Priority, &action, &r.ScoreDelta,
		&r.Enabled, &r.Published, &condRaw, &r.CreatedBy, &r.CreatedAt, &r.PublishedAt,
	)
	if errors.Is(err, pgx.ErrNoRows) {
		return domain.DynamicRule{}, app.ErrRuleNotFound
	}
	if err != nil {
		return domain.DynamicRule{}, err
	}
	r.Action = domain.Decision(action)
	r.Condition, err = domain.ParseRuleCondition(condRaw)
	return r, err
}

func (s *Store) SaveDecision(ctx context.Context, eval domain.RiskEvaluation) error {
	reasonsRaw, err := json.Marshal(eval.ReasonCodes)
	if err != nil {
		reasonsRaw = []byte("[]")
	}
	const q = `
INSERT INTO risk_decisions (
    decision_id, transaction_id, trace_id, user_id, wallet_id, amount_vnd,
    transaction_type, channel, kyc_tier, decision, score, rule_version,
    reason_codes, shadow_mode, fail_open_applied, daily_remaining_vnd, monthly_remaining_vnd, evaluated_at
) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13::jsonb,$14,$15,$16,$17,$18)`
	_, err = s.pool.Exec(ctx, q,
		eval.DecisionID, eval.TransactionID, eval.TraceID, eval.UserID, eval.WalletID, eval.AmountVnd,
		eval.TransactionType, eval.Channel, eval.KycTier, string(eval.Decision), eval.Score, eval.RuleVersion,
		string(reasonsRaw), eval.ShadowMode, eval.FailOpenApplied,
		eval.DailyLimitRemainingVnd, eval.MonthlyLimitRemainingVnd, eval.EvaluatedAt,
	)
	return err
}

func (s *Store) ListDecisions(ctx context.Context, userID, transactionID string, limit int) ([]domain.RiskEvaluation, error) {
	const q = `
SELECT decision_id, transaction_id, trace_id, user_id, wallet_id, amount_vnd,
       transaction_type, channel, kyc_tier, decision, score, rule_version,
       reason_codes, shadow_mode, fail_open_applied, daily_remaining_vnd, monthly_remaining_vnd, evaluated_at
FROM risk_decisions
WHERE ($1 = '' OR user_id = $1)
  AND ($2 = '' OR transaction_id = $2)
ORDER BY evaluated_at DESC
LIMIT $3`
	rows, err := s.pool.Query(ctx, q, userID, transactionID, limit)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var out []domain.RiskEvaluation
	for rows.Next() {
		var d domain.RiskEvaluation
		var dec string
		var reasonsRaw []byte
		if err := rows.Scan(
			&d.DecisionID, &d.TransactionID, &d.TraceID, &d.UserID, &d.WalletID, &d.AmountVnd,
			&d.TransactionType, &d.Channel, &d.KycTier, &dec, &d.Score, &d.RuleVersion,
			&reasonsRaw, &d.ShadowMode, &d.FailOpenApplied, &d.DailyLimitRemainingVnd, &d.MonthlyLimitRemainingVnd, &d.EvaluatedAt,
		); err != nil {
			return nil, err
		}
		d.Decision = domain.Decision(dec)
		_ = json.Unmarshal(reasonsRaw, &d.ReasonCodes)
		out = append(out, d)
	}
	return out, rows.Err()
}

func (s *Store) MarkEventProcessed(ctx context.Context, eventID, topic string) (bool, error) {
	const q = `
INSERT INTO processed_events (event_id, topic)
VALUES ($1, $2)
ON CONFLICT (event_id) DO NOTHING`
	tag, err := s.pool.Exec(ctx, q, eventID, topic)
	if err != nil {
		return false, err
	}
	return tag.RowsAffected() > 0, nil
}
