package grpcadapter

import (
	"context"
	"strings"
	"time"

	cardv1 "github.com/senhong/core-banking/card-service/gen/card/v1"
	"github.com/senhong/core-banking/card-service/internal/domain"
	"google.golang.org/grpc"
	"google.golang.org/grpc/credentials/insecure"
)

// SwitchClient calls the Rust card-auth-switch gRPC engine.
type SwitchClient struct {
	conn    *grpc.ClientConn
	client  cardv1.CardSwitchEngineServiceClient
	timeout time.Duration
}

func NewSwitchClient(addr string, timeout time.Duration) (*SwitchClient, error) {
	if timeout <= 0 {
		timeout = 500 * time.Millisecond
	}
	conn, err := grpc.NewClient(addr, grpc.WithTransportCredentials(insecure.NewCredentials()))
	if err != nil {
		return nil, err
	}
	return &SwitchClient{
		conn:    conn,
		client:  cardv1.NewCardSwitchEngineServiceClient(conn),
		timeout: timeout,
	}, nil
}

func (c *SwitchClient) Close() error {
	if c == nil || c.conn == nil {
		return nil
	}
	return c.conn.Close()
}

func (c *SwitchClient) EvaluateAuthorization(ctx context.Context, card domain.Card, req domain.AuthorizeRequest) (domain.AuthorizeDecision, error) {
	callCtx, cancel := context.WithTimeout(ctx, c.timeout)
	defer cancel()

	resp, err := c.client.EvaluateAuthorization(callCtx, &cardv1.EvaluateAuthorizationRequest{
		TraceId:           req.TraceID,
		CardId:            card.ID,
		Pan:               card.Number,
		CardStatus:        card.Status,
		OnlinePayment:     card.OnlinePayment,
		IntlPayment:       card.IntlPayment,
		Contactless:       card.Contactless,
		AtmWithdraw:       card.AtmWithdraw,
		AvailableLimitVnd: card.Available,
		Mti:               req.MTI,
		Channel:           domainChannelToProto(req.Channel),
		AmountVnd:         req.AmountVnd,
		PinBlockVerified:  req.PinBlockVerified,
		International:     req.International,
		Stan:              req.STAN,
		Rrn:               req.RRN,
	})
	if err != nil {
		return domain.AuthorizeDecision{}, err
	}

	var authCode *string
	if strings.TrimSpace(resp.GetAuthCode()) != "" {
		v := resp.GetAuthCode()
		authCode = &v
	}
	var declineReason *string
	if strings.TrimSpace(resp.GetDeclineReason()) != "" {
		v := resp.GetDeclineReason()
		declineReason = &v
	}

	risk := strings.TrimSpace(resp.GetRiskDecision())
	if risk == "" {
		if resp.GetApproved() {
			risk = "APPROVE"
		} else {
			risk = "BLOCK"
		}
	}

	return domain.AuthorizeDecision{
		Approved:               resp.GetApproved(),
		ISOResponseCode:        resp.GetIsoResponseCode(),
		AuthCode:               authCode,
		DeclineReason:          declineReason,
		AvailableLimitAfterVnd: resp.GetAvailableLimitAfterVnd(),
		RiskDecision:           risk,
	}, nil
}

func domainChannelToProto(ch domain.AuthChannel) cardv1.CardAuthChannel {
	switch ch {
	case domain.ChannelPOS:
		return cardv1.CardAuthChannel_CARD_AUTH_CHANNEL_POS
	case domain.ChannelATM:
		return cardv1.CardAuthChannel_CARD_AUTH_CHANNEL_ATM
	case domain.ChannelECOM:
		return cardv1.CardAuthChannel_CARD_AUTH_CHANNEL_ECOM
	case domain.ChannelContactless:
		return cardv1.CardAuthChannel_CARD_AUTH_CHANNEL_CONTACTLESS
	default:
		return cardv1.CardAuthChannel_CARD_AUTH_CHANNEL_UNSPECIFIED
	}
}
