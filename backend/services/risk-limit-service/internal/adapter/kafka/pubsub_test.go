package kafkaadapter_test

import (
	"encoding/json"
	"testing"
	"time"

	kafkaadapter "github.com/senhong/core-banking/risk-limit-service/internal/adapter/kafka"
	"github.com/senhong/core-banking/risk-limit-service/internal/domain"
	"github.com/stretchr/testify/require"
)

func TestBuildEnvelopes_MatchContractFields(t *testing.T) {
	eval := domain.RiskEvaluation{
		DecisionID:      "dec-1",
		TransactionID:   "tx-1",
		TraceID:         "trace-1",
		UserID:          "u-1",
		WalletID:        "w-1",
		AmountVnd:       1_500_000,
		TransactionType: "TRANSFER",
		Channel:         "APP",
		Decision:        domain.DecisionApprove,
		Score:           0,
		RuleVersion:     "v1",
		ReasonCodes:     []string{},
		ShadowMode:      false,
		FailOpenApplied: false,
		EvaluatedAt:     time.Now().UTC(),
	}

	env, err := kafkaadapter.BuildRiskDecisionEnvelope(eval)
	require.NoError(t, err)
	raw, err := json.Marshal(env)
	require.NoError(t, err)

	var m map[string]any
	require.NoError(t, json.Unmarshal(raw, &m))
	require.Equal(t, "risk-limit-service", m["producerService"])
	require.Equal(t, kafkaadapter.TopicRiskDecision, m["topic"])
	payload := m["payload"].(map[string]any)
	require.Equal(t, "1500000", payload["amountVnd"])
	require.Equal(t, "APPROVE", payload["decision"])

	limEnv, err := kafkaadapter.BuildLimitChangedEnvelope(domain.LimitPolicy{
		TargetType:             domain.TargetKycTier,
		TargetID:               "TIER_2",
		PerTransactionLimitVnd: 50_000_000,
		DailyLimitVnd:          50_000_000,
		MonthlyLimitVnd:        300_000_000,
		UpdatedBy:              "admin1",
		UpdatedAt:              time.Now().UTC(),
	}, "policy adjustment")
	require.NoError(t, err)
	require.Equal(t, kafkaadapter.TopicRiskLimitChanged, limEnv.Topic)
}
