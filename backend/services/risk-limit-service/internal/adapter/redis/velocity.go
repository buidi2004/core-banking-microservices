package redisadapter

import (
	"context"
	"encoding/json"
	"fmt"
	"strconv"
	"time"

	"github.com/google/uuid"
	"github.com/redis/go-redis/v9"
	"github.com/senhong/core-banking/risk-limit-service/internal/domain"
)

const publishedRulesKey = "risk:rules:published"

type RuntimeStore struct {
	client *redis.Client
}

func NewRuntimeStore(client *redis.Client) *RuntimeStore {
	return &RuntimeStore{client: client}
}

func dailyKey(userID string, now time.Time) string {
	return fmt.Sprintf("risk:usage:daily:%s:%s", userID, now.UTC().Format("2006-01-02"))
}

func monthlyKey(userID string, now time.Time) string {
	return fmt.Sprintf("risk:usage:monthly:%s:%s", userID, now.UTC().Format("2006-01"))
}

func velocity5mKey(userID string) string {
	return fmt.Sprintf("risk:vel:5m:%s", userID)
}

func (r *RuntimeStore) GetUsage(ctx context.Context, userID string, now time.Time) (domain.UsageSnapshot, error) {
	cutoff := strconv.FormatInt(now.UTC().Add(-5*time.Minute).UnixMilli(), 10)
	pipe := r.client.Pipeline()
	dailyCmd := pipe.Get(ctx, dailyKey(userID, now))
	monthlyCmd := pipe.Get(ctx, monthlyKey(userID, now))
	pipe.ZRemRangeByScore(ctx, velocity5mKey(userID), "-inf", cutoff)
	velCmd := pipe.ZCard(ctx, velocity5mKey(userID))

	if _, err := pipe.Exec(ctx); err != nil && err != redis.Nil {
		return domain.UsageSnapshot{}, err
	}

	dailyVal, err := parseRedisInt64(dailyCmd)
	if err != nil {
		return domain.UsageSnapshot{}, err
	}
	monthlyVal, err := parseRedisInt64(monthlyCmd)
	if err != nil {
		return domain.UsageSnapshot{}, err
	}
	velCount, err := velCmd.Result()
	if err != nil && err != redis.Nil {
		return domain.UsageSnapshot{}, err
	}

	return domain.UsageSnapshot{
		DailyUsedVnd:   dailyVal,
		MonthlyUsedVnd: monthlyVal,
		TxCount5m:      velCount,
	}, nil
}

func (r *RuntimeStore) RecordTransactionUsage(ctx context.Context, userID string, amountVnd int64, now time.Time) error {
	tsMs := now.UTC().UnixMilli()
	cutoff := strconv.FormatInt(now.UTC().Add(-5*time.Minute).UnixMilli(), 10)
	member := fmt.Sprintf("%d:%s", tsMs, uuid.NewString())

	dk := dailyKey(userID, now)
	mk := monthlyKey(userID, now)
	vk := velocity5mKey(userID)

	pipe := r.client.TxPipeline()
	pipe.IncrBy(ctx, dk, amountVnd)
	pipe.Expire(ctx, dk, 48*time.Hour)
	pipe.IncrBy(ctx, mk, amountVnd)
	pipe.Expire(ctx, mk, 35*24*time.Hour)
	pipe.ZAdd(ctx, vk, redis.Z{Score: float64(tsMs), Member: member})
	pipe.ZRemRangeByScore(ctx, vk, "-inf", cutoff)
	pipe.Expire(ctx, vk, 10*time.Minute)
	_, err := pipe.Exec(ctx)
	return err
}

func (r *RuntimeStore) GetPublishedRules(ctx context.Context) ([]domain.DynamicRule, bool, error) {
	raw, err := r.client.Get(ctx, publishedRulesKey).Bytes()
	if err == redis.Nil {
		return nil, false, nil
	}
	if err != nil {
		return nil, false, err
	}
	var rules []domain.DynamicRule
	if err := json.Unmarshal(raw, &rules); err != nil {
		return nil, false, err
	}
	return rules, true, nil
}

func (r *RuntimeStore) SetPublishedRules(ctx context.Context, rules []domain.DynamicRule, ttl time.Duration) error {
	raw, err := json.Marshal(rules)
	if err != nil {
		return err
	}
	return r.client.Set(ctx, publishedRulesKey, raw, ttl).Err()
}

func (r *RuntimeStore) InvalidateRuleCache(ctx context.Context) error {
	return r.client.Del(ctx, publishedRulesKey).Err()
}

func parseRedisInt64(cmd *redis.StringCmd) (int64, error) {
	val, err := cmd.Result()
	if err == redis.Nil {
		return 0, nil
	}
	if err != nil {
		return 0, err
	}
	parsed, err := strconv.ParseInt(val, 10, 64)
	if err != nil {
		return 0, err
	}
	return parsed, nil
}
