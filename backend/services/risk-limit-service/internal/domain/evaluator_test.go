package domain_test

import (
	"encoding/json"
	"os"
	"path/filepath"
	"testing"

	"github.com/senhong/core-banking/risk-limit-service/internal/domain"
	"github.com/stretchr/testify/require"
)

type riskVectorFile struct {
	Defaults struct {
		KycTierLimitsVnd map[string]struct {
			PerTx   int64 `json:"perTx"`
			Daily   int64 `json:"daily"`
			Monthly int64 `json:"monthly"`
		} `json:"kycTierLimitsVnd"`
		VelocityRules struct {
			MaxTxPer5Min         int64 `json:"maxTxPer5Min"`
			ReviewScoreThreshold int32 `json:"reviewScoreThreshold"`
			BlockScoreThreshold  int32 `json:"blockScoreThreshold"`
		} `json:"velocityRules"`
	} `json:"defaults"`
	Cases []struct {
		ID    string `json:"id"`
		Input struct {
			KycTier         string `json:"kycTier"`
			TransactionType string `json:"transactionType"`
			Channel         string `json:"channel"`
			AmountVnd       int64  `json:"amountVnd"`
			DailyUsedVnd    int64  `json:"dailyUsedVnd"`
			MonthlyUsedVnd  int64  `json:"monthlyUsedVnd"`
			TxCountLast5Min int64  `json:"txCountLast5Min"`
			DeviceTrusted   bool   `json:"deviceTrusted"`
			ShadowMode      bool   `json:"shadowMode"`
		} `json:"input"`
		Expected struct {
			Decision               string   `json:"decision"`
			ReasonCodes            []string `json:"reasonCodes"`
			DailyRemainingAfterVnd *int64   `json:"dailyRemainingAfterVnd"`
		} `json:"expected"`
	} `json:"cases"`
}

func defaultTestRules(t *testing.T) []domain.DynamicRule {
	t.Helper()
	velCond, err := domain.ParseRuleCondition([]byte(`{"minTxCount5m": 5}`))
	require.NoError(t, err)
	devCond, err := domain.ParseRuleCondition([]byte(`{"deviceTrusted": false, "minPerTxRatioPercent": 50}`))
	require.NoError(t, err)

	return []domain.DynamicRule{
		{
			ID:         "r-vel",
			Code:       "VELOCITY_5M_EXCEEDED",
			Version:    1,
			Priority:   10,
			Action:     domain.DecisionReview,
			ScoreDelta: 55,
			Enabled:    true,
			Published:  true,
			Condition:  velCond,
		},
		{
			ID:         "r-dev",
			Code:       "UNTRUSTED_DEVICE_HIGH_VALUE",
			Version:    1,
			Priority:   20,
			Action:     domain.DecisionReview,
			ScoreDelta: 60,
			Enabled:    true,
			Published:  true,
			Condition:  devCond,
		},
	}
}

func TestSharedRiskVectors(t *testing.T) {
	vecPath := filepath.Join("..", "..", "..", "..", "..", "contracts", "testdata", "risk", "risk_vectors.v1.json")
	raw, err := os.ReadFile(vecPath)
	require.NoError(t, err)

	var vf riskVectorFile
	require.NoError(t, json.Unmarshal(raw, &vf))
	require.NotEmpty(t, vf.Cases)

	rules := defaultTestRules(t)
	cfg := domain.PolicyConfig{
		ReviewScoreThreshold: vf.Defaults.VelocityRules.ReviewScoreThreshold,
		BlockScoreThreshold:  vf.Defaults.VelocityRules.BlockScoreThreshold,
	}

	for _, tc := range vf.Cases {
		t.Run(tc.ID, func(t *testing.T) {
			limDef, ok := vf.Defaults.KycTierLimitsVnd[tc.Input.KycTier]
			require.True(t, ok)

			limit := domain.LimitPolicy{
				TargetType:             domain.TargetKycTier,
				TargetID:               tc.Input.KycTier,
				PerTransactionLimitVnd: limDef.PerTx,
				DailyLimitVnd:          limDef.Daily,
				MonthlyLimitVnd:        limDef.Monthly,
			}
			usage := domain.UsageSnapshot{
				DailyUsedVnd:   tc.Input.DailyUsedVnd,
				MonthlyUsedVnd: tc.Input.MonthlyUsedVnd,
				TxCount5m:      tc.Input.TxCountLast5Min,
			}
			in := domain.RiskInput{
				TransactionID:   "tx-" + tc.ID,
				TraceID:         "trace-" + tc.ID,
				UserID:          "user-1",
				WalletID:        "wallet-1",
				AmountVnd:       tc.Input.AmountVnd,
				Currency:        "VND",
				TransactionType: tc.Input.TransactionType,
				Channel:         tc.Input.Channel,
				KycTier:         tc.Input.KycTier,
				DeviceTrusted:   tc.Input.DeviceTrusted,
				ShadowMode:      tc.Input.ShadowMode,
			}

			got, evalErr := domain.Evaluate(in, limit, usage, rules, cfg)
			require.NoError(t, evalErr)
			require.Equal(t, domain.Decision(tc.Expected.Decision), got.Decision)
			require.Equal(t, tc.Expected.ReasonCodes, got.ReasonCodes)
			if tc.Expected.DailyRemainingAfterVnd != nil {
				require.Equal(t, *tc.Expected.DailyRemainingAfterVnd, got.DailyLimitRemainingVnd)
			}
		})
	}
}

