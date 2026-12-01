package app_test

import (
	"context"
	"testing"
	"time"

	"github.com/senhong/core-banking/card-service/internal/app"
	"github.com/senhong/core-banking/card-service/internal/domain"
	"github.com/stretchr/testify/require"
)

type memRepo struct {
	cards map[string]domain.Card
	auths map[string]domain.AuthorizeDecision
}

func newMemRepo() *memRepo {
	return &memRepo{
		cards: make(map[string]domain.Card),
		auths: make(map[string]domain.AuthorizeDecision),
	}
}

func (m *memRepo) ListByUserID(_ context.Context, userID string) ([]domain.Card, error) {
	var out []domain.Card
	for _, c := range m.cards {
		if c.UserID == userID {
			out = append(out, c)
		}
	}
	return out, nil
}

func (m *memRepo) ListAll(_ context.Context, _ int) ([]domain.Card, error) {
	var out []domain.Card
	for _, c := range m.cards {
		out = append(out, c)
	}
	return out, nil
}

func (m *memRepo) FindByID(_ context.Context, cardID string) (domain.Card, error) {
	c, ok := m.cards[cardID]
	if !ok {
		return domain.Card{}, domain.ErrCardNotFound
	}
	return c, nil
}

func (m *memRepo) FindByIDAndUser(_ context.Context, cardID, userID string) (domain.Card, error) {
	c, ok := m.cards[cardID]
	if !ok || c.UserID != userID {
		return domain.Card{}, domain.ErrCardNotFound
	}
	return c, nil
}

func (m *memRepo) CreateCards(_ context.Context, cards []domain.Card) ([]domain.Card, error) {
	for _, c := range cards {
		m.cards[c.ID] = c
	}
	return cards, nil
}

func (m *memRepo) SaveCard(_ context.Context, card domain.Card) (domain.Card, error) {
	m.cards[card.ID] = card
	return card, nil
}

func (m *memRepo) FindAuthByIdempotencyKey(_ context.Context, key string) (domain.AuthorizeDecision, bool, error) {
	d, ok := m.auths[key]
	return d, ok, nil
}

func (m *memRepo) ApplyAuthorization(_ context.Context, card domain.Card, req domain.AuthorizeRequest, dec domain.AuthorizeDecision) error {
	m.cards[card.ID] = card
	if req.IdempotencyKey != "" {
		m.auths[req.IdempotencyKey] = dec
	}
	return nil
}

func (m *memRepo) ReverseAuthorization(_ context.Context, cardID, _, _ string, amountVnd int64) (bool, error) {
	c, ok := m.cards[cardID]
	if !ok {
		return false, domain.ErrCardNotFound
	}
	c.Available += amountVnd
	m.cards[cardID] = c
	return true, nil
}

type capturePub struct {
	statusEvents int
	authEvents   int
}

func (c *capturePub) PublishStatusChanged(context.Context, domain.Card, string, string, string, *string, time.Time) {
	c.statusEvents++
}

func (c *capturePub) PublishAuthorization(context.Context, domain.Card, domain.AuthorizeRequest, domain.AuthorizeDecision, time.Time) {
	c.authEvents++
}

