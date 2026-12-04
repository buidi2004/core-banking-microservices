package kafkaadapter

import (
	"context"
	"encoding/json"
	"log"
	"strconv"
	"time"

	"github.com/google/uuid"
	"github.com/senhong/core-banking/card-service/internal/domain"
	"github.com/twmb/franz-go/pkg/kgo"
)

const (
	TopicCardAuthorized    = "banking.card.authorized.v1"
	TopicCardDeclined      = "banking.card.declined.v1"
	TopicCardStatusChanged = "banking.card.status-changed.v1"
	producerServiceName    = "card-service"
)

type Envelope struct {
	EventID         string `json:"eventId"`
	TraceID         string `json:"traceId"`
	Timestamp       string `json:"timestamp"`
	ProducerService string `json:"producerService"`
	Topic           string `json:"topic"`
	Payload         any    `json:"payload"`
}

type CardAuthorizationPayload struct {
	AuthorizationID     string  `json:"authorizationId"`
	CardID              string  `json:"cardId"`
	UserID              string  `json:"userId"`
	MaskedPAN           string  `json:"maskedPan"`
	MTI                 string  `json:"mti"`
	AmountVnd           string  `json:"amountVnd"`
	Currency            string  `json:"currency"`
	Channel             string  `json:"channel"`
	MerchantID          *string `json:"merchantId"`
	MCC                 *string `json:"mcc"`
	Approved            bool    `json:"approved"`
	ISOResponseCode     string  `json:"isoResponseCode"`
	AuthCode            *string `json:"authCode"`
	DeclineReason       *string `json:"declineReason"`
	WalletReservationID *string `json:"walletReservationId"`
	RRN                 string  `json:"rrn"`
	STAN                string  `json:"stan"`
	AuthorizedAt        string  `json:"authorizedAt"`
}

type CardStatusChangedPayload struct {
	CardID         string  `json:"cardId"`
	UserID         string  `json:"userId"`
	PreviousStatus string  `json:"previousStatus"`
	NewStatus      string  `json:"newStatus"`
	ChangedBy      string  `json:"changedBy"`
	Reason         *string `json:"reason"`
	ChangedAt      string  `json:"changedAt"`
}

func BuildStatusChangedEnvelope(card domain.Card, prevStatus, newStatus, changedBy string, reason *string, at time.Time) Envelope {
	return Envelope{
		EventID:         uuid.NewString(),
		TraceID:         uuid.NewString(),
		Timestamp:       at.UTC().Format(time.RFC3339Nano),
		ProducerService: producerServiceName,
		Topic:           TopicCardStatusChanged,
		Payload: CardStatusChangedPayload{
			CardID:         card.ID,
			UserID:         card.UserID,
			PreviousStatus: prevStatus,
			NewStatus:      newStatus,
			ChangedBy:      changedBy,
			Reason:         reason,
			ChangedAt:      at.UTC().Format(time.RFC3339Nano),
		},
	}
}

func BuildAuthorizationEnvelope(card domain.Card, req domain.AuthorizeRequest, dec domain.AuthorizeDecision, at time.Time) Envelope {
	topic := TopicCardDeclined
	if dec.Approved {
		topic = TopicCardAuthorized
	}
	var merch, mcc *string
	if req.MerchantID != "" {
		m := req.MerchantID
		merch = &m
	}
	if req.MCC != "" {
		c := req.MCC
		mcc = &c
	}
	traceID := req.TraceID
	if traceID == "" {
		traceID = uuid.NewString()
	}
	return Envelope{
		EventID:         uuid.NewString(),
		TraceID:         traceID,
		Timestamp:       at.UTC().Format(time.RFC3339Nano),
		ProducerService: producerServiceName,
		Topic:           topic,
		Payload: CardAuthorizationPayload{
			AuthorizationID:     dec.AuthorizationID,
			CardID:              card.ID,
			UserID:              card.UserID,
			MaskedPAN:           card.MaskedNumber,
			MTI:                 req.MTI,
			AmountVnd:           strconv.FormatInt(req.AmountVnd, 10),
			Currency:            req.Currency,
			Channel:             string(req.Channel),
			MerchantID:          merch,
			MCC:                 mcc,
			Approved:            dec.Approved,
			ISOResponseCode:     dec.ISOResponseCode,
			AuthCode:            dec.AuthCode,
			DeclineReason:       dec.DeclineReason,
			WalletReservationID: dec.WalletReservationID,
			RRN:                 req.RRN,
			STAN:                req.STAN,
			AuthorizedAt:        at.UTC().Format(time.RFC3339Nano),
		},
	}
}

type NoopPublisher struct{}

func (NoopPublisher) PublishStatusChanged(context.Context, domain.Card, string, string, string, *string, time.Time) {
}
func (NoopPublisher) PublishAuthorization(context.Context, domain.Card, domain.AuthorizeRequest, domain.AuthorizeDecision, time.Time) {
}

type FranzPublisher struct {
	client *kgo.Client
}

func NewFranzPublisher(brokers []string) (*FranzPublisher, error) {
	cl, err := kgo.NewClient(
		kgo.SeedBrokers(brokers...),
		kgo.AllowAutoTopicCreation(),
		kgo.ProducerBatchCompression(kgo.NoCompression()),
	)
	if err != nil {
		return nil, err
	}
	return &FranzPublisher{client: cl}, nil
}

func (p *FranzPublisher) Close() {
	if p.client != nil {
		p.client.Close()
	}
}

func (p *FranzPublisher) PublishStatusChanged(ctx context.Context, card domain.Card, prevStatus, newStatus, changedBy string, reason *string, at time.Time) {
	env := BuildStatusChangedEnvelope(card, prevStatus, newStatus, changedBy, reason, at)
	p.publish(ctx, TopicCardStatusChanged, card.ID, env)
}

func (p *FranzPublisher) PublishAuthorization(ctx context.Context, card domain.Card, req domain.AuthorizeRequest, dec domain.AuthorizeDecision, at time.Time) {
	env := BuildAuthorizationEnvelope(card, req, dec, at)
	p.publish(ctx, env.Topic, card.ID, env)
}

func (p *FranzPublisher) publish(_ context.Context, topic, key string, env Envelope) {
	raw, err := json.Marshal(env)
	if err != nil {
		log.Printf("card kafka marshal error: %v", err)
		return
	}
	pubCtx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	p.client.Produce(pubCtx, &kgo.Record{
		Topic: topic,
		Key:   []byte(key),
		Value: raw,
	}, func(_ *kgo.Record, err error) {
		defer cancel()
		if err != nil {
			log.Printf("card kafka produce error topic=%s: %v", topic, err)
		}
	})
}
