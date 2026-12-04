package httpadapter

import (
	"crypto/subtle"
	"encoding/json"
	"errors"
	"net/http"
	"strings"

	"github.com/go-chi/chi/v5"
	"github.com/golang-jwt/jwt/v5"
	"github.com/google/uuid"
	"github.com/prometheus/client_golang/prometheus/promhttp"
	"github.com/senhong/core-banking/card-service/internal/app"
	"github.com/senhong/core-banking/card-service/internal/domain"
)

type AuthConfig struct {
	InternalAPIKey string
	JWTSecret      string
	RequireAuth    bool
}

type apiResponse struct {
	Success   bool    `json:"success"`
	Message   string  `json:"message"`
	Data      any     `json:"data"`
	Error     *string `json:"error"`
	ErrorCode *string `json:"errorCode"`
}

func NewRouter(svc *app.CardService, auth AuthConfig, readinessCheck func() error) http.Handler {
	r := chi.NewRouter()
	r.Use(traceMiddleware)

	r.Get("/healthz", func(w http.ResponseWriter, _ *http.Request) {
		writeSuccess(w, "UP", map[string]string{"status": "UP", "service": "card-service"})
	})
	r.Get("/readyz", func(w http.ResponseWriter, _ *http.Request) {
		if readinessCheck != nil {
			if err := readinessCheck(); err != nil {
				writeError(w, http.StatusServiceUnavailable, "NOT_READY", err.Error())
				return
			}
		}
		writeSuccess(w, "READY", map[string]string{"status": "READY", "database": "UP"})
	})
	r.Handle("/metrics", promhttp.Handler())

	r.Route("/api/v1/cards", func(api chi.Router) {
		api.Use(authMiddleware(auth))

		api.Get("/", func(w http.ResponseWriter, req *http.Request) {
			userID := headerOrDefault(req, "X-User-Id", "test-user")
			userName := req.Header.Get("X-User-Name")
			cards, err := svc.GetUserCards(req.Context(), userID, userName)
			if err != nil {
				writeError(w, http.StatusInternalServerError, "CARD_LIST_ERROR", err.Error())
				return
			}
			writeSuccess(w, "Danh sách thẻ thanh toán", cards)
		})

		api.Post("/issue", func(w http.ResponseWriter, req *http.Request) {
			var body struct {
				Type            string  `json:"type"`
				Physical        *bool   `json:"physical"`
				DeliveryAddress *string `json:"deliveryAddress"`
				UserID          string  `json:"userId"`
				TargetUserID    string  `json:"targetUserId"`
				HolderName      string  `json:"holderName"`
			}
			if err := json.NewDecoder(req.Body).Decode(&body); err != nil || strings.TrimSpace(body.Type) == "" {
				writeError(w, http.StatusBadRequest, "BAD_REQUEST", "Loại thẻ không hợp lệ")
				return
			}
			userID := headerOrDefault(req, "X-User-Id", "test-user")
			userName := req.Header.Get("X-User-Name")
			if isStaffRole(resolveRoles(req)) {
				if target := strings.TrimSpace(body.TargetUserID); target != "" {
					userID = target
				} else if target := strings.TrimSpace(body.UserID); target != "" {
					userID = target
				}
				if holder := strings.TrimSpace(body.HolderName); holder != "" {
					userName = holder
				}
			}
			card, err := svc.IssueCard(req.Context(), userID, userName, app.IssueCardInput{
				Type:            body.Type,
				Physical:        body.Physical,
				DeliveryAddress: body.DeliveryAddress,
			})
			if err != nil {
				writeError(w, http.StatusBadRequest, "CARD_ISSUE_ERROR", err.Error())
				return
			}
			writeSuccess(w, "Phát hành thẻ thành công", card)
		})

		api.Patch("/{id}/status", func(w http.ResponseWriter, req *http.Request) {
			cardID := chi.URLParam(req, "id")
			userID := headerOrDefault(req, "X-User-Id", "test-user")
			var body struct {
				Status string `json:"status"`
			}
			if err := json.NewDecoder(req.Body).Decode(&body); err != nil || strings.TrimSpace(body.Status) == "" {
				writeError(w, http.StatusBadRequest, "BAD_REQUEST", "Trạng thái thẻ không hợp lệ")
				return
			}
			card, err := svc.UpdateCardStatus(req.Context(), userID, cardID, body.Status, userID, false)
			if err != nil {
				mapDomainErr(w, err)
				return
			}
			writeSuccess(w, "Cập nhật trạng thái thẻ thành công", card)
		})

		api.Put("/{id}/settings", func(w http.ResponseWriter, req *http.Request) {
			cardID := chi.URLParam(req, "id")
			userID := headerOrDefault(req, "X-User-Id", "test-user")
			var body struct {
				OnlinePayment *bool    `json:"onlinePayment"`
				IntlPayment   *bool    `json:"intlPayment"`
				Contactless   *bool    `json:"contactless"`
				AtmWithdraw   *bool    `json:"atmWithdraw"`
				Limit         *float64 `json:"limit"`
			}
			if err := json.NewDecoder(req.Body).Decode(&body); err != nil {
				writeError(w, http.StatusBadRequest, "BAD_REQUEST", "Invalid JSON payload")
				return
			}
			var limPtr *int64
			if body.Limit != nil {
				v := int64(*body.Limit)
				limPtr = &v
			}
			adminOverride := isStaffRole(resolveRoles(req))
			card, err := svc.UpdateCardSettings(req.Context(), userID, cardID, app.UpdateSettingsInput{
				OnlinePayment: body.OnlinePayment,
				IntlPayment:   body.IntlPayment,
				Contactless:   body.Contactless,
				AtmWithdraw:   body.AtmWithdraw,
				Limit:         limPtr,
			}, adminOverride)
			if err != nil {
				mapDomainErr(w, err)
				return
			}
			writeSuccess(w, "Cập nhật tính năng thẻ thành công", card)
		})

		api.Post("/{id}/authorize", func(w http.ResponseWriter, req *http.Request) {
			cardID := chi.URLParam(req, "id")
			var body struct {
				AmountVnd        int64  `json:"amountVnd"`
				Currency         string `json:"currency"`
				Channel          string `json:"channel"`
				MerchantID       string `json:"merchantId"`
				MCC              string `json:"mcc"`
				STAN             string `json:"stan"`
				RRN              string `json:"rrn"`
				PinBlockVerified bool   `json:"pinBlockVerified"`
				International    bool   `json:"international"`
			}
			if err := json.NewDecoder(req.Body).Decode(&body); err != nil {
				writeError(w, http.StatusBadRequest, "BAD_REQUEST", "Invalid JSON payload")
				return
			}
			ch, err := domain.ParseAuthChannel(body.Channel)
			if err != nil {
				writeError(w, http.StatusBadRequest, "BAD_REQUEST", err.Error())
				return
			}
			authUserID := strings.TrimSpace(req.Header.Get("X-User-Id"))
			if isStaffRole(resolveRoles(req)) {
				authUserID = ""
			}
			dec, err := svc.AuthorizeTransaction(req.Context(), domain.AuthorizeRequest{
				IdempotencyKey:   strings.TrimSpace(req.Header.Get("X-Idempotency-Key")),
				TraceID:          strings.TrimSpace(req.Header.Get("X-Trace-Id")),
				CardID:           cardID,
				UserID:           authUserID,
				MTI:              "0100",
				AmountVnd:        body.AmountVnd,
				Currency:         body.Currency,
				Channel:          ch,
				MerchantID:       body.MerchantID,
				MCC:              body.MCC,
				STAN:             body.STAN,
				RRN:              body.RRN,
				PinBlockVerified: body.PinBlockVerified,
				International:    body.International,
			})
			if err != nil {
				mapDomainErr(w, err)
				return
			}
			writeSuccess(w, "Authorization processed", dec)
		})

		api.Get("/admin", func(w http.ResponseWriter, req *http.Request) {
			if auth.RequireAuth && !isStaffRole(resolveRoles(req)) {
				writeError(w, http.StatusForbidden, "FORBIDDEN", "Staff role required")
				return
			}
			cards, err := svc.ListAllCardsAdmin(req.Context())
			if err != nil {
				writeError(w, http.StatusInternalServerError, "CARD_ADMIN_LIST_ERROR", err.Error())
				return
			}
			writeSuccess(w, "Danh sách thẻ toàn hệ thống", cards)
		})

		api.Patch("/admin/{id}/status", func(w http.ResponseWriter, req *http.Request) {
			if auth.RequireAuth && !isStaffRole(resolveRoles(req)) {
				writeError(w, http.StatusForbidden, "FORBIDDEN", "Staff role required")
				return
			}
			cardID := chi.URLParam(req, "id")
			actor := headerOrDefault(req, "X-User-Id", "staff")
			var body struct {
				Status string `json:"status"`
			}
			if err := json.NewDecoder(req.Body).Decode(&body); err != nil || strings.TrimSpace(body.Status) == "" {
				writeError(w, http.StatusBadRequest, "BAD_REQUEST", "Trạng thái thẻ không hợp lệ")
				return
			}
			card, err := svc.UpdateCardStatus(req.Context(), "", cardID, body.Status, actor, true)
			if err != nil {
				mapDomainErr(w, err)
				return
			}
			writeSuccess(w, "Cập nhật trạng thái thẻ thành công", card)
		})
	})

	return r
}

