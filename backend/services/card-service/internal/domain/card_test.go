package domain_test

import (
	"encoding/json"
	"os"
	"path/filepath"
	"testing"

	"github.com/senhong/core-banking/card-service/internal/domain"
	"github.com/stretchr/testify/require"
)

type cardTestVectors struct {
	LuhnVectors []struct {
		PAN    string `json:"pan"`
		Valid  bool   `json:"valid"`
		Scheme string `json:"scheme"`
		Masked string `json:"masked"`
	} `json:"luhnVectors"`
	AuthorizationCases []struct {
		ID   string `json:"id"`
		Card struct {
			Status            string `json:"status"`
			OnlinePayment     bool   `json:"onlinePayment"`
			IntlPayment       bool   `json:"intlPayment"`
			Contactless       bool   `json:"contactless"`
			AtmWithdraw       bool   `json:"atmWithdraw"`
			AvailableLimitVnd int64  `json:"availableLimitVnd"`
		} `json:"card"`
		Request struct {
			MTI              string `json:"mti"`
			Channel          string `json:"channel"`
			AmountVnd        int64  `json:"amountVnd"`
			International    bool   `json:"international"`
			PinBlockVerified bool   `json:"pinBlockVerified"`
		} `json:"request"`
		Expected struct {
			Approved        bool   `json:"approved"`
			ISOResponseCode string `json:"isoResponseCode"`
			DeclineReason   string `json:"declineReason"`
		} `json:"expected"`
	} `json:"authorizationCases"`
}

func loadCardVectors(t *testing.T) cardTestVectors {
	t.Helper()
	path := filepath.Join("..", "..", "..", "..", "..", "contracts", "testdata", "card", "iso8583_and_luhn_vectors.v1.json")
	raw, err := os.ReadFile(path)
	require.NoError(t, err)
	var v cardTestVectors
	require.NoError(t, json.Unmarshal(raw, &v))
	return v
}

func TestLuhnAndISO8583_SharedVectors(t *testing.T) {
	v := loadCardVectors(t)
	require.NotEmpty(t, v.LuhnVectors)
	for _, lv := range v.LuhnVectors {
		require.Equal(t, lv.Valid, domain.IsValidLuhn(lv.PAN), lv.PAN)
		if lv.Valid {
			require.Equal(t, lv.Masked, domain.MaskCardNumber(lv.PAN))
		}
	}

	require.NotEmpty(t, v.AuthorizationCases)
	for _, ac := range v.AuthorizationCases {
		ch, err := domain.ParseAuthChannel(ac.Request.Channel)
		require.NoError(t, err, ac.ID)
		res := domain.EvaluateISO8583Authorization(
			domain.Card{
				Status:        ac.Card.Status,
				OnlinePayment: ac.Card.OnlinePayment,
				IntlPayment:   ac.Card.IntlPayment,
				Contactless:   ac.Card.Contactless,
				AtmWithdraw:   ac.Card.AtmWithdraw,
				Available:     ac.Card.AvailableLimitVnd,
			},
			domain.AuthorizeRequest{
				MTI:              ac.Request.MTI,
				Channel:          ch,
				AmountVnd:        ac.Request.AmountVnd,
				International:    ac.Request.International,
				PinBlockVerified: ac.Request.PinBlockVerified,
			},
		)
		require.Equal(t, ac.Expected.Approved, res.Approved, ac.ID)
		require.Equal(t, ac.Expected.ISOResponseCode, res.ISOResponseCode, ac.ID)
		if !ac.Expected.Approved {
			require.NotNil(t, res.DeclineReason, ac.ID)
			require.Equal(t, ac.Expected.DeclineReason, *res.DeclineReason, ac.ID)
		} else {
			require.NotNil(t, res.AuthCode, ac.ID)
			require.Equal(t, ac.Card.AvailableLimitVnd-ac.Request.AmountVnd, res.AvailableLimitAfterVnd)
		}
	}
}

func TestGeneratorsStatusAndEdgeCases(t *testing.T) {
	for _, prefix := range []string{"428899", "970422", "479100"} {
		pan, err := domain.GenerateCardNumber(prefix)
		require.NoError(t, err)
		require.True(t, domain.IsValidLuhn(pan))
	}
	_, err := domain.GenerateCardNumber("")
	require.Error(t, err)
	require.False(t, domain.IsValidLuhn("428899001234567a"))
	require.Equal(t, "•••• •••• •••• ••••", domain.MaskCardNumber("12"))

	cvv, err := domain.RandomCVV()
	require.NoError(t, err)
	require.Len(t, cvv, 3)

	st, err := domain.NormalizeCardStatus("frozen")
	require.NoError(t, err)
	require.Equal(t, "LOCKED", st)
	_, err = domain.NormalizeCardStatus("INVALID")
	require.ErrorIs(t, err, domain.ErrInvalidStatus)

	require.Equal(t, "VISA", domain.CardSpecForType("credit").Scheme)
	require.Equal(t, "VISA", domain.CardSpecForType("virtual").Scheme)
	require.Equal(t, "NAPAS", domain.CardSpecForType("debit").Scheme)
	require.Equal(t, "SEN HỒNG VISA SIGNATURE", domain.TitleForType("credit"))
	require.Equal(t, "SEN HỒNG VIRTUAL ECARD", domain.TitleForType("virtual"))
	require.Equal(t, "SEN HỒNG NAPAS CHIP", domain.TitleForType("debit"))

	_, err = domain.ParseAuthChannel("UNKNOWN")
	require.Error(t, err)

	// Zero amount, ATM PIN missing, ATM disabled, Contactless disabled, unknown channel
	activeCard := domain.Card{Status: "ACTIVE", OnlinePayment: true, IntlPayment: true, Contactless: false, AtmWithdraw: false, Available: 1_000_000}
	require.Equal(t, "13", domain.EvaluateISO8583Authorization(activeCard, domain.AuthorizeRequest{Channel: domain.ChannelPOS, AmountVnd: 0}).ISOResponseCode)
	require.Equal(t, "57", domain.EvaluateISO8583Authorization(activeCard, domain.AuthorizeRequest{Channel: domain.ChannelATM, AmountVnd: 100_000}).ISOResponseCode)
	require.Equal(t, "57", domain.EvaluateISO8583Authorization(activeCard, domain.AuthorizeRequest{Channel: domain.ChannelContactless, AmountVnd: 100_000}).ISOResponseCode)
	require.Equal(t, "57", domain.EvaluateISO8583Authorization(activeCard, domain.AuthorizeRequest{Channel: "OTHER", AmountVnd: 100_000}).ISOResponseCode)

	atmCard := domain.Card{Status: "ACTIVE", AtmWithdraw: true, Available: 1_000_000}
	require.Equal(t, "55", domain.EvaluateISO8583Authorization(atmCard, domain.AuthorizeRequest{Channel: domain.ChannelATM, AmountVnd: 100_000, PinBlockVerified: false}).ISOResponseCode)
}
