package domain

import (
	"crypto/rand"
	"encoding/hex"
	"errors"
	"fmt"
	"math/big"
	"strings"
	"time"
)

var (
	ErrCardNotFound    = errors.New("card not found")
	ErrInvalidCardType = errors.New("invalid card type")
	ErrInvalidStatus   = errors.New("invalid card status")
	ErrInvalidLimit    = errors.New("limit must be non-negative")
	ErrInvalidAmount   = errors.New("authorization amount must be positive")
)

type AuthChannel string

const (
	ChannelPOS         AuthChannel = "POS"
	ChannelATM         AuthChannel = "ATM"
	ChannelECOM        AuthChannel = "ECOM"
	ChannelContactless AuthChannel = "CONTACTLESS"
)

type Card struct {
	ID              string    `json:"id"`
	UserID          string    `json:"userId,omitempty"`
	Type            string    `json:"type"`
	Title           string    `json:"title"`
	Tier            string    `json:"tier"`
	Scheme          string    `json:"scheme"`
	Number          string    `json:"number"`
	MaskedNumber    string    `json:"maskedNumber"`
	Holder          string    `json:"holder"`
	Expiry          string    `json:"expiry"`
	CVV             string    `json:"cvv"`
	Limit           int64     `json:"limit"`
	Available       int64     `json:"available"`
	ColorScheme     string    `json:"colorScheme"`
	UseAsset        bool      `json:"useAsset"`
	Status          string    `json:"status"`
	OnlinePayment   bool      `json:"onlinePayment"`
	IntlPayment     bool      `json:"intlPayment"`
	Contactless     bool      `json:"contactless"`
	AtmWithdraw     bool      `json:"atmWithdraw"`
	Physical        bool      `json:"physical"`
	DeliveryAddress *string   `json:"deliveryAddress,omitempty"`
	CreatedAt       time.Time `json:"-"`
	UpdatedAt       time.Time `json:"-"`
}

type CardTemplateSpec struct {
	Type           string
	Title          string
	Prefix         string
	Tier           string
	Scheme         string
	ColorScheme    string
	LimitVnd       int64
	AvailableVnd   int64
	UseAsset       bool
	DefaultOnline  bool
	DefaultIntl    bool
	DefaultContact bool
	DefaultAtm     bool
	DefaultPhys    bool
}

type AuthorizeRequest struct {
	IdempotencyKey   string
	TraceID          string
	CardID           string
	UserID           string
	MTI              string
	ProcessingCode   string
	AmountVnd        int64
	Currency         string
	Channel          AuthChannel
	MerchantID       string
	MCC              string
	STAN             string
	RRN              string
	PinBlockVerified bool
	International    bool
}

type AuthorizeDecision struct {
	AuthorizationID        string  `json:"authorizationId"`
	Approved               bool    `json:"approved"`
	ISOResponseCode        string  `json:"isoResponseCode"`
	AuthCode               *string `json:"authCode"`
	DeclineReason          *string `json:"declineReason"`
	WalletReservationID    *string `json:"walletReservationId"`
	AvailableLimitAfterVnd int64   `json:"availableLimitAfterVnd"`
	RiskDecision           string  `json:"riskDecision,omitempty"`
}

func CardSpecForType(rawType string) CardTemplateSpec {
	switch strings.ToLower(strings.TrimSpace(rawType)) {
	case "credit":
		return CardTemplateSpec{
			Type:           "credit",
			Title:          "SEN HỒNG VISA SIGNATURE",
			Prefix:         "428899",
			Tier:           "THẺ TÍN DỤNG QUỐC TẾ",
			Scheme:         "VISA",
			ColorScheme:    "platinum",
			LimitVnd:       100_000_000,
			AvailableVnd:   100_000_000,
			UseAsset:       true,
			DefaultOnline:  true,
			DefaultIntl:    true,
			DefaultContact: true,
			DefaultAtm:     true,
			DefaultPhys:    true,
		}
	case "virtual":
		return CardTemplateSpec{
			Type:           "virtual",
			Title:          "SEN HỒNG VIRTUAL ECARD",
			Prefix:         "479100",
			Tier:           "THẺ ẢO THANH TOÁN ONLINE",
			Scheme:         "VISA",
			ColorScheme:    "virtual",
			LimitVnd:       50_000_000,
			AvailableVnd:   50_000_000,
			UseAsset:       false,
			DefaultOnline:  true,
			DefaultIntl:    true,
			DefaultContact: false,
			DefaultAtm:     false,
			DefaultPhys:    false,
		}
	default:
		return CardTemplateSpec{
			Type:           "debit",
			Title:          "SEN HỒNG NAPAS CHIP",
			Prefix:         "970422",
			Tier:           "THẺ GHI NỢ NỘI ĐỊA",
			Scheme:         "NAPAS",
			ColorScheme:    "napas",
			LimitVnd:       100_000_000,
			AvailableVnd:   100_000_000,
			UseAsset:       false,
			DefaultOnline:  true,
			DefaultIntl:    false,
			DefaultContact: true,
			DefaultAtm:     true,
			DefaultPhys:    false,
		}
	}
}