func authMiddleware(auth AuthConfig) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, req *http.Request) {
			if !auth.RequireAuth {
				next.ServeHTTP(w, req)
				return
			}

			internalKey := req.Header.Get("X-Internal-Key")
			authenticated := false
			if auth.InternalAPIKey != "" && internalKey != "" {
				if subtle.ConstantTimeCompare([]byte(internalKey), []byte(auth.InternalAPIKey)) == 1 {
					authenticated = true
				}
			}

			if !authenticated && auth.JWTSecret != "" {
				authHdr := req.Header.Get("Authorization")
				if strings.HasPrefix(authHdr, "Bearer ") {
					tokenStr := strings.TrimPrefix(authHdr, "Bearer ")
					claims := jwt.MapClaims{}
					tok, err := jwt.ParseWithClaims(tokenStr, claims, func(t *jwt.Token) (any, error) {
						if _, ok := t.Method.(*jwt.SigningMethodHMAC); !ok {
							return nil, errors.New("unexpected signing method")
						}
						return []byte(auth.JWTSecret), nil
					})
					if err == nil && tok != nil && tok.Valid {
						authenticated = true
						if strings.TrimSpace(req.Header.Get("X-User-Id")) == "" {
							if sub, ok := claims["sub"].(string); ok && sub != "" {
								req.Header.Set("X-User-Id", sub)
							}
						}
						if resolveRoles(req) == "" {
							var extracted []string
							if r, ok := claims["role"].(string); ok && r != "" {
								extracted = append(extracted, r)
							}
							if rs, ok := claims["roles"].([]any); ok {
								for _, item := range rs {
									if s, ok := item.(string); ok && s != "" {
										extracted = append(extracted, s)
									}
								}
							}
							if len(extracted) > 0 {
								req.Header.Set("X-User-Roles", strings.Join(extracted, ","))
							}
						}
					}
				}
			}

			if !authenticated {
				writeError(w, http.StatusUnauthorized, "UNAUTHORIZED", "Missing or invalid authentication")
				return
			}
			next.ServeHTTP(w, req)
		})
	}
}

