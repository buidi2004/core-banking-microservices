package app

import (
	"context"
	"log"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/senhong/core-banking/card-service/internal/domain"
)

type Repository interface {
	ListByUserID(ctx context.Context, userID string) ([]domain.Card, error)
	ListAll(ctx context.Context, limit int) ([]domain.Card, error)
	FindByID(ctx context.Context, cardID string) (domain.Card, error)
	FindByIDAndUser(ctx context.Context, cardID, userID string) (domain.Card, error)
	CreateCards(ctx context.Context, cards []domain.Card) ([]domain.Card, error)
	SaveCard(ctx context.Context, card domain.Card) (domain.Card, error)
	FindAuthByIdempotencyKey(ctx context.Context, key string) (domain.AuthorizeDecision, bool, error)
	ApplyAuthorization(ctx context.Context, card domain.Card, req domain.AuthorizeRequest, dec domain.AuthorizeDecision) error
	ReverseAuthorization(ctx context.Context, cardID, rrn, stan string, amountVnd int64) (bool, error)
}

type EventPublisher interface {
	PublishStatusChanged(ctx context.Context, card domain.Card, prevStatus, newStatus, changedBy string, reason *string, at time.Time)
	PublishAuthorization(ctx context.Context, card domain.Card, req domain.AuthorizeRequest, dec domain.AuthorizeDecision, at time.Time)
}

type SwitchEvaluator interface {
	EvaluateAuthorization(ctx context.Context, card domain.Card, req domain.AuthorizeRequest) (domain.AuthorizeDecision, error)
}

type CardService struct {
	repo           Repository
	pub            EventPublisher
	switchEval     SwitchEvaluator
	switchFailOpen bool
	nowFn          func() time.Time
}

func NewCardService(repo Repository, pub EventPublisher) *CardService {
	return &CardService{
		repo:           repo,
		pub:            pub,
		switchFailOpen: true,
		nowFn:          func() time.Time { return time.Now().UTC() },
	}
}

func (s *CardService) WithSwitchEvaluator(eval SwitchEvaluator, failOpen bool) *CardService {
	s.switchEval = eval
	s.switchFailOpen = failOpen
	return s
}

type IssueCardInput struct {
	Type            string
	Physical        *bool
	DeliveryAddress *string
}

type UpdateSettingsInput struct {
	OnlinePayment *bool
	IntlPayment   *bool
	Contactless   *bool
	AtmWithdraw   *bool
	Limit         *int64
}

func (s *CardService) GetUserCards(ctx context.Context, userID, userName string) ([]domain.Card, error) {
	uid := strings.TrimSpace(userID)
	if uid == "" {
		uid = "test-user"
	}
	cards, err := s.repo.ListByUserID(ctx, uid)
	if err != nil {
		return nil, err
	}
	if len(cards) > 0 {
		return cards, nil
	}
	return s.createStarterPack(ctx, uid, userName)
}

func (s *CardService) ListAllCardsAdmin(ctx context.Context) ([]domain.Card, error) {
	return s.repo.ListAll(ctx, 100)
}

