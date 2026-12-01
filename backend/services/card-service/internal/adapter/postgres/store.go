package postgresadapter

import (
	"context"
	"errors"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/senhong/core-banking/card-service/internal/domain"
)

type Store struct {
	pool *pgxpool.Pool
}

func NewStore(pool *pgxpool.Pool) *Store {
	return &Store{pool: pool}
}

func (s *Store) RunMigrations(ctx context.Context, sqlText string) error {
	_, err := s.pool.Exec(ctx, sqlText)
	return err
}

func (s *Store) Ping(ctx context.Context) error {
	return s.pool.Ping(ctx)
}

const cardColumns = `id, user_id, card_number, masked_number, card_holder, card_type, card_tier, scheme,
expiry_date, cvv, credit_limit::bigint, available_limit::bigint, status, color_scheme,
is_physical, delivery_address, online_payment, intl_payment, contactless, atm_withdraw, created_at, updated_at`

func scanCard(row pgx.Row) (domain.Card, error) {
	var c domain.Card
	err := row.Scan(
		&c.ID, &c.UserID, &c.Number, &c.MaskedNumber, &c.Holder, &c.Type, &c.Tier, &c.Scheme,
		&c.Expiry, &c.CVV, &c.Limit, &c.Available, &c.Status, &c.ColorScheme,
		&c.Physical, &c.DeliveryAddress, &c.OnlinePayment, &c.IntlPayment, &c.Contactless, &c.AtmWithdraw,
		&c.CreatedAt, &c.UpdatedAt,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return domain.Card{}, domain.ErrCardNotFound
		}
		return domain.Card{}, err
	}
	c.Title = domain.TitleForType(c.Type)
	c.UseAsset = c.Type == "credit"
	return c, nil
}

func (s *Store) ListByUserID(ctx context.Context, userID string) ([]domain.Card, error) {
	rows, err := s.pool.Query(ctx, `SELECT `+cardColumns+` FROM cards WHERE user_id = $1 ORDER BY created_at ASC`, userID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	return collectCards(rows)
}

func (s *Store) ListAll(ctx context.Context, limit int) ([]domain.Card, error) {
	if limit <= 0 || limit > 500 {
		limit = 100
	}
	rows, err := s.pool.Query(ctx, `SELECT `+cardColumns+` FROM cards ORDER BY created_at DESC LIMIT $1`, limit)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	return collectCards(rows)
}

func collectCards(rows pgx.Rows) ([]domain.Card, error) {
	var out []domain.Card
	for rows.Next() {
		c, err := scanCard(rows)
		if err != nil {
			return nil, err
		}
		out = append(out, c)
	}
	return out, rows.Err()
}

func (s *Store) FindByID(ctx context.Context, cardID string) (domain.Card, error) {
	return scanCard(s.pool.QueryRow(ctx, `SELECT `+cardColumns+` FROM cards WHERE id = $1`, cardID))
}

func (s *Store) FindByIDAndUser(ctx context.Context, cardID, userID string) (domain.Card, error) {
	return scanCard(s.pool.QueryRow(ctx, `SELECT `+cardColumns+` FROM cards WHERE id = $1 AND user_id = $2`, cardID, userID))
}

func (s *Store) CreateCards(ctx context.Context, cards []domain.Card) ([]domain.Card, error) {
	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return nil, err
	}
	defer func() { _ = tx.Rollback(ctx) }()

	const q = `
INSERT INTO cards (
    id, user_id, card_number, masked_number, card_holder, card_type, card_tier, scheme,
    expiry_date, cvv, credit_limit, available_limit, status, color_scheme, is_physical,
    delivery_address, online_payment, intl_payment, contactless, atm_withdraw, created_at, updated_at
) VALUES (
    $1, $2, $3, $4, $5, $6, $7, $8,
    $9, $10, $11, $12, $13, $14, $15,
    $16, $17, $18, $19, $20, $21, $22
)`
	for _, c := range cards {
		if _, err := tx.Exec(ctx, q,
			c.ID, c.UserID, c.Number, c.MaskedNumber, c.Holder, c.Type, c.Tier, c.Scheme,
			c.Expiry, c.CVV, c.Limit, c.Available, c.Status, c.ColorScheme, c.Physical,
			c.DeliveryAddress, c.OnlinePayment, c.IntlPayment, c.Contactless, c.AtmWithdraw, c.CreatedAt, c.UpdatedAt,
		); err != nil {
			return nil, err
		}
	}
	if err := tx.Commit(ctx); err != nil {
		return nil, err
	}
	return cards, nil
}

