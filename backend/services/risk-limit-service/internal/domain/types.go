package domain

import "time"

type Decision string

const (
	DecisionApprove Decision = "APPROVE"
	DecisionReview  Decision = "REVIEW"
	DecisionBlock   Decision = "BLOCK"
)

type TargetType string

const (
	TargetUser    TargetType = "USER"
	TargetKycTier TargetType = "KYC_TIER"
	TargetChannel TargetType = "CHANNEL"
	TargetProduct TargetType = "PRODUCT"
)

type LimitPolicy struct {
	ID                     string     `json:"id"`
	TargetType             TargetType `json:"targetType"`
	TargetID               string     `json:"targetId"`
	PerTransactionLimitVnd int64      `json:"perTransactionLimitVnd"`
	DailyLimitVnd          int64      `json:"dailyLimitVnd"`
	MonthlyLimitVnd        int64      `json:"monthlyLimitVnd"`
	UpdatedBy              string     `json:"updatedBy"`
	UpdatedAt              time.Time  `json:"updatedAt"`
}

type RuleCondition struct {
	MinAmountVnd         *int64   `json:"minAmountVnd,omitempty"`
	MaxAmountVnd         *int64   `json:"maxAmountVnd,omitempty"`
	MinTxCount5m         *int64   `json:"minTxCount5m,omitempty"`
	DeviceTrusted        *bool    `json:"deviceTrusted,omitempty"`
	MinPerTxRatioPercent *int64   `json:"minPerTxRatioPercent,omitempty"`
	Channels             []string `json:"channels,omitempty"`
	TransactionTypes     []string `json:"transactionTypes,omitempty"`
	KycTiers             []string `json:"kycTiers,omitempty"`
}

type DynamicRule struct {
	ID          string        `json:"id"`
	Code        string        `json:"code"`
	Name        string        `json:"name"`
	Version     int           `json:"version"`
	Priority    int           `json:"priority"`
	Action      Decision      `json:"action"`
	ScoreDelta  int32         `json:"scoreDelta"`
	Enabled     bool          `json:"enabled"`
	Published   bool          `json:"published"`
	Condition   RuleCondition `json:"condition"`
	CreatedBy   string        `json:"createdBy"`
	CreatedAt   time.Time     `json:"createdAt"`
	PublishedAt *time.Time    `json:"publishedAt,omitempty"`
}

type UsageSnapshot struct {
	DailyUsedVnd   int64 `json:"dailyUsedVnd"`
	MonthlyUsedVnd int64 `json:"monthlyUsedVnd"`
	TxCount5m      int64 `json:"txCount5m"`
}

type RiskInput struct {
	TransactionID   string            `json:"transactionId"`
	TraceID         string            `json:"traceId"`
	UserID          string            `json:"userId"`
	WalletID        string            `json:"walletId"`
	AmountVnd       int64             `json:"amountVnd"`
	Currency        string            `json:"currency"`
	TransactionType string            `json:"transactionType"`
	Channel         string            `json:"channel"`
	KycTier         string            `json:"kycTier"`
	DeviceID        string            `json:"deviceId"`
	DeviceTrusted   bool              `json:"deviceTrusted"`
	CounterpartyID  string            `json:"counterpartyId"`
	ShadowMode      bool              `json:"shadowMode"`
	Metadata        map[string]string `json:"metadata,omitempty"`
}

type RiskEvaluation struct {
	DecisionID                   string    `json:"decisionId"`
	TransactionID                string    `json:"transactionId"`
	TraceID                      string    `json:"traceId"`
	UserID                       string    `json:"userId"`
	WalletID                     string    `json:"walletId"`
	AmountVnd                    int64     `json:"amountVnd"`
	TransactionType              string    `json:"transactionType"`
	Channel                      string    `json:"channel"`
	KycTier                      string    `json:"kycTier"`
	Decision                     Decision  `json:"decision"`
	Score                        int32     `json:"score"`
	RuleVersion                  string    `json:"ruleVersion"`
	ReasonCodes                  []string  `json:"reasonCodes"`
	ShadowMode                   bool      `json:"shadowMode"`
	FailOpenApplied              bool      `json:"failOpenApplied"`
	DailyLimitRemainingVnd       int64     `json:"dailyLimitRemainingVnd"`
	TransactionLimitRemainingVnd int64     `json:"transactionLimitRemainingVnd"`
	MonthlyLimitRemainingVnd     int64     `json:"monthlyLimitRemainingVnd"`
	Message                      string    `json:"message"`
	EvaluatedAt                  time.Time `json:"evaluatedAt"`
}

type PolicyConfig struct {
	ReviewScoreThreshold int32
	BlockScoreThreshold  int32
}

func DefaultPolicyConfig() PolicyConfig {
	return PolicyConfig{
		ReviewScoreThreshold: 50,
		BlockScoreThreshold:  80,
	}
}