func (s *CardService) createStarterPack(ctx context.Context, userID, userName string) ([]domain.Card, error) {
	holder := normalizeHolder(userName)
	now := s.nowFn()
	expiry := now.AddDate(5, 0, 0).Format("01/06")

	build := func(cardType string, limit, available int64, physical, online, intl, contactless, atm bool, prefix string) (domain.Card, error) {
		pan, err := domain.GenerateCardNumber(prefix)
		if err != nil {
			return domain.Card{}, err
		}
		cvv, err := domain.RandomCVV()
		if err != nil {
			return domain.Card{}, err
		}
		spec := domain.CardSpecForType(cardType)
		return domain.Card{
			ID:            uuid.NewString(),
			UserID:        userID,
			Type:          spec.Type,
			Title:         spec.Title,
			Tier:          spec.Tier,
			Scheme:        spec.Scheme,
			Number:        pan,
			MaskedNumber:  domain.MaskCardNumber(pan),
			Holder:        holder,
			Expiry:        expiry,
			CVV:           cvv,
			Limit:         limit,
			Available:     available,
			ColorScheme:   spec.ColorScheme,
			UseAsset:      spec.UseAsset,
			Status:        "ACTIVE",
			OnlinePayment: online,
			IntlPayment:   intl,
			Contactless:   contactless,
			AtmWithdraw:   atm,
			Physical:      physical,
			CreatedAt:     now,
			UpdatedAt:     now,
		}, nil
	}

	c1, err := build("credit", 150_000_000, 112_500_000, true, true, true, true, true, "428899")
	if err != nil {
		return nil, err
	}
	c2, err := build("debit", 100_000_000, 12_580_000, false, true, false, true, true, "970422")
	if err != nil {
		return nil, err
	}
	c3, err := build("virtual", 50_000_000, 50_000_000, false, true, true, false, false, "479100")
	if err != nil {
		return nil, err
	}

	return s.repo.CreateCards(ctx, []domain.Card{c1, c2, c3})
}

func (s *CardService) IssueCard(ctx context.Context, userID, userName string, in IssueCardInput) (domain.Card, error) {
	uid := strings.TrimSpace(userID)
	if uid == "" {
		uid = "test-user"
	}
	holder := normalizeHolder(userName)
	spec := domain.CardSpecForType(in.Type)

	pan, err := domain.GenerateCardNumber(spec.Prefix)
	if err != nil {
		return domain.Card{}, err
	}
	cvv, err := domain.RandomCVV()
	if err != nil {
		return domain.Card{}, err
	}
	now := s.nowFn()
	physical := spec.DefaultPhys
	if in.Physical != nil {
		physical = *in.Physical
	}

	card := domain.Card{
		ID:              uuid.NewString(),
		UserID:          uid,
		Type:            spec.Type,
		Title:           spec.Title,
		Tier:            spec.Tier,
		Scheme:          spec.Scheme,
		Number:          pan,
		MaskedNumber:    domain.MaskCardNumber(pan),
		Holder:          holder,
		Expiry:          now.AddDate(5, 0, 0).Format("01/06"),
		CVV:             cvv,
		Limit:           spec.LimitVnd,
		Available:       spec.AvailableVnd,
		ColorScheme:     spec.ColorScheme,
		UseAsset:        spec.UseAsset,
		Status:          "ACTIVE",
		OnlinePayment:   spec.DefaultOnline,
		IntlPayment:     spec.DefaultIntl,
		Contactless:     spec.DefaultContact,
		AtmWithdraw:     spec.DefaultAtm,
		Physical:        physical,
		DeliveryAddress: in.DeliveryAddress,
		CreatedAt:       now,
		UpdatedAt:       now,
	}

	saved, err := s.repo.CreateCards(ctx, []domain.Card{card})
	if err != nil {
		return domain.Card{}, err
	}
	return saved[0], nil
}

func (s *CardService) UpdateCardStatus(ctx context.Context, userID, cardID, rawStatus, changedBy string, adminOverride bool) (domain.Card, error) {
	newStatus, err := domain.NormalizeCardStatus(rawStatus)
	if err != nil {
		return domain.Card{}, err
	}

	var card domain.Card
	if adminOverride {
		card, err = s.repo.FindByID(ctx, cardID)
	} else {
		card, err = s.repo.FindByIDAndUser(ctx, cardID, userID)
	}
	if err != nil {
		return domain.Card{}, err
	}

	prevStatus := card.Status
	card.Status = newStatus
	card.UpdatedAt = s.nowFn()

	updated, err := s.repo.SaveCard(ctx, card)
	if err != nil {
		return domain.Card{}, err
	}

	if s.pub != nil {
		actor := strings.TrimSpace(changedBy)
		if actor == "" {
			actor = userID
		}
		s.pub.PublishStatusChanged(ctx, updated, prevStatus, newStatus, actor, nil, card.UpdatedAt)
	}
	return updated, nil
}

