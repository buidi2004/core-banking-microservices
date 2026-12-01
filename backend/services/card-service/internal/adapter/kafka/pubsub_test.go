package kafkaadapter_test

import (
	"testing"
	"time"

	kafkaadapter "github.com/senhong/core-banking/card-service/internal/adapter/kafka"
	"github.com/senhong/core-banking/card-service/internal/domain"
	"github.com/stretchr/testify/require"
)

func TestBuildEnvelopes_ConformToContracts(t *testing.T) {
	now := time.Date(2026, 11, 30, 12, 0, 0, 0, time.UTC)
	card := domain.Card{
		ID:           "card-1",
		UserID:       "user-1",
		MaskedNumber: "•••• •••• •••• 5671",
	}

	stEnv := kafkaadapter.BuildStatusChangedEnvelope(card, "ACTIVE", "LOCKED", "teller1", nil, now)
	require.Equal(t, kafkaadapter.TopicCardStatusChanged, stEnv.Topic)
	require.Equal(t, "card-service", stEnv.ProducerService)
	stPayload, ok := stEnv.Payload.(kafkaadapter.CardStatusChangedPayload)
	require.True(t, ok)
	require.Equal(t, "LOCKED", stPayload.NewStatus)

	authCode := "A1B2C3"
	authEnv := kafkaadapter.BuildAuthorizationEnvelope(
		card,
		domain.AuthorizeRequest{
			MTI:        "0100",
			AmountVnd:  250_000,
			Currency:   "VND",
			Channel:    domain.ChannelECOM,
			MerchantID: "m-1",
			MCC:        "5411",
			STAN:       "000123",
			RRN:        "RRN000123",
		},
		domain.AuthorizeDecision{
			AuthorizationID: "auth-1",
			Approved:        true,
			ISOResponseCode: "00",
			AuthCode:        &authCode,
		},
		now,
	)
	require.Equal(t, kafkaadapter.TopicCardAuthorized, authEnv.Topic)
	authPayload, ok := authEnv.Payload.(kafkaadapter.CardAuthorizationPayload)
	require.True(t, ok)
	require.Equal(t, "250000", authPayload.AmountVnd)
	require.True(t, authPayload.Approved)
}
