package domain

import (
	"encoding/json"
	"errors"
	"fmt"
	"math"
	"slices"
	"sort"
	"strings"
	"time"

	"github.com/google/uuid"
)

var (
	ErrInvalidAmount     = errors.New("amount_vnd must be positive")
	ErrLimitNotFound     = errors.New("limit policy not found")
	ErrInvalidRuleConfig = errors.New("invalid rule condition")
)

// ParseRuleCondition parses JSON rule condition data safely without floating-point money types.
func ParseRuleCondition(raw []byte) (RuleCondition, error) {
	if len(strings.TrimSpace(string(raw))) == 0 {
		return RuleCondition{}, nil
	}
	var cond RuleCondition
	if err := json.Unmarshal(raw, &cond); err != nil {
		return RuleCondition{}, fmt.Errorf("%w: %v", ErrInvalidRuleConfig, err)
	}
	if cond.MinAmountVnd != nil && *cond.MinAmountVnd < 0 {
		return RuleCondition{}, fmt.Errorf("%w: minAmountVnd < 0", ErrInvalidRuleConfig)
	}
	if cond.MaxAmountVnd != nil && *cond.MaxAmountVnd < 0 {
		return RuleCondition{}, fmt.Errorf("%w: maxAmountVnd < 0", ErrInvalidRuleConfig)
	}
	if cond.MinTxCount5m != nil && *cond.MinTxCount5m < 0 {
		return RuleCondition{}, fmt.Errorf("%w: minTxCount5m < 0", ErrInvalidRuleConfig)
	}
	if cond.MinPerTxRatioPercent != nil && (*cond.MinPerTxRatioPercent < 0 || *cond.MinPerTxRatioPercent > 100) {
		return RuleCondition{}, fmt.Errorf("%w: minPerTxRatioPercent out of [0,100]", ErrInvalidRuleConfig)
	}
	return cond, nil
}

// Evaluate computes a deterministic risk and limit decision for the given transaction input.
func Evaluate(
	input RiskInput,
	limit LimitPolicy,
	usage UsageSnapshot,
	rules []DynamicRule,
	cfg PolicyConfig,
) (RiskEvaluation, error) {
	if input.AmountVnd <= 0 {
		return RiskEvaluation{}, ErrInvalidAmount
	}

	decisionID := uuid.NewString()
	reasonCodes := make([]string, 0)
	decision := DecisionApprove
	var score int32

	// 1. Hard limit checks (fail-closed)
	if limit.PerTransactionLimitVnd > 0 && input.AmountVnd > limit.PerTransactionLimitVnd {
		decision = DecisionBlock
		score += 100
		reasonCodes = append(reasonCodes, "PER_TX_LIMIT_EXCEEDED")
	}

	dailyAfter := safeAdd(usage.DailyUsedVnd, input.AmountVnd)
	if limit.DailyLimitVnd > 0 && dailyAfter > limit.DailyLimitVnd {
		decision = DecisionBlock
		score += 100
		reasonCodes = append(reasonCodes, "DAILY_LIMIT_EXCEEDED")
	}

	monthlyAfter := safeAdd(usage.MonthlyUsedVnd, input.AmountVnd)
	if limit.MonthlyLimitVnd > 0 && monthlyAfter > limit.MonthlyLimitVnd {
		decision = DecisionBlock
		score += 100
		reasonCodes = append(reasonCodes, "MONTHLY_LIMIT_EXCEEDED")
	}

	// 2. Active dynamic rules sorted deterministically by priority -> code -> version
	active := make([]DynamicRule, 0, len(rules))
	maxRuleVersion := 1
	for _, r := range rules {
		if r.Enabled && r.Published {
			active = append(active, r)
			if r.Version > maxRuleVersion {
				maxRuleVersion = r.Version
			}
		}
	}
	sort.Slice(active, func(i, j int) bool {
		if active[i].Priority != active[j].Priority {
			return active[i].Priority < active[j].Priority
		}
		if active[i].Code != active[j].Code {
			return active[i].Code < active[j].Code
		}
		return active[i].Version > active[j].Version
	})

	for _, r := range active {
		if matchesCondition(r.Condition, input, limit, usage) {
			reasonCodes = append(reasonCodes, r.Code)
			score += r.ScoreDelta
			decision = escalate(decision, r.Action)
		}
	}

	if score > 1000 {
		score = 1000
	}
	if score < 0 {
		score = 0
	}

	if cfg.BlockScoreThreshold > 0 && score >= cfg.BlockScoreThreshold {
		decision = escalate(decision, DecisionBlock)
	} else if cfg.ReviewScoreThreshold > 0 && score >= cfg.ReviewScoreThreshold {
		decision = escalate(decision, DecisionReview)
	}

	txRemaining := clampNonNegative(limit.PerTransactionLimitVnd - input.AmountVnd)
	dailyRemaining := clampNonNegative(limit.DailyLimitVnd - dailyAfter)
	monthlyRemaining := clampNonNegative(limit.MonthlyLimitVnd - monthlyAfter)

	return RiskEvaluation{
		DecisionID:                   decisionID,
		TransactionID:                input.TransactionID,
		TraceID:                      input.TraceID,
		UserID:                       input.UserID,
		WalletID:                     input.WalletID,
		AmountVnd:                    input.AmountVnd,
		TransactionType:              input.TransactionType,
		Channel:                      input.Channel,
		KycTier:                      input.KycTier,
		Decision:                     decision,
		Score:                        score,
		RuleVersion:                  fmt.Sprintf("v%d", maxRuleVersion),
		ReasonCodes:                  reasonCodes,
		ShadowMode:                   input.ShadowMode,
		FailOpenApplied:              false,
		DailyLimitRemainingVnd:       dailyRemaining,
		TransactionLimitRemainingVnd: txRemaining,
		MonthlyLimitRemainingVnd:     monthlyRemaining,
		Message:                      decisionMessage(decision, reasonCodes),
		EvaluatedAt:                  time.Now().UTC(),
	}, nil
}

