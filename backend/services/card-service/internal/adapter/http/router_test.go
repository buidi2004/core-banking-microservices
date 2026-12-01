package httpadapter_test

import (
	"bytes"
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	httpadapter "github.com/senhong/core-banking/card-service/internal/adapter/http"
	"github.com/senhong/core-banking/card-service/internal/app"
	"github.com/senhong/core-banking/card-service/internal/domain"
	"github.com/stretchr/testify/require"
)

type routerMemRepo struct {
	cards map[string]domain.Card
}

func (r *routerMemRepo) ListByUserID(_ context.Context, userID string) ([]domain.Card, error) {
	var out []domain.Card
	for _, c := range r.cards {
		if c.UserID == userID {
			out = append(out, c)
		}
	}
	return out, nil
}
func (r *routerMemRepo) ListAll(_ context.Context, _ int) ([]domain.Card, error) {
	var out []domain.Card
	for _, c := range r.cards {
		out = append(out, c)
	}
	return out, nil
}
func (r *routerMemRepo) FindByID(_ context.Context, cardID string) (domain.Card, error) {
	c, ok := r.cards[cardID]
	if !ok {
		return domain.Card{}, domain.ErrCardNotFound
	}
	return c, nil
}
func (r *routerMemRepo) FindByIDAndUser(_ context.Context, cardID, userID string) (domain.Card, error) {
	c, ok := r.cards[cardID]
	if !ok || c.UserID != userID {
		return domain.Card{}, domain.ErrCardNotFound
	}
	return c, nil
}
func (r *routerMemRepo) CreateCards(_ context.Context, cards []domain.Card) ([]domain.Card, error) {
	for _, c := range cards {
		r.cards[c.ID] = c
	}
	return cards, nil
}
func (r *routerMemRepo) SaveCard(_ context.Context, card domain.Card) (domain.Card, error) {
	r.cards[card.ID] = card
	return card, nil
}
func (r *routerMemRepo) FindAuthByIdempotencyKey(context.Context, string) (domain.AuthorizeDecision, bool, error) {
	return domain.AuthorizeDecision{}, false, nil
}
func (r *routerMemRepo) ApplyAuthorization(_ context.Context, card domain.Card, _ domain.AuthorizeRequest, _ domain.AuthorizeDecision) error {
	r.cards[card.ID] = card
	return nil
}
func (r *routerMemRepo) ReverseAuthorization(context.Context, string, string, string, int64) (bool, error) {
	return true, nil
}

type noopPub struct{}

func (noopPub) PublishStatusChanged(context.Context, domain.Card, string, string, string, *string, time.Time) {
}
func (noopPub) PublishAuthorization(context.Context, domain.Card, domain.AuthorizeRequest, domain.AuthorizeDecision, time.Time) {
}