func TestCardLifecycle_And_ISO8583Switch(t *testing.T) {
	repo := newMemRepo()
	pub := &capturePub{}
	svc := app.NewCardService(repo, pub)
	ctx := context.Background()

	// Starter pack auto-provisioned
	cards, err := svc.GetUserCards(ctx, "golden-user-1", "NGUYEN VAN A")
	require.NoError(t, err)
	require.Len(t, cards, 3)

	// Issue debit card
	addr := "123 Vo Van Tan, Q3"
	phys := true
	issued, err := svc.IssueCard(ctx, "golden-user-1", "TRAN THI B", app.IssueCardInput{
		Type:            "DEBIT",
		Physical:        &phys,
		DeliveryAddress: &addr,
	})
	require.NoError(t, err)
	require.Equal(t, "debit", issued.Type)
	require.Equal(t, "NAPAS", issued.Scheme)
	require.True(t, domain.IsValidLuhn(issued.Number))

	// Update settings
	newLim := int64(80_000_000)
	f := false
	updated, err := svc.UpdateCardSettings(ctx, "golden-user-1", issued.ID, app.UpdateSettingsInput{
		OnlinePayment: &f,
		Limit:         &newLim,
	})
	require.NoError(t, err)
	require.Equal(t, int64(80_000_000), updated.Limit)
	require.False(t, updated.OnlinePayment)

	// Authorize POS + idempotency + reversal
	dec, err := svc.AuthorizeTransaction(ctx, domain.AuthorizeRequest{
		IdempotencyKey: "idem-card-1",
		CardID:         issued.ID,
		UserID:         "golden-user-1",
		AmountVnd:      500_000,
		Channel:        domain.ChannelPOS,
		STAN:           "123456",
		RRN:            "000000123456",
	})
	require.NoError(t, err)
	require.True(t, dec.Approved)
	require.Equal(t, "00", dec.ISOResponseCode)
	require.Equal(t, int64(79_500_000), dec.AvailableLimitAfterVnd)
	require.Equal(t, 1, pub.authEvents)

	decDup, err := svc.AuthorizeTransaction(ctx, domain.AuthorizeRequest{
		IdempotencyKey: "idem-card-1",
		CardID:         issued.ID,
		AmountVnd:      500_000,
		Channel:        domain.ChannelPOS,
	})
	require.NoError(t, err)
	require.Equal(t, dec.AuthorizationID, decDup.AuthorizationID)
	require.Equal(t, 1, pub.authEvents)

	rev, err := svc.ReverseAuthorization(ctx, issued.ID, "000000123456", "123456", 500_000)
	require.NoError(t, err)
	require.True(t, rev)

	// Status change normalizes FROZEN -> LOCKED and publishes Kafka event
	locked, err := svc.UpdateCardStatus(ctx, "golden-user-1", issued.ID, "FROZEN", "golden-user-1", false)
	require.NoError(t, err)
	require.Equal(t, "LOCKED", locked.Status)
	require.Equal(t, 1, pub.statusEvents)
}

type stubSwitch struct {
	dec domain.AuthorizeDecision
	err error
}

func (s *stubSwitch) EvaluateAuthorization(_ context.Context, _ domain.Card, _ domain.AuthorizeRequest) (domain.AuthorizeDecision, error) {
	return s.dec, s.err
}

func TestSwitchEvaluator_DelegationAndFallback(t *testing.T) {
	repo := newMemRepo()
	pub := &capturePub{}
	svc := app.NewCardService(repo, pub)
	ctx := context.Background()

	cards, err := svc.GetUserCards(ctx, "switch-user-1", "SWITCH USER")
	require.NoError(t, err)
	card := cards[0]

	// 1. Delegates to external Rust switch when healthy
	authCode := "AABBCC"
	svc.WithSwitchEvaluator(&stubSwitch{
		dec: domain.AuthorizeDecision{
			Approved:               true,
			ISOResponseCode:        "00",
			AuthCode:               &authCode,
			AvailableLimitAfterVnd: card.Available - 250_000,
			RiskDecision:           "APPROVE",
		},
	}, false)

	dec, err := svc.AuthorizeTransaction(ctx, domain.AuthorizeRequest{
		IdempotencyKey: "sw-1",
		CardID:         card.ID,
		UserID:         "switch-user-1",
		AmountVnd:      250_000,
		Channel:        domain.ChannelPOS,
	})
	require.NoError(t, err)
	require.True(t, dec.Approved)
	require.Equal(t, "AABBCC", *dec.AuthCode)

	// 2. Fail-closed returns error when switch fails
	svc.WithSwitchEvaluator(&stubSwitch{err: context.DeadlineExceeded}, false)
	_, err = svc.AuthorizeTransaction(ctx, domain.AuthorizeRequest{
		IdempotencyKey: "sw-2",
		CardID:         card.ID,
		UserID:         "switch-user-1",
		AmountVnd:      100_000,
		Channel:        domain.ChannelPOS,
	})
	require.ErrorIs(t, err, context.DeadlineExceeded)

	// 3. Fail-open falls back to local Go evaluator
	svc.WithSwitchEvaluator(&stubSwitch{err: context.DeadlineExceeded}, true)
	decFallback, err := svc.AuthorizeTransaction(ctx, domain.AuthorizeRequest{
		IdempotencyKey: "sw-3",
		CardID:         card.ID,
		UserID:         "switch-user-1",
		AmountVnd:      100_000,
		Channel:        domain.ChannelPOS,
	})
	require.NoError(t, err)
	require.True(t, decFallback.Approved)
	require.Equal(t, "00", decFallback.ISOResponseCode)
}
