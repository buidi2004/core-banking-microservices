package domain_test

import (
	"testing"

	"github.com/senhong/core-banking/risk-limit-service/internal/domain"
)

func FuzzParseRuleConditionAndEvaluate(f *testing.F) {
	f.Add([]byte(`{"minAmountVnd": 1000000, "channels": ["APP"]}`), int64(2000000), int64(1000000))
	f.Add([]byte(`{"deviceTrusted": false, "minPerTxRatioPercent": 50}`), int64(25000000), int64(0))
	f.Add([]byte(`{invalid-json`), int64(500000), int64(0))

	f.Fuzz(func(t *testing.T, raw []byte, amount int64, dailyUsed int64) {
		cond, err := domain.ParseRuleCondition(raw)
		if err != nil {
			return
		}
		if amount <= 0 || dailyUsed < 0 {
			return
		}
		limit := domain.LimitPolicy{
			TargetType:             domain.TargetKycTier,
			TargetID:               "TIER_2",
			PerTransactionLimitVnd: 50_000_000,
			DailyLimitVnd:          50_000_000,
			MonthlyLimitVnd:        300_000_000,
		}
		usage := domain.UsageSnapshot{DailyUsedVnd: dailyUsed, MonthlyUsedVnd: dailyUsed}
		rules := []domain.DynamicRule{
			{Code: "FUZZ_RULE", Version: 1, Priority: 1, Action: domain.DecisionReview, ScoreDelta: 50, Enabled: true, Published: true, Condition: cond},
		}
		in := domain.RiskInput{TransactionID: "fuzz-tx", UserID: "fuzz-u", AmountVnd: amount, Channel: "APP", KycTier: "TIER_2"}
		r1, err1 := domain.Evaluate(in, limit, usage, rules, domain.DefaultPolicyConfig())
		r2, err2 := domain.Evaluate(in, limit, usage, rules, domain.DefaultPolicyConfig())
		if err1 != nil || err2 != nil {
			return
		}
		if r1.Decision != r2.Decision || r1.Score != r2.Score {
			t.Fatalf("non-deterministic evaluation: %+v vs %+v", r1, r2)
		}
	})
}