func (s *Store) SaveCard(ctx context.Context, card domain.Card) (domain.Card, error) {
	const q = `
UPDATE cards SET
    status = $2,
    credit_limit = $3,
    available_limit = $4,
    online_payment = $5,
    intl_payment = $6,
    contactless = $7,
    atm_withdraw = $8,
    updated_at = $9
WHERE id = $1`
	tag, err := s.pool.Exec(ctx, q,
		card.ID, card.Status, card.Limit, card.Available,
		card.OnlinePayment, card.IntlPayment, card.Contactless, card.AtmWithdraw, card.UpdatedAt,
	)
	if err != nil {
		return domain.Card{}, err
	}
	if tag.RowsAffected() == 0 {
		return domain.Card{}, domain.ErrCardNotFound
	}
	return card, nil
}

func (s *Store) FindAuthByIdempotencyKey(ctx context.Context, key string) (domain.AuthorizeDecision, bool, error) {
	const q = `
SELECT a.id, a.approved, a.iso_response_code, a.auth_code, a.decline_reason, a.wallet_reservation_id, c.available_limit::bigint
FROM card_authorizations a
JOIN cards c ON c.id = a.card_id
WHERE a.idempotency_key = $1`
	var d domain.AuthorizeDecision
	err := s.pool.QueryRow(ctx, q, key).Scan(
		&d.AuthorizationID, &d.Approved, &d.ISOResponseCode,
		&d.AuthCode, &d.DeclineReason, &d.WalletReservationID, &d.AvailableLimitAfterVnd,
	)
	if errors.Is(err, pgx.ErrNoRows) {
		return domain.AuthorizeDecision{}, false, nil
	}
	if err != nil {
		return domain.AuthorizeDecision{}, false, err
	}
	d.RiskDecision = "APPROVE"
	if !d.Approved {
		d.RiskDecision = "BLOCK"
	}
	return d, true, nil
}

func (s *Store) ApplyAuthorization(ctx context.Context, card domain.Card, req domain.AuthorizeRequest, dec domain.AuthorizeDecision) error {
	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return err
	}
	defer func() { _ = tx.Rollback(ctx) }()

	if dec.Approved {
		if _, err := tx.Exec(ctx, `UPDATE cards SET available_limit = $2, updated_at = $3 WHERE id = $1`, card.ID, card.Available, card.UpdatedAt); err != nil {
			return err
		}
	}

	var idem *string
	if req.IdempotencyKey != "" {
		k := req.IdempotencyKey
		idem = &k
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

	const ins = `
INSERT INTO card_authorizations (
    id, idempotency_key, trace_id, card_id, user_id, mti, processing_code,
    amount_vnd, currency, channel, merchant_id, mcc, stan, rrn,
    approved, iso_response_code, auth_code, decline_reason, wallet_reservation_id
) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19)`
	if _, err := tx.Exec(ctx, ins,
		dec.AuthorizationID, idem, req.TraceID, card.ID, card.UserID, req.MTI, req.ProcessingCode,
		req.AmountVnd, req.Currency, string(req.Channel), merch, mcc, req.STAN, req.RRN,
		dec.Approved, dec.ISOResponseCode, dec.AuthCode, dec.DeclineReason, dec.WalletReservationID,
	); err != nil {
		return err
	}
	return tx.Commit(ctx)
}

func (s *Store) ReverseAuthorization(ctx context.Context, cardID, rrn, stan string, amountVnd int64) (bool, error) {
	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return false, err
	}
	defer func() { _ = tx.Rollback(ctx) }()

	tag, err := tx.Exec(ctx,
		`UPDATE card_authorizations SET reversed = TRUE WHERE card_id = $1 AND rrn = $2 AND stan = $3 AND approved = TRUE AND reversed = FALSE`,
		cardID, rrn, stan,
	)
	if err != nil {
		return false, err
	}
	if tag.RowsAffected() == 0 {
		return false, nil
	}
	if _, err := tx.Exec(ctx,
		`UPDATE cards SET available_limit = LEAST(credit_limit, available_limit + $2), updated_at = NOW() WHERE id = $1`,
		cardID, amountVnd,
	); err != nil {
		return false, err
	}
	return true, tx.Commit(ctx)
}