func matchesCondition(c RuleCondition, in RiskInput, limit LimitPolicy, usage UsageSnapshot) bool {
	if c.MinAmountVnd != nil && in.AmountVnd < *c.MinAmountVnd {
		return false
	}
	if c.MaxAmountVnd != nil && in.AmountVnd > *c.MaxAmountVnd {
		return false
	}
	if c.MinTxCount5m != nil && usage.TxCount5m < *c.MinTxCount5m {
		return false
	}
	if c.DeviceTrusted != nil && in.DeviceTrusted != *c.DeviceTrusted {
		return false
	}
	if c.MinPerTxRatioPercent != nil {
		if limit.PerTransactionLimitVnd <= 0 {
			return false
		}
		if !exceedsPercentRatio(in.AmountVnd, limit.PerTransactionLimitVnd, *c.MinPerTxRatioPercent) {
			return false
		}
	}
	if len(c.Channels) > 0 && !containsFold(c.Channels, in.Channel) {
		return false
	}
	if len(c.TransactionTypes) > 0 && !containsFold(c.TransactionTypes, in.TransactionType) {
		return false
	}
	if len(c.KycTiers) > 0 && !containsFold(c.KycTiers, in.KycTier) {
		return false
	}
	return true
}

func exceedsPercentRatio(amount, limit, ratioPct int64) bool {
	if ratioPct <= 0 {
		return true
	}
	// Overflow-safe integer comparison: amount * 100 >= limit * ratioPct
	if amount <= math.MaxInt64/100 && limit <= math.MaxInt64/ratioPct {
		return amount*100 >= limit*ratioPct
	}
	return amount >= (limit/100)*ratioPct
}

func containsFold(items []string, target string) bool {
	return slices.ContainsFunc(items, func(s string) bool {
		return strings.EqualFold(strings.TrimSpace(s), strings.TrimSpace(target))
	})
}

func escalate(cur, next Decision) Decision {
	rank := func(d Decision) int {
		switch d {
		case DecisionBlock:
			return 3
		case DecisionReview:
			return 2
		case DecisionApprove:
			return 1
		default:
			return 0
		}
	}
	if rank(next) > rank(cur) {
		return next
	}
	return cur
}

func safeAdd(a, b int64) int64 {
	if a > math.MaxInt64-b {
		return math.MaxInt64
	}
	return a + b
}

func clampNonNegative(v int64) int64 {
	if v < 0 {
		return 0
	}
	return v
}

func decisionMessage(d Decision, reasons []string) string {
	if len(reasons) == 0 {
		return string(d)
	}
	return fmt.Sprintf("%s (%s)", d, strings.Join(reasons, ","))
}
