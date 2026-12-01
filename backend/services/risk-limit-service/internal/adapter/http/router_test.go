package httpadapter_test

import (
	"bytes"
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/alicebob/miniredis/v2"
	"github.com/redis/go-redis/v9"
	httpadapter "github.com/senhong/core-banking/risk-limit-service/internal/adapter/http"
	kafkaadapter "github.com/senhong/core-banking/risk-limit-service/internal/adapter/kafka"
	redisadapter "github.com/senhong/core-banking/risk-limit-service/internal/adapter/redis"
	"github.com/senhong/core-banking/risk-limit-service/internal/app"
	"github.com/senhong/core-banking/risk-limit-service/internal/domain"
	"github.com/stretchr/testify/require"
)

type httpTestRepo struct {
	rules  []domain.DynamicRule
	limits map[string]domain.LimitPolicy
}

func (r *httpTestRepo) ResolveEffectiveLimit(ctx context.Context, userID, kycTier, channel string) (domain.LimitPolicy, error) {
	if p, ok := r.limits["KYC_TIER:"+kycTier]; ok {
		return p, nil
	}
	return domain.LimitPolicy{}, domain.ErrLimitNotFound
}
func (r *httpTestRepo) ListLimits(context.Context) ([]domain.LimitPolicy, error) {
	var out []domain.LimitPolicy
	for _, p := range r.limits {
		out = append(out, p)
	}
	return out, nil
}
func (r *httpTestRepo) UpsertLimit(ctx context.Context, p domain.LimitPolicy) (domain.LimitPolicy, error) {
	if p.ID == "" {
		p.ID = "lim-" + p.TargetID
	}
	r.limits[string(p.TargetType)+":"+p.TargetID] = p
	return p, nil
}
func (r *httpTestRepo) ListRules(context.Context) ([]domain.DynamicRule, error) { return r.rules, nil }
func (r *httpTestRepo) ListPublishedRules(context.Context) ([]domain.DynamicRule, error) {
	return r.rules, nil
}
func (r *httpTestRepo) CreateDraftRule(ctx context.Context, rule domain.DynamicRule) (domain.DynamicRule, error) {
	rule.ID = "rule-1"
	r.rules = append(r.rules, rule)
	return rule, nil
}
func (r *httpTestRepo) PublishRule(ctx context.Context, id string) (domain.DynamicRule, error) {
	for i := range r.rules {
		if r.rules[i].ID == id {
			r.rules[i].Published = true
			return r.rules[i], nil
		}
	}
	return domain.DynamicRule{}, app.ErrRuleNotFound
}
func (r *httpTestRepo) SaveDecision(context.Context, domain.RiskEvaluation) error { return nil }
func (r *httpTestRepo) ListDecisions(context.Context, string, string, int) ([]domain.RiskEvaluation, error) {
	return nil, nil
}
func (r *httpTestRepo) MarkEventProcessed(context.Context, string, string) (bool, error) {
	return true, nil
}