func TitleForType(cardType string) string {
	switch strings.ToLower(strings.TrimSpace(cardType)) {
	case "credit":
		return "SEN HỒNG VISA SIGNATURE"
	case "virtual":
		return "SEN HỒNG VIRTUAL ECARD"
	default:
		return "SEN HỒNG NAPAS CHIP"
	}
}

func IsValidLuhn(cardNumber string) bool {
	if len(cardNumber) != 16 {
		return false
	}
	sum := 0
	alternate := false
	for i := len(cardNumber) - 1; i >= 0; i-- {
		ch := cardNumber[i]
		if ch < '0' || ch > '9' {
			return false
		}
		n := int(ch - '0')
		if alternate {
			n *= 2
			if n > 9 {
				n = (n % 10) + 1
			}
		}
		sum += n
		alternate = !alternate
	}
	return sum%10 == 0
}

func GenerateCardNumber(prefix string) (string, error) {
	if len(prefix) == 0 || len(prefix) >= 15 {
		return "", errors.New("invalid card BIN prefix length")
	}
	var b strings.Builder
	b.Grow(16)
	b.WriteString(prefix)

	ten := big.NewInt(10)
	for i := 0; i < 15-len(prefix); i++ {
		d, err := rand.Int(rand.Reader, ten)
		if err != nil {
			return "", err
		}
		b.WriteByte(byte('0' + d.Int64()))
	}

	partial := b.String()
	sum := 0
	alternate := true
	for i := len(partial) - 1; i >= 0; i-- {
		n := int(partial[i] - '0')
		if alternate {
			n *= 2
			if n > 9 {
				n = (n % 10) + 1
			}
		}
		sum += n
		alternate = !alternate
	}
	checkDigit := (10 - (sum % 10)) % 10
	b.WriteByte(byte('0' + checkDigit))
	return b.String(), nil
}

func MaskCardNumber(cardNumber string) string {
	if len(cardNumber) < 4 {
		return "•••• •••• •••• ••••"
	}
	return "•••• •••• •••• " + cardNumber[len(cardNumber)-4:]
}

func RandomCVV() (string, error) {
	n, err := rand.Int(rand.Reader, big.NewInt(1000))
	if err != nil {
		return "", err
	}
	return fmt.Sprintf("%03d", n.Int64()), nil
}

func RandomAuthCode() string {
	buf := make([]byte, 3)
	if _, err := rand.Read(buf); err != nil {
		return "000001"
	}
	return strings.ToUpper(hex.EncodeToString(buf))
}

func NormalizeCardStatus(raw string) (string, error) {
	upper := strings.ToUpper(strings.TrimSpace(raw))
	if upper == "FROZEN" {
		upper = "LOCKED"
	}
	switch upper {
	case "ACTIVE", "LOCKED", "BLOCKED", "CLOSED":
		return upper, nil
	default:
		return "", ErrInvalidStatus
	}
}

func ParseAuthChannel(raw string) (AuthChannel, error) {
	switch AuthChannel(strings.ToUpper(strings.TrimSpace(raw))) {
	case ChannelPOS, ChannelATM, ChannelECOM, ChannelContactless:
		return AuthChannel(strings.ToUpper(strings.TrimSpace(raw))), nil
	default:
		return "", errors.New("unsupported card authorization channel")
	}
}

func EvaluateISO8583Authorization(card Card, req AuthorizeRequest) AuthorizeDecision {
	decline := func(code, reason string) AuthorizeDecision {
		r := reason
		return AuthorizeDecision{
			Approved:               false,
			ISOResponseCode:        code,
			DeclineReason:          &r,
			AvailableLimitAfterVnd: card.Available,
		}
	}

	if req.AmountVnd <= 0 {
		return decline("13", "INVALID_AMOUNT")
	}

	if !strings.EqualFold(strings.TrimSpace(card.Status), "ACTIVE") {
		return decline("05", "CARD_LOCKED")
	}

	switch req.Channel {
	case ChannelECOM:
		if !card.OnlinePayment {
			return decline("57", "CHANNEL_DISABLED")
		}
	case ChannelATM:
		if !card.AtmWithdraw {
			return decline("57", "CHANNEL_DISABLED")
		}
		if !req.PinBlockVerified {
			return decline("55", "PIN_REQUIRED")
		}
	case ChannelContactless:
		if !card.Contactless {
			return decline("57", "CHANNEL_DISABLED")
		}
	case ChannelPOS:
		// POS enabled whenever card is ACTIVE
	default:
		return decline("57", "CHANNEL_DISABLED")
	}

	if req.International && !card.IntlPayment {
		return decline("57", "INTERNATIONAL_DISABLED")
	}

	if req.AmountVnd > card.Available {
		return decline("51", "INSUFFICIENT_CARD_LIMIT")
	}

	authCode := RandomAuthCode()
	return AuthorizeDecision{
		Approved:               true,
		ISOResponseCode:        "00",
		AuthCode:               &authCode,
		AvailableLimitAfterVnd: card.Available - req.AmountVnd,
	}
}