func traceMiddleware(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, req *http.Request) {
		traceID := strings.TrimSpace(req.Header.Get("X-Trace-Id"))
		if traceID == "" {
			traceID = uuid.NewString()
			req.Header.Set("X-Trace-Id", traceID)
		}
		w.Header().Set("X-Trace-Id", traceID)
		next.ServeHTTP(w, req)
	})
}

func resolveRoles(req *http.Request) string {
	r := strings.TrimSpace(req.Header.Get("X-User-Roles"))
	if r == "" {
		r = strings.TrimSpace(req.Header.Get("X-User-Role"))
	}
	return r
}

func isStaffRole(roles string) bool {
	u := strings.ToUpper(roles)
	return strings.Contains(u, "TELLER") || strings.Contains(u, "MANAGER") || strings.Contains(u, "ADMIN")
}

func headerOrDefault(req *http.Request, key, fallback string) string {
	v := strings.TrimSpace(req.Header.Get(key))
	if v == "" {
		return fallback
	}
	return v
}

func mapDomainErr(w http.ResponseWriter, err error) {
	switch {
	case errors.Is(err, domain.ErrCardNotFound):
		writeError(w, http.StatusNotFound, "NOT_FOUND", err.Error())
	case errors.Is(err, domain.ErrInvalidStatus), errors.Is(err, domain.ErrInvalidLimit), errors.Is(err, domain.ErrInvalidCardType), errors.Is(err, domain.ErrInvalidAmount):
		writeError(w, http.StatusBadRequest, "BAD_REQUEST", err.Error())
	default:
		writeError(w, http.StatusBadRequest, "BAD_REQUEST", err.Error())
	}
}

func writeSuccess(w http.ResponseWriter, msg string, data any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(http.StatusOK)
	_ = json.NewEncoder(w).Encode(apiResponse{
		Success: true,
		Message: msg,
		Data:    data,
	})
}

func writeError(w http.ResponseWriter, statusCode int, code, msg string) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(statusCode)
	_ = json.NewEncoder(w).Encode(apiResponse{
		Success:   false,
		Message:   msg,
		Data:      nil,
		Error:     &msg,
		ErrorCode: &code,
	})
}
