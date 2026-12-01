package redisadapter_test

import (
	"context"
	"testing"
	"time"

	"github.com/alicebob/miniredis/v2"
	"github.com/redis/go-redis/v9"
	redisadapter "github.com/senhong/core-banking/risk-limit-service/internal/adapter/redis"
	"github.com/senhong/core-banking/risk-limit-service/internal/domain"
	"github.com/stretchr/testify/require"
)

func TestRuntimeStore_SlidingWindowAndRuleCache(t *testing.T) {
	mr := miniredis.RunT(t)
	rc := redis.NewClient(&redis.Options{Addr: mr.Addr()})
	defer rc.Close()

	store := redisadapter.NewRuntimeStore(rc)
	ctx := context.Background()
	t0 := time.Date(2026, 11, 30, 10, 0, 0, 0, time.UTC)

	// Record 2 transactions inside 5-minute window
	require.NoError(t, store.RecordTransactionUsage(ctx, "u-vel", 100_000, t0))
	require.NoError(t, store.RecordTransactionUsage(ctx, "u-vel", 250_000, t0.Add(2*time.Minute)))

	snap, err := store.GetUsage(ctx, "u-vel", t0.Add(3*time.Minute))
	require.NoError(t, err)
	require.Equal(t, int64(350_000), snap.DailyUsedVnd)
	require.Equal(t, int64(350_000), snap.MonthlyUsedVnd)
	require.Equal(t, int64(2), snap.TxCount5m)

	// After 6 minutes, t0 expires from 5m window leaving 1 tx
	snapLater, err := store.GetUsage(ctx, "u-vel", t0.Add(6*time.Minute))
	require.NoError(t, err)
	require.Equal(t, int64(1), snapLater.TxCount5m)

	// Rule cache set / get / invalidate
	_, hit, err := store.GetPublishedRules(ctx)
	require.NoError(t, err)
	require.False(t, hit)

	require.NoError(t, store.SetPublishedRules(ctx, []domain.DynamicRule{{ID: "r1", Code: "C1"}}, time.Minute))
	got, hit, err := store.GetPublishedRules(ctx)
	require.NoError(t, err)
	require.True(t, hit)
	require.Len(t, got, 1)

	require.NoError(t, store.InvalidateRuleCache(ctx))
	_, hit, err = store.GetPublishedRules(ctx)
	require.NoError(t, err)
	require.False(t, hit)
}