func (s *CardService) UpdateCardSettings(ctx context.Context, userID, cardID string, in UpdateSettingsInput, adminOverride ...bool) (domain.Card, error) {
	if in.Limit != nil && *in.Limit < 0 {
		return domain.Card{}, domain.ErrInvalidLimit
	}

	var card domain.Card
	var err error
	if len(adminOverride) > 0 && adminOverride[0] {
		card, err = s.repo.FindByID(ctx, cardID)
	} else {
		card, err = s.repo.FindByIDAndUser(ctx, cardID, userID)
	}
	if err != nil {
		return domain.Card{}, err
	}

	if in.OnlinePayment != nil {
		card.OnlinePayment = *in.OnlinePayment
	}
	if in.IntlPayment != nil {
		card.IntlPayment = *in.IntlPayment
	}
	if in.Contactless != nil {
		card.Contactless = *in.Contactless
	}
	if in.AtmWithdraw != nil {
		card.AtmWithdraw = *in.AtmWithdraw
	}
	if in.Limit != nil && *in.Limit >= 0 {
		card.Limit = *in.Limit
		card.Available = *in.Limit
	}
	card.UpdatedAt = s.nowFn()

	return s.repo.SaveCard(ctx, card)
}

func (s *CardService) AuthorizeTransaction(ctx context.Context, req domain.AuthorizeRequest) (domain.AuthorizeDecision, error) {
	if req.IdempotencyKey != "" {
		if existing, found, err := s.repo.FindAuthByIdempotencyKey(ctx, req.IdempotencyKey); err == nil && found {
			return existing, nil
		}
	}

	var card domain.Card
	var err error
	if strings.TrimSpace(req.UserID) != "" {
		card, err = s.repo.FindByIDAndUser(ctx, req.CardID, req.UserID)
	} else {
		card, err = s.repo.FindByID(ctx, req.CardID)
	}
	if err != nil {
		return domain.AuthorizeDecision{}, err
	}

	if strings.TrimSpace(req.MTI) == "" {
		req.MTI = "0100"
	}
	if strings.TrimSpace(req.Currency) == "" {
		req.Currency = "VND"
	}
	if strings.TrimSpace(req.STAN) == "" {
		req.STAN = "000001"
	}
	if strings.TrimSpace(req.RRN) == "" {
		req.RRN = uuid.NewString()[:12]
	}

	now := s.nowFn()
	var dec domain.AuthorizeDecision
	if s.switchEval != nil {
		swDec, swErr := s.switchEval.EvaluateAuthorization(ctx, card, req)
		if swErr == nil {
			dec = swDec
		} else if s.switchFailOpen {
			log.Printf("card-auth-switch gRPC error (%v); falling back to local evaluator", swErr)
			dec = domain.EvaluateISO8583Authorization(card, req)
		} else {
			return domain.AuthorizeDecision{}, swErr
		}
	} else {
		dec = domain.EvaluateISO8583Authorization(card, req)
	}

	dec.AuthorizationID = uuid.NewString()
	if strings.TrimSpace(dec.RiskDecision) == "" {
		dec.RiskDecision = "APPROVE"
		if !dec.Approved {
			dec.RiskDecision = "BLOCK"
		}
	}

	if dec.Approved {
		card.Available = dec.AvailableLimitAfterVnd
		card.UpdatedAt = now
	}
	if err := s.repo.ApplyAuthorization(ctx, card, req, dec); err != nil {
		return domain.AuthorizeDecision{}, err
	}

	if s.pub != nil {
		s.pub.PublishAuthorization(ctx, card, req, dec, now)
	}
	return dec, nil
}

func (s *CardService) ReverseAuthorization(ctx context.Context, cardID, rrn, stan string, amountVnd int64) (bool, error) {
	if amountVnd <= 0 {
		return false, domain.ErrInvalidAmount
	}
	return s.repo.ReverseAuthorization(ctx, cardID, rrn, stan, amountVnd)
}

func normalizeHolder(raw string) string {
	trimmed := strings.TrimSpace(raw)
	if trimmed == "" {
		return "CHỦ THẺ SEN HỒNG"
	}
	return strings.ToUpper(trimmed)
}
