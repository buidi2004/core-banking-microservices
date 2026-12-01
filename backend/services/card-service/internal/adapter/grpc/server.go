package grpcadapter

import (
	"context"
	"errors"

	cardv1 "github.com/senhong/core-banking/card-service/gen/card/v1"
	"github.com/senhong/core-banking/card-service/internal/app"
	"github.com/senhong/core-banking/card-service/internal/domain"
	"google.golang.org/grpc/codes"
	"google.golang.org/grpc/status"
)

type Server struct {
	cardv1.UnimplementedCardAuthorizationServiceServer
	svc *app.CardService
}

func NewServer(svc *app.CardService) *Server {
	return &Server{svc: svc}
}

func (s *Server) AuthorizeCardTransaction(ctx context.Context, req *cardv1.AuthorizeCardTransactionRequest) (*cardv1.AuthorizeCardTransactionResponse, error) {
	ch := protoChannelToDomain(req.GetChannel())
	dec, err := s.svc.AuthorizeTransaction(ctx, domain.AuthorizeRequest{
		IdempotencyKey:   req.GetIdempotencyKey(),
		TraceID:          req.GetTraceId(),
		CardID:           req.GetCardId(),
		UserID:           req.GetUserId(),
		MTI:              req.GetMti(),
		ProcessingCode:   req.GetProcessingCode(),
		AmountVnd:        req.GetAmountVnd(),
		Currency:         req.GetCurrency(),
		Channel:          ch,
		MerchantID:       req.GetMerchantId(),
		MCC:              req.GetMerchantCategoryCode(),
		STAN:             req.GetStan(),
		RRN:              req.GetRetrievalReferenceNumber(),
		PinBlockVerified: req.GetPinBlockVerified(),
		International:    req.GetInternational(),
	})
	if err != nil {
		if errors.Is(err, domain.ErrCardNotFound) {
			return nil, status.Error(codes.NotFound, err.Error())
		}
		return nil, status.Errorf(codes.Internal, "authorize failed: %v", err)
	}

	return &cardv1.AuthorizeCardTransactionResponse{
		Approved:               dec.Approved,
		IsoResponseCode:        dec.ISOResponseCode,
		AuthCode:               derefStr(dec.AuthCode),
		DeclineReason:          derefStr(dec.DeclineReason),
		RiskDecision:           dec.RiskDecision,
		WalletReservationId:    derefStr(dec.WalletReservationID),
		AvailableLimitAfterVnd: dec.AvailableLimitAfterVnd,
	}, nil
}

func (s *Server) ReverseCardAuthorization(ctx context.Context, req *cardv1.ReverseCardAuthorizationRequest) (*cardv1.ReverseCardAuthorizationResponse, error) {
	rev, err := s.svc.ReverseAuthorization(ctx, req.GetCardId(), req.GetOriginalRetrievalReferenceNumber(), req.GetOriginalStan(), req.GetAmountVnd())
	if err != nil {
		if errors.Is(err, domain.ErrInvalidAmount) {
			return nil, status.Error(codes.InvalidArgument, err.Error())
		}
		return nil, status.Errorf(codes.Internal, "reverse failed: %v", err)
	}
	if !rev {
		return &cardv1.ReverseCardAuthorizationResponse{
			Reversed:        false,
			IsoResponseCode: "25",
			Message:         "Original authorization not found or already reversed",
		}, nil
	}
	return &cardv1.ReverseCardAuthorizationResponse{
		Reversed:        true,
		IsoResponseCode: "00",
		Message:         "Reversal completed",
	}, nil
}

func protoChannelToDomain(ch cardv1.CardAuthChannel) domain.AuthChannel {
	switch ch {
	case cardv1.CardAuthChannel_CARD_AUTH_CHANNEL_ATM:
		return domain.ChannelATM
	case cardv1.CardAuthChannel_CARD_AUTH_CHANNEL_ECOM:
		return domain.ChannelECOM
	case cardv1.CardAuthChannel_CARD_AUTH_CHANNEL_CONTACTLESS:
		return domain.ChannelContactless
	default:
		return domain.ChannelPOS
	}
}

func derefStr(s *string) string {
	if s == nil {
		return ""
	}
	return *s
}
