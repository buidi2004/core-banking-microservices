package grpcadapter_test

import (
	"context"
	"net"
	"testing"
	"time"

	"github.com/alicebob/miniredis/v2"
	"github.com/redis/go-redis/v9"
	riskv1 "github.com/senhong/core-banking/risk-limit-service/gen/risk/v1"
	grpcadapter "github.com/senhong/core-banking/risk-limit-service/internal/adapter/grpc"
	kafkaadapter "github.com/senhong/core-banking/risk-limit-service/internal/adapter/kafka"
	redisadapter "github.com/senhong/core-banking/risk-limit-service/internal/adapter/redis"
	"github.com/senhong/core-banking/risk-limit-service/internal/app"
	"github.com/senhong/core-banking/risk-limit-service/internal/domain"
	"github.com/stretchr/testify/require"
	"google.golang.org/grpc"
	"google.golang.org/grpc/credentials/insecure"
	"google.golang.org/grpc/test/bufconn"
)

type staticRepo struct{}

func (staticRepo) ResolveEffectiveLimit(ctx context.Context, userID, kycTier, channel string) (domain.LimitPolicy, error) {
	return domain.LimitPolicy{
		ID:                     "lim-t2",
		TargetType:             domain.TargetKycTier,
		TargetID:               kycTier,
		PerTransactionLimitVnd: 50_000_000,
		DailyLimitVnd:          50_000_000,
		MonthlyLimitVnd:        300_000_000,
	}, nil
}
func (staticRepo) ListLimits(context.Context) ([]domain.LimitPolicy, error) { return nil, nil }
func (staticRepo) UpsertLimit(ctx context.Context, p domain.LimitPolicy) (domain.LimitPolicy, error) {
	return p, nil
}
func (staticRepo) ListRules(context.Context) ([]domain.DynamicRule, error)          { return nil, nil }
func (staticRepo) ListPublishedRules(context.Context) ([]domain.DynamicRule, error) { return nil, nil }
func (staticRepo) CreateDraftRule(ctx context.Context, r domain.DynamicRule) (domain.DynamicRule, error) {
	return r, nil
}
func (staticRepo) PublishRule(ctx context.Context, id string) (domain.DynamicRule, error) {
	return domain.DynamicRule{}, nil
}
func (staticRepo) SaveDecision(context.Context, domain.RiskEvaluation) error { return nil }
func (staticRepo) ListDecisions(context.Context, string, string, int) ([]domain.RiskEvaluation, error) {
	return nil, nil
}
func (staticRepo) MarkEventProcessed(context.Context, string, string) (bool, error) { return true, nil }

func startBufconnClient(t testing.TB) (riskv1.RiskLimitServiceClient, func()) {
	t.Helper()
	mr, err := miniredis.Run()
	require.NoError(t, err)
	rc := redis.NewClient(&redis.Options{Addr: mr.Addr()})
	svc := app.NewRiskService(staticRepo{}, redisadapter.NewRuntimeStore(rc), kafkaadapter.NoopPublisher{}, app.DefaultServiceConfig())

	lis := bufconn.Listen(1024 * 1024)
	srv := grpc.NewServer()
	riskv1.RegisterRiskLimitServiceServer(srv, grpcadapter.NewServer(svc))
	go func() { _ = srv.Serve(lis) }()

	conn, err := grpc.NewClient(
		"passthrough:///bufnet",
		grpc.WithContextDialer(func(ctx context.Context, _ string) (net.Conn, error) { return lis.DialContext(ctx) }),
		grpc.WithTransportCredentials(insecure.NewCredentials()),
	)
	require.NoError(t, err)

	cleanup := func() {
		_ = conn.Close()
		srv.Stop()
		_ = lis.Close()
		_ = rc.Close()
		mr.Close()
	}
	return riskv1.NewRiskLimitServiceClient(conn), cleanup
}

func TestGrpcContract_CheckRiskAndLimitSnapshot(t *testing.T) {
	client, cleanup := startBufconnClient(t)
	defer cleanup()

	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
	defer cancel()

	resp, err := client.CheckRisk(ctx, &riskv1.CheckRiskRequest{
		TransactionId:   "tx-grpc-1",
		TraceId:         "trace-grpc-1",
		UserId:          "user-grpc-1",
		WalletId:        "wallet-grpc-1",
		AmountVnd:       2_000_000,
		Currency:        "VND",
		TransactionType: "TRANSFER",
		Channel:         riskv1.TransactionChannel_TRANSACTION_CHANNEL_APP,
		KycTier:         "TIER_2",
	})
	require.NoError(t, err)
	require.Equal(t, riskv1.RiskDecision_RISK_DECISION_APPROVE, resp.GetDecision())
	require.NotEmpty(t, resp.GetDecisionId())
	require.Equal(t, int64(48_000_000), resp.GetDailyLimitRemainingVnd())

	snap, err := client.GetLimitSnapshot(ctx, &riskv1.GetLimitSnapshotRequest{
		UserId:  "user-grpc-1",
		KycTier: "TIER_2",
	})
	require.NoError(t, err)
	require.Equal(t, int64(50_000_000), snap.GetDailyLimitVnd())
}

func BenchmarkCheckRisk(b *testing.B) {
	client, cleanup := startBufconnClient(b)
	defer cleanup()

	req := &riskv1.CheckRiskRequest{
		TransactionId:   "tx-bench",
		TraceId:         "trace-bench",
		UserId:          "user-bench",
		WalletId:        "wallet-bench",
		AmountVnd:       500_000,
		Currency:        "VND",
		TransactionType: "TRANSFER",
		Channel:         riskv1.TransactionChannel_TRANSACTION_CHANNEL_APP,
		KycTier:         "TIER_2",
	}
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		resp, err := client.CheckRisk(context.Background(), req)
		if err != nil || resp.GetDecision() != riskv1.RiskDecision_RISK_DECISION_APPROVE {
			b.Fatalf("unexpected bench result: resp=%v err=%v", resp, err)
		}
	}
}
