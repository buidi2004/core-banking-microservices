package grpcadapter

import (
	"context"
	"errors"
	"strings"
	"time"

	"github.com/prometheus/client_golang/prometheus"
	"github.com/prometheus/client_golang/prometheus/promauto"
	riskv1 "github.com/senhong/core-banking/risk-limit-service/gen/risk/v1"
	"github.com/senhong/core-banking/risk-limit-service/internal/app"
	"github.com/senhong/core-banking/risk-limit-service/internal/domain"
	"google.golang.org/grpc/codes"
	"google.golang.org/grpc/status"
)

var (
	checkRiskDuration = promauto.NewHistogramVec(prometheus.HistogramOpts{
		Name:    "risk_check_duration_seconds",
		Help:    "Duration of gRPC CheckRisk evaluations",
		Buckets: []float64{0.001, 0.005, 0.01, 0.025, 0.05, 0.1, 0.25},
	}, []string{"decision", "shadow"})

	checkRiskCounter = promauto.NewCounterVec(prometheus.CounterOpts{
		Name: "risk_check_decisions_total",
		Help: "Total risk decisions produced",
	}, []string{"decision", "fail_open"})
)

type Server struct {
	riskv1.UnimplementedRiskLimitServiceServer
	svc *app.RiskService
}

func NewServer(svc *app.RiskService) *Server {
	return &Server{svc: svc}
}

func (s *Server) CheckRisk(ctx context.Context, req *riskv1.CheckRiskRequest) (*riskv1.CheckRiskResponse, error) {
	start := time.Now()
	deviceTrusted := true
	if raw, ok := req.GetMetadata()["deviceTrusted"]; ok && strings.EqualFold(strings.TrimSpace(raw), "false") {
		deviceTrusted = false
	}

	eval, err := s.svc.CheckRisk(ctx, domain.RiskInput{
		TransactionID:   req.GetTransactionId(),
		TraceID:         req.GetTraceId(),
		UserID:          req.GetUserId(),
		WalletID:        req.GetWalletId(),
		AmountVnd:       req.GetAmountVnd(),
		Currency:        req.GetCurrency(),
		TransactionType: req.GetTransactionType(),
		Channel:         channelToString(req.GetChannel()),
		KycTier:         req.GetKycTier(),
		DeviceID:        req.GetDeviceId(),
		DeviceTrusted:   deviceTrusted,
		CounterpartyID:  req.GetCounterpartyId(),
		ShadowMode:      req.GetShadowMode(),
		Metadata:        req.GetMetadata(),
	})
	if err != nil {
		if errors.Is(err, domain.ErrInvalidAmount) {
			return nil, status.Error(codes.InvalidArgument, err.Error())
		}
		return nil, status.Errorf(codes.Internal, "risk evaluation failed: %v", err)
	}

	shadowLbl := "false"
	if eval.ShadowMode {
		shadowLbl = "true"
	}
	failOpenLbl := "false"
	if eval.FailOpenApplied {
		failOpenLbl = "true"
	}
	checkRiskDuration.WithLabelValues(string(eval.Decision), shadowLbl).Observe(time.Since(start).Seconds())
	checkRiskCounter.WithLabelValues(string(eval.Decision), failOpenLbl).Inc()

	return &riskv1.CheckRiskResponse{
		Decision:                     toProtoDecision(eval.Decision),
		Score:                        eval.Score,
		RuleVersion:                  eval.RuleVersion,
		ReasonCodes:                  eval.ReasonCodes,
		DecisionId:                   eval.DecisionID,
		FailOpenApplied:              eval.FailOpenApplied,
		DailyLimitRemainingVnd:       eval.DailyLimitRemainingVnd,
		TransactionLimitRemainingVnd: eval.TransactionLimitRemainingVnd,
		MonthlyLimitRemainingVnd:     eval.MonthlyLimitRemainingVnd,
		Message:                      eval.Message,
	}, nil
}

func (s *Server) GetLimitSnapshot(ctx context.Context, req *riskv1.GetLimitSnapshotRequest) (*riskv1.GetLimitSnapshotResponse, error) {
	limit, usage, err := s.svc.GetLimitSnapshot(ctx, req.GetUserId(), req.GetKycTier(), "")
	if err != nil {
		if errors.Is(err, domain.ErrLimitNotFound) {
			return nil, status.Error(codes.NotFound, err.Error())
		}
		return nil, status.Errorf(codes.Unavailable, "limit snapshot unavailable: %v", err)
	}

	dailyRemaining := maxInt64(0, limit.DailyLimitVnd-usage.DailyUsedVnd)
	monthlyRemaining := maxInt64(0, limit.MonthlyLimitVnd-usage.MonthlyUsedVnd)

	return &riskv1.GetLimitSnapshotResponse{
		KycTier:                req.GetKycTier(),
		PerTransactionLimitVnd: limit.PerTransactionLimitVnd,
		DailyLimitVnd:          limit.DailyLimitVnd,
		MonthlyLimitVnd:        limit.MonthlyLimitVnd,
		DailyUsedVnd:           usage.DailyUsedVnd,
		MonthlyUsedVnd:         usage.MonthlyUsedVnd,
		DailyRemainingVnd:      dailyRemaining,
		MonthlyRemainingVnd:    monthlyRemaining,
	}, nil
}

func toProtoDecision(d domain.Decision) riskv1.RiskDecision {
	switch d {
	case domain.DecisionApprove:
		return riskv1.RiskDecision_RISK_DECISION_APPROVE
	case domain.DecisionReview:
		return riskv1.RiskDecision_RISK_DECISION_REVIEW
	case domain.DecisionBlock:
		return riskv1.RiskDecision_RISK_DECISION_BLOCK
	default:
		return riskv1.RiskDecision_RISK_DECISION_UNSPECIFIED
	}
}

func channelToString(ch riskv1.TransactionChannel) string {
	switch ch {
	case riskv1.TransactionChannel_TRANSACTION_CHANNEL_APP:
		return "APP"
	case riskv1.TransactionChannel_TRANSACTION_CHANNEL_WEB_TELLER:
		return "WEB_TELLER"
	case riskv1.TransactionChannel_TRANSACTION_CHANNEL_CARD_POS:
		return "CARD_POS"
	case riskv1.TransactionChannel_TRANSACTION_CHANNEL_CARD_ATM:
		return "CARD_ATM"
	case riskv1.TransactionChannel_TRANSACTION_CHANNEL_CARD_ECOM:
		return "CARD_ECOM"
	case riskv1.TransactionChannel_TRANSACTION_CHANNEL_API_INTERNAL:
		return "API_INTERNAL"
	default:
		return "APP"
	}
}

func maxInt64(a, b int64) int64 {
	if a > b {
		return a
	}
	return b
}