func TestHttpRouter_AuthRbacAndEndpoints(t *testing.T) {
	mr := miniredis.RunT(t)
	rc := redis.NewClient(&redis.Options{Addr: mr.Addr()})
	defer rc.Close()

	repo := &httpTestRepo{
		limits: map[string]domain.LimitPolicy{
			"KYC_TIER:TIER_2": {
				ID:                     "lim-t2",
				TargetType:             domain.TargetKycTier,
				TargetID:               "TIER_2",
				PerTransactionLimitVnd: 50_000_000,
				DailyLimitVnd:          50_000_000,
				MonthlyLimitVnd:        300_000_000,
			},
		},
	}
	svc := app.NewRiskService(repo, redisadapter.NewRuntimeStore(rc), kafkaadapter.NoopPublisher{}, app.DefaultServiceConfig())
	router := httpadapter.NewRouter(svc, httpadapter.AuthConfig{
		InternalAPIKey: "internal-secret",
		RequireAuth:    true,
	}, nil)

	// 1. Healthz is open
	reqHealth := httptest.NewRequest(http.MethodGet, "/healthz", nil)
	recHealth := httptest.NewRecorder()
	router.ServeHTTP(recHealth, reqHealth)
	require.Equal(t, http.StatusOK, recHealth.Code)

	// 2. Unauthenticated admin endpoint -> 401
	reqUnauth := httptest.NewRequest(http.MethodGet, "/api/v1/risk/rules", nil)
	recUnauth := httptest.NewRecorder()
	router.ServeHTTP(recUnauth, reqUnauth)
	require.Equal(t, http.StatusUnauthorized, recUnauth.Code)

	// 3. Customer role -> 403
	reqCust := httptest.NewRequest(http.MethodGet, "/api/v1/risk/rules", nil)
	reqCust.Header.Set("X-Internal-Key", "internal-secret")
	reqCust.Header.Set("X-User-Role", "ROLE_CUSTOMER")
	recCust := httptest.NewRecorder()
	router.ServeHTTP(recCust, reqCust)
	require.Equal(t, http.StatusForbidden, recCust.Code)

	// 4. Admin dry-run evaluate -> 200 ApiResponse{success:true}
	body, _ := json.Marshal(map[string]any{
		"transactionId":   "tx-http-1",
		"userId":          "u-1",
		"amountVnd":       1_000_000,
		"transactionType": "TRANSFER",
		"channel":         "APP",
		"kycTier":         "TIER_2",
	})
	reqEval := httptest.NewRequest(http.MethodPost, "/api/v1/risk/evaluate", bytes.NewReader(body))
	reqEval.Header.Set("Content-Type", "application/json")
	reqEval.Header.Set("X-Internal-Key", "internal-secret")
	reqEval.Header.Set("X-User-Role", "ROLE_ADMIN")
	recEval := httptest.NewRecorder()
	router.ServeHTTP(recEval, reqEval)
	require.Equal(t, http.StatusOK, recEval.Code)

	var env map[string]any
	require.NoError(t, json.Unmarshal(recEval.Body.Bytes(), &env))
	require.Equal(t, true, env["success"])

	// 5. Readyz + Prometheus /metrics
	recReady := httptest.NewRecorder()
	router.ServeHTTP(recReady, httptest.NewRequest(http.MethodGet, "/readyz", nil))
	require.Equal(t, http.StatusOK, recReady.Code)

	recMetrics := httptest.NewRecorder()
	router.ServeHTTP(recMetrics, httptest.NewRequest(http.MethodGet, "/metrics", nil))
	require.Equal(t, http.StatusOK, recMetrics.Code)
	require.Contains(t, recMetrics.Body.String(), "go_goroutines")

	// 6. Admin CRUD: create draft rule -> publish -> upsert limit -> list decisions
	ruleBody, _ := json.Marshal(map[string]any{
		"code":       "HTTP_RULE",
		"name":       "Block large ecom",
		"priority":   5,
		"action":     "BLOCK",
		"scoreDelta": 90,
		"condition":  map[string]any{"minAmountVnd": 10000000},
	})
	reqCreateRule := httptest.NewRequest(http.MethodPost, "/api/v1/risk/rules", bytes.NewReader(ruleBody))
	reqCreateRule.Header.Set("Content-Type", "application/json")
	reqCreateRule.Header.Set("X-Internal-Key", "internal-secret")
	reqCreateRule.Header.Set("X-User-Role", "ROLE_ADMIN")
	recCreateRule := httptest.NewRecorder()
	router.ServeHTTP(recCreateRule, reqCreateRule)
	require.Equal(t, http.StatusOK, recCreateRule.Code)

	reqPub := httptest.NewRequest(http.MethodPost, "/api/v1/risk/rules/rule-1/publish", nil)
	reqPub.Header.Set("X-Internal-Key", "internal-secret")
	reqPub.Header.Set("X-User-Role", "ROLE_RISK_OFFICER")
	recPub := httptest.NewRecorder()
	router.ServeHTTP(recPub, reqPub)
	require.Equal(t, http.StatusOK, recPub.Code)

	limBody, _ := json.Marshal(map[string]any{
		"targetType":             "USER",
		"targetId":               "u-custom",
		"perTransactionLimitVnd": 10000000,
		"dailyLimitVnd":          20000000,
		"monthlyLimitVnd":        50000000,
	})
	reqLim := httptest.NewRequest(http.MethodPut, "/api/v1/risk/limits", bytes.NewReader(limBody))
	reqLim.Header.Set("Content-Type", "application/json")
	reqLim.Header.Set("X-Internal-Key", "internal-secret")
	reqLim.Header.Set("X-User-Role", "ROLE_MANAGER")
	recLim := httptest.NewRecorder()
	router.ServeHTTP(recLim, reqLim)
	require.Equal(t, http.StatusOK, recLim.Code)

	reqDec := httptest.NewRequest(http.MethodGet, "/api/v1/risk/decisions", nil)
	reqDec.Header.Set("X-Internal-Key", "internal-secret")
	reqDec.Header.Set("X-User-Role", "ROLE_ADMIN")
	recDec := httptest.NewRecorder()
	router.ServeHTTP(recDec, reqDec)
	require.Equal(t, http.StatusOK, recDec.Code)

	// 7. Teller: read-only GET allowed (200), mutations blocked (403)
	reqTellerGet := httptest.NewRequest(http.MethodGet, "/api/v1/risk/limits", nil)
	reqTellerGet.Header.Set("X-Internal-Key", "internal-secret")
	reqTellerGet.Header.Set("X-User-Role", "ROLE_TELLER")
	recTellerGet := httptest.NewRecorder()
	router.ServeHTTP(recTellerGet, reqTellerGet)
	require.Equal(t, http.StatusOK, recTellerGet.Code)

	reqTellerWrite := httptest.NewRequest(http.MethodPost, "/api/v1/risk/rules", bytes.NewReader(ruleBody))
	reqTellerWrite.Header.Set("Content-Type", "application/json")
	reqTellerWrite.Header.Set("X-Internal-Key", "internal-secret")
	reqTellerWrite.Header.Set("X-User-Role", "ROLE_TELLER")
	recTellerWrite := httptest.NewRecorder()
	router.ServeHTTP(recTellerWrite, reqTellerWrite)
	require.Equal(t, http.StatusForbidden, recTellerWrite.Code)
}