func TestEvaluateEdgeCasesAndDynamicRules(t *testing.T) {
	limit := domain.LimitPolicy{
		TargetType:             domain.TargetKycTier,
		TargetID:               "TIER_2",
		PerTransactionLimitVnd: 50_000_000,
		DailyLimitVnd:          50_000_000,
		MonthlyLimitVnd:        100_000_000,
	}

	t.Run("rejects non-positive amount", func(t *testing.T) {
		_, err := domain.Evaluate(domain.RiskInput{AmountVnd: 0}, limit, domain.UsageSnapshot{}, nil, domain.DefaultPolicyConfig())
		require.ErrorIs(t, err, domain.ErrInvalidAmount)
	})

	t.Run("monthly limit exceeded blocks fail-closed", func(t *testing.T) {
		got, err := domain.Evaluate(
			domain.RiskInput{TransactionID: "tx-m", UserID: "u1", AmountVnd: 10_000_000, KycTier: "TIER_2"},
			limit,
			domain.UsageSnapshot{DailyUsedVnd: 0, MonthlyUsedVnd: 95_000_000},
			nil,
			domain.DefaultPolicyConfig(),
		)
		require.NoError(t, err)
		require.Equal(t, domain.DecisionBlock, got.Decision)
		require.Contains(t, got.ReasonCodes, "MONTHLY_LIMIT_EXCEEDED")
	})

	t.Run("dynamic hot-reloaded rule triggers without code change", func(t *testing.T) {
		cond, err := domain.ParseRuleCondition([]byte(`{"minAmountVnd": 20000000, "channels": ["CARD_ECOM"]}`))
		require.NoError(t, err)
		rules := []domain.DynamicRule{
			{
				ID:         "r-ecom",
				Code:       "HIGH_VALUE_ECOM_BLOCK",
				Version:    3,
				Priority:   5,
				Action:     domain.DecisionBlock,
				ScoreDelta: 90,
				Enabled:    true,
				Published:  true,
				Condition:  cond,
			},
			{
				ID:         "r-disabled",
				Code:       "DISABLED_RULE",
				Version:    1,
				Priority:   1,
				Action:     domain.DecisionBlock,
				ScoreDelta: 100,
				Enabled:    false,
				Published:  true,
				Condition:  domain.RuleCondition{},
			},
		}
		got, evalErr := domain.Evaluate(
			domain.RiskInput{TransactionID: "tx-dyn", UserID: "u1", AmountVnd: 25_000_000, Channel: "CARD_ECOM", KycTier: "TIER_2", DeviceTrusted: true},
			limit,
			domain.UsageSnapshot{},
			rules,
			domain.DefaultPolicyConfig(),
		)
		require.NoError(t, evalErr)
		require.Equal(t, domain.DecisionBlock, got.Decision)
		require.Equal(t, []string{"HIGH_VALUE_ECOM_BLOCK"}, got.ReasonCodes)
		require.Contains(t, got.RuleVersion, "v3")
	})
}