func TestHttpRouter_MatchesCardsGoldenContract(t *testing.T) {
	goldenPath := filepath.Join("..", "..", "..", "..", "..", "..", "contracts", "golden", "cards", "cards_api_golden.v1.json")
	rawGolden, err := os.ReadFile(goldenPath)
	require.NoError(t, err)

	var golden struct {
		Endpoints []struct {
			Name                 string            `json:"name"`
			Method               string            `json:"method"`
			Path                 string            `json:"path"`
			Headers              map[string]string `json:"headers"`
			RequestBody          any               `json:"requestBody"`
			ExpectedStatus       int               `json:"expectedStatus"`
			ExpectedEnvelope     map[string]any    `json:"expectedEnvelope"`
			ExpectedStarterTypes []string          `json:"expectedStarterPackTypes"`
			RequiredCardFields   []string          `json:"requiredCardFields"`
			ExpectedDataSubset   map[string]any    `json:"expectedDataSubset"`
		} `json:"endpoints"`
	}
	require.NoError(t, json.Unmarshal(rawGolden, &golden))

	svc := app.NewCardService(&routerMemRepo{cards: map[string]domain.Card{}}, noopPub{})
	router := httpadapter.NewRouter(svc, httpadapter.AuthConfig{
		InternalAPIKey: "test-internal-key",
		RequireAuth:    true,
	}, nil)

	// Unauthenticated call returns 401
	recUnauth := httptest.NewRecorder()
	router.ServeHTTP(recUnauth, httptest.NewRequest(http.MethodGet, "/api/v1/cards", nil))
	require.Equal(t, http.StatusUnauthorized, recUnauth.Code)

	// Customer blocked on /admin returns 403
	reqCustAdmin := httptest.NewRequest(http.MethodGet, "/api/v1/cards/admin", nil)
	reqCustAdmin.Header.Set("X-Internal-Key", "test-internal-key")
	reqCustAdmin.Header.Set("X-User-Roles", "ROLE_USER")
	recCustAdmin := httptest.NewRecorder()
	router.ServeHTTP(recCustAdmin, reqCustAdmin)
	require.Equal(t, http.StatusForbidden, recCustAdmin.Code)

	// 1. GET starter pack
	getSpec := golden.Endpoints[0]
	req1 := httptest.NewRequest(getSpec.Method, getSpec.Path, nil)
	req1.Header.Set("X-Internal-Key", "test-internal-key")
	for k, v := range getSpec.Headers {
		req1.Header.Set(k, v)
	}
	rec1 := httptest.NewRecorder()
	router.ServeHTTP(rec1, req1)
	require.Equal(t, getSpec.ExpectedStatus, rec1.Code)
	var body1 map[string]any
	require.NoError(t, json.Unmarshal(rec1.Body.Bytes(), &body1))
	require.Equal(t, true, body1["success"])
	require.Equal(t, getSpec.ExpectedEnvelope["message"], body1["message"])
	cards := body1["data"].([]any)
	require.Len(t, cards, 3)
	for _, f := range getSpec.RequiredCardFields {
		require.Contains(t, cards[0].(map[string]any), f)
	}

	// 2. POST /issue
	issueSpec := golden.Endpoints[1]
	b2, _ := json.Marshal(issueSpec.RequestBody)
	req2 := httptest.NewRequest(issueSpec.Method, issueSpec.Path, bytes.NewReader(b2))
	req2.Header.Set("X-Internal-Key", "test-internal-key")
	for k, v := range issueSpec.Headers {
		req2.Header.Set(k, v)
	}
	rec2 := httptest.NewRecorder()
	router.ServeHTTP(rec2, req2)
	require.Equal(t, issueSpec.ExpectedStatus, rec2.Code)
	var body2 map[string]any
	require.NoError(t, json.Unmarshal(rec2.Body.Bytes(), &body2))
	issuedData := body2["data"].(map[string]any)
	issuedID := issuedData["id"].(string)
	for k, v := range issueSpec.ExpectedDataSubset {
		require.EqualValues(t, v, issuedData[k], k)
	}

	// 3. PATCH /{id}/status
	stSpec := golden.Endpoints[2]
	b3, _ := json.Marshal(stSpec.RequestBody)
	req3 := httptest.NewRequest(stSpec.Method, strings.ReplaceAll(stSpec.Path, "{id}", issuedID), bytes.NewReader(b3))
	req3.Header.Set("X-Internal-Key", "test-internal-key")
	for k, v := range stSpec.Headers {
		req3.Header.Set(k, v)
	}
	rec3 := httptest.NewRecorder()
	router.ServeHTTP(rec3, req3)
	require.Equal(t, stSpec.ExpectedStatus, rec3.Code)
	var body3 map[string]any
	require.NoError(t, json.Unmarshal(rec3.Body.Bytes(), &body3))
	require.Equal(t, "LOCKED", body3["data"].(map[string]any)["status"])

	// 4. PUT /{id}/settings
	setSpec := golden.Endpoints[3]
	b4, _ := json.Marshal(setSpec.RequestBody)
	req4 := httptest.NewRequest(setSpec.Method, strings.ReplaceAll(setSpec.Path, "{id}", issuedID), bytes.NewReader(b4))
	req4.Header.Set("X-Internal-Key", "test-internal-key")
	for k, v := range setSpec.Headers {
		req4.Header.Set(k, v)
	}
	rec4 := httptest.NewRecorder()
	router.ServeHTTP(rec4, req4)
	require.Equal(t, setSpec.ExpectedStatus, rec4.Code)
	var body4 map[string]any
	require.NoError(t, json.Unmarshal(rec4.Body.Bytes(), &body4))
	for k, v := range setSpec.ExpectedDataSubset {
		require.EqualValues(t, v, body4["data"].(map[string]any)[k], k)
	}

	// 5. Staff /admin list returns 4 cards
	reqAdm := httptest.NewRequest(http.MethodGet, "/api/v1/cards/admin", nil)
	reqAdm.Header.Set("X-Internal-Key", "test-internal-key")
	reqAdm.Header.Set("X-User-Roles", "ROLE_MANAGER")
	recAdm := httptest.NewRecorder()
	router.ServeHTTP(recAdm, reqAdm)
	require.Equal(t, http.StatusOK, recAdm.Code)
}
