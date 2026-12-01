package kafkaadapter

import (
	"context"
	"encoding/json"
	"log"
	"strconv"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/senhong/core-banking/risk-limit-service/internal/domain"
	"github.com/twmb/franz-go/pkg/kgo"
)

const (
	TopicRiskDecision     = "banking.risk.decision.v1"
	TopicRiskLimitChanged = "banking.risk.limit-changed.v1"
	TopicPaymentLifecycle = "banking.payment.transaction-lifecycle.v1"
	producerServiceName   = "risk-limit-service"
)

type Envelope struct {
	EventID         string      `json:"eventId"`
	TraceID         string      `json:"traceId"`
	Timestamp       string      `json:"timestamp"`
	ProducerService string      `json:"producerService"`
	Topic           string      `json:"topic"`
	Payload         interface{} `json:"payload"`
}

type RiskDecisionPayload struct {
	DecisionID      string   `json:"decisionId"`
	TransactionID   string   `json:"transactionId"`
	UserID          string   `json:"userId"`
	WalletID        string   `json:"walletId"`
	AmountVnd       string   `json:"amountVnd"`
	TransactionType string   `json:"transactionType"`
	Channel         string   `json:"channel,omitempty"`
	Decision        string   `json:"decision"`
	Score           int32    `json:"score"`
	RuleVersion     string   `json:"ruleVersion"`
	ReasonCodes     []string `json:"reasonCodes"`
	ShadowMode      bool     `json:"shadowMode"`
	FailOpenApplied bool     `json:"failOpenApplied"`
	EvaluatedAt     string   `json:"evaluatedAt"`
}

type LimitChangedPayload struct {
	TargetType             string  `json:"targetType"`
	TargetID               string  `json:"targetId"`
	PerTransactionLimitVnd string  `json:"perTransactionLimitVnd"`
	DailyLimitVnd          string  `json:"dailyLimitVnd"`
	MonthlyLimitVnd        string  `json:"monthlyLimitVnd"`
	ChangedBy              string  `json:"changedBy"`
	Reason                 *string `json:"reason,omitempty"`
	ChangedAt              string  `json:"changedAt"`
}

func BuildRiskDecisionEnvelope(eval domain.RiskEvaluation) (Envelope, error) {
	traceID := eval.TraceID
	if traceID == "" {
		traceID = uuid.NewString()
	}
	txID := eval.TransactionID
	if txID == "" {
		txID = eval.DecisionID
	}
	userID := eval.UserID
	if userID == "" {
		userID = "unknown"
	}
	txType := eval.TransactionType
	if txType == "" {
		txType = "TRANSFER"
	}
	reasons := eval.ReasonCodes
	if reasons == nil {
		reasons = []string{}
	}
	evalAt := eval.EvaluatedAt
	if evalAt.IsZero() {
		evalAt = time.Now().UTC()
	}
	ruleVer := eval.RuleVersion
	if ruleVer == "" {
		ruleVer = "v1"
	}

	return Envelope{
		EventID:         uuid.NewString(),
		TraceID:         traceID,
		Timestamp:       time.Now().UTC().Format(time.RFC3339Nano),
		ProducerService: producerServiceName,
		Topic:           TopicRiskDecision,
		Payload: RiskDecisionPayload{
			DecisionID:      eval.DecisionID,
			TransactionID:   txID,
			UserID:          userID,
			WalletID:        eval.WalletID,
			AmountVnd:       strconv.FormatInt(eval.AmountVnd, 10),
			TransactionType: txType,
			Channel:         eval.Channel,
			Decision:        string(eval.Decision),
			Score:           eval.Score,
			RuleVersion:     ruleVer,
			ReasonCodes:     reasons,
			ShadowMode:      eval.ShadowMode,
			FailOpenApplied: eval.FailOpenApplied,
			EvaluatedAt:     evalAt.UTC().Format(time.RFC3339Nano),
		},
	}, nil
}

