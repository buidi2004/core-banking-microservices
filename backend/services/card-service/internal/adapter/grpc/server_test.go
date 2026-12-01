package grpcadapter_test

import (
	"context"
	"testing"

	cardv1 "github.com/senhong/core-banking/card-service/gen/card/v1"
	grpcadapter "github.com/senhong/core-banking/card-service/internal/adapter/grpc"
	"github.com/senhong/core-banking/card-service/internal/app"
	"github.com/senhong/core-banking/card-service/internal/domain"
	"github.com/stretchr/testify/require"
)

type grpcMemRepo struct {
	cards map[string]domain.Card
	auths map[string]domain.AuthorizeDecision
}

func (m *grpcMemRepo) ListByUserID(_ context.Context, uid string) ([]domain.Card, error) {
	var out []domain.Card
	for _, c := range m.cards {
		if c.UserID == uid {
			out = append(out, c)
		}
	}
	return out, nil
}
func (m *grpcMemRepo) ListAll(context.Context, int) ([]domain.Card, error) { return nil, nil }
func (m *grpcMemRepo) FindByID(_ context.Context, id string) (domain.Card, error) {
	c, ok := m.cards[id]
	if !ok {
		return domain.Card{}, domain.ErrCardNotFound
	}
	return c, nil
}
func (m *grpcMemRepo) FindByIDAndUser(_ context.Context, id, uid string) (domain.Card, error) {
	c, ok := m.cards[id]
	if !ok || c.UserID != uid {
		return domain.Card{}, domain.ErrCardNotFound
	}
	return c, nil
}
func (m *grpcMemRepo) CreateCards(_ context.Context, cards []domain.Card) ([]domain.Card, error) {
	for _, c := range cards {
		m.cards[c.ID] = c
	}
	return cards, nil
}
func (m *grpcMemRepo) SaveCard(_ context.Context, card domain.Card) (domain.Card, error) {
	m.cards[card.ID] = card
	return card, nil
}
func (m *grpcMemRepo) FindAuthByIdempotencyKey(_ context.Context, k string) (domain.AuthorizeDecision, bool, error) {
	d, ok := m.auths[k]
	return d, ok, nil
}
func (m *grpcMemRepo) ApplyAuthorization(_ context.Context, card domain.Card, req domain.AuthorizeRequest, dec domain.AuthorizeDecision) error {
	m.cards[card.ID] = card
	if req.IdempotencyKey != "" {
		m.auths[req.IdempotencyKey] = dec
	}
	return nil
}
func (m *grpcMemRepo) ReverseAuthorization(_ context.Context, cardID, _, _ string, amountVnd int64) (bool, error) {
	c, ok := m.cards[cardID]
	if !ok {
		return false, domain.ErrCardNotFound
	}
	c.Available += amountVnd
	m.cards[cardID] = c
	return true, nil
}

func TestGrpcServer_AuthorizeAndReverse(t *testing.T) {
	repo := &grpcMemRepo{
		cards: map[string]domain.Card{
			"c-1": {
				ID:            "c-1",
				UserID:        "u-1",
				Status:        "ACTIVE",
				OnlinePayment: true,
				IntlPayment:   true,
				Contactless:   true,
				AtmWithdraw:   true,
				Limit:         5_000_000,
				Available:     5_000_000,
			},
		},
		auths: map[string]domain.AuthorizeDecision{},
	}
	srv := grpcadapter.NewServer(app.NewCardService(repo, nil))
	ctx := context.Background()

	resp, err := srv.AuthorizeCardTransaction(ctx, &cardv1.AuthorizeCardTransactionRequest{
		IdempotencyKey:           "grpc-idem-1",
		CardId:                   "c-1",
		UserId:                   "u-1",
		AmountVnd:                1_000_000,
		Channel:                  cardv1.CardAuthChannel_CARD_AUTH_CHANNEL_ECOM,
		Stan:                     "111111",
		RetrievalReferenceNumber: "RRN111111",
	})
	require.NoError(t, err)
	require.True(t, resp.GetApproved())
	require.Equal(t, "00", resp.GetIsoResponseCode())
	require.Equal(t, int64(4_000_000), resp.GetAvailableLimitAfterVnd())

	rev, err := srv.ReverseCardAuthorization(ctx, &cardv1.ReverseCardAuthorizationRequest{
		CardId:                           "c-1",
		OriginalRetrievalReferenceNumber: "RRN111111",
		OriginalStan:                     "111111",
		AmountVnd:                        1_000_000,
	})
	require.NoError(t, err)
	require.True(t, rev.GetReversed())
	require.Equal(t, "00", rev.GetIsoResponseCode())
}