func BuildLimitChangedEnvelope(policy domain.LimitPolicy, reason string) (Envelope, error) {
	var reasonPtr *string
	if reason != "" {
		reasonPtr = &reason
	}
	changedBy := policy.UpdatedBy
	if changedBy == "" {
		changedBy = "admin"
	}
	changedAt := policy.UpdatedAt
	if changedAt.IsZero() {
		changedAt = time.Now().UTC()
	}
	return Envelope{
		EventID:         uuid.NewString(),
		TraceID:         uuid.NewString(),
		Timestamp:       time.Now().UTC().Format(time.RFC3339Nano),
		ProducerService: producerServiceName,
		Topic:           TopicRiskLimitChanged,
		Payload: LimitChangedPayload{
			TargetType:             string(policy.TargetType),
			TargetID:               policy.TargetID,
			PerTransactionLimitVnd: strconv.FormatInt(policy.PerTransactionLimitVnd, 10),
			DailyLimitVnd:          strconv.FormatInt(policy.DailyLimitVnd, 10),
			MonthlyLimitVnd:        strconv.FormatInt(policy.MonthlyLimitVnd, 10),
			ChangedBy:              changedBy,
			Reason:                 reasonPtr,
			ChangedAt:              changedAt.UTC().Format(time.RFC3339Nano),
		},
	}, nil
}

type FranzPublisher struct {
	client *kgo.Client
}

func NewFranzPublisher(brokers []string) (*FranzPublisher, error) {
	client, err := kgo.NewClient(
		kgo.SeedBrokers(brokers...),
		kgo.AllowAutoTopicCreation(),
	)
	if err != nil {
		return nil, err
	}
	return &FranzPublisher{client: client}, nil
}

func (p *FranzPublisher) Close() {
	if p != nil && p.client != nil {
		p.client.Close()
	}
}

func (p *FranzPublisher) PublishRiskDecision(ctx context.Context, eval domain.RiskEvaluation) error {
	env, err := BuildRiskDecisionEnvelope(eval)
	if err != nil {
		return err
	}
	return p.produce(ctx, TopicRiskDecision, eval.TransactionID, env)
}

func (p *FranzPublisher) PublishLimitChanged(ctx context.Context, policy domain.LimitPolicy, reason string) error {
	env, err := BuildLimitChangedEnvelope(policy, reason)
	if err != nil {
		return err
	}
	return p.produce(ctx, TopicRiskLimitChanged, policy.TargetID, env)
}

func (p *FranzPublisher) produce(ctx context.Context, topic, key string, env Envelope) error {
	raw, err := json.Marshal(env)
	if err != nil {
		return err
	}
	rec := &kgo.Record{
		Topic: topic,
		Key:   []byte(key),
		Value: raw,
	}
	res := p.client.ProduceSync(ctx, rec)
	return res.FirstErr()
}

type NoopPublisher struct{}

func (NoopPublisher) PublishRiskDecision(context.Context, domain.RiskEvaluation) error { return nil }
func (NoopPublisher) PublishLimitChanged(context.Context, domain.LimitPolicy, string) error {
	return nil
}

type LifecycleHandler func(ctx context.Context, eventID, topic, userID string, amountVnd int64, status string) error

func RunLifecycleConsumer(ctx context.Context, brokers []string, groupID string, handler LifecycleHandler) {
	client, err := kgo.NewClient(
		kgo.SeedBrokers(brokers...),
		kgo.ConsumerGroup(groupID),
		kgo.ConsumeTopics(TopicPaymentLifecycle),
		kgo.ConsumeResetOffset(kgo.NewOffset().AtEnd()),
	)
	if err != nil {
		log.Printf("kafka consumer init failed (running without consumer): %v", err)
		return
	}
	defer client.Close()

	for {
		if ctx.Err() != nil {
			return
		}
		fetches := client.PollFetches(ctx)
		if fetches.IsClientClosed() {
			return
		}
		fetches.EachError(func(topic string, partition int32, err error) {
			if ctx.Err() == nil {
				log.Printf("kafka fetch error topic=%s partition=%d: %v", topic, partition, err)
			}
		})
		fetches.EachRecord(func(rec *kgo.Record) {
			var parsed struct {
				EventID string `json:"eventId"`
				Payload struct {
					Status         string      `json:"status"`
					SourceWalletID string      `json:"sourceWalletId"`
					Amount         json.Number `json:"amount"`
				} `json:"payload"`
			}
			if err := json.Unmarshal(rec.Value, &parsed); err != nil || parsed.EventID == "" || parsed.Payload.SourceWalletID == "" {
				return
			}
			amt, err := parsed.Payload.Amount.Int64()
			if err != nil {
				intPart := strings.SplitN(strings.TrimSpace(parsed.Payload.Amount.String()), ".", 2)[0]
				parsedAmt, perr := strconv.ParseInt(intPart, 10, 64)
				if perr != nil {
					return
				}
				amt = parsedAmt
			}
			_ = handler(ctx, parsed.EventID, rec.Topic, parsed.Payload.SourceWalletID, amt, parsed.Payload.Status)
		})
	}
}
