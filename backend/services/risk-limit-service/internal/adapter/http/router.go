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
	"github.com/senhong/core-banking/risk-limit-service/internal/app"
	"github.com/senhong/core-banking/risk-limit-service/internal/domain"
)

type AuthConfig struct {
	InternalAPIKey string
	JWTSecret      string
	RequireAuth    bool
}

type apiResponse struct {
	Success   bool   `json:"success"`
	Message   string `json:"message"`
	Data      any    `json:"data,omitempty"`
	Error     string `json:"error,omitempty"`
	ErrorCode string `json:"errorCode,omitempty"`
}

func NewRouter(svc *app.RiskService, auth AuthConfig, readinessCheck func() error) http.Handler {
	r := chi.NewRouter()
	r.Use(traceMiddleware)

	r.Get("/healthz", func(w http.ResponseWriter, req *http.Request) {
		writeJSON(w, http.StatusOK, apiResponse{Success: true, Message: "UP", Data: map[string]string{"status": "UP"}})
	})
	r.Get("/readyz", func(w http.ResponseWriter, req *http.Request) {
		if readinessCheck != nil {
			if err := readinessCheck(); err != nil {
				writeError(w, http.StatusServiceUnavailable, "NOT_READY", err.Error())
				return
			}
		}
		writeJSON(w, http.StatusOK, apiResponse{Success: true, Message: "READY", Data: map[string]string{"status": "READY"}})
	})
	r.Handle("/metrics", promhttp.Handler())

	r.Route("/api/v1/risk", func(api chi.Router) {
		api.Use(adminAuthMiddleware(auth))

		api.Get("/rules", func(w http.ResponseWriter, req *http.Request) {
			rules, err := svc.ListRules(req.Context())
			if err != nil {
				writeError(w, http.StatusInternalServerError, "LIST_RULES_ERROR", err.Error())
				return
			}
			writeJSON(w, http.StatusOK, apiResponse{Success: true, Message: "Danh sách risk rules", Data: rules})
		})

		api.Post("/rules", func(w http.ResponseWriter, req *http.Request) {
			var body struct {
				Code       string          `json:"code"`
				Name       string          `json:"name"`
				Version    int             `json:"version"`
				Priority   int             `json:"priority"`
				Action     domain.Decision `json:"action"`
				ScoreDelta int32           `json:"scoreDelta"`
				Enabled    *bool           `json:"enabled"`
				Condition  json.RawMessage `json:"condition"`
			}
			if err := json.NewDecoder(req.Body).Decode(&body); err != nil {
				writeError(w, http.StatusBadRequest, "BAD_REQUEST", "Invalid JSON payload")
				return
			}
			cond, err := domain.ParseRuleCondition(body.Condition)
			if err != nil {
				writeError(w, http.StatusBadRequest, "VALIDATION_ERROR", err.Error())
				return
			}
			enabled := true
			if body.Enabled != nil {
				enabled = *body.Enabled
			}
			created, err := svc.CreateDraftRule(req.Context(), domain.DynamicRule{
				Code:       body.Code,
				Name:       body.Name,
				Version:    body.Version,
				Priority:   body.Priority,
				Action:     body.Action,
				ScoreDelta: body.ScoreDelta,
				Enabled:    enabled,
				Condition:  cond,
				CreatedBy:  headerOrDefault(req, "X-User-Id", "admin"),
			})
			if err != nil {
				writeError(w, http.StatusBadRequest, "VALIDATION_ERROR", err.Error())
				return
			}
			writeJSON(w, http.StatusOK, apiResponse{Success: true, Message: "Đã tạo draft rule", Data: created})
		})

		api.Post("/rules/{id}/publish", func(w http.ResponseWriter, req *http.Request) {
			id := chi.URLParam(req, "id")
			pub, err := svc.PublishRule(req.Context(), id)
			if err != nil {
				if errors.Is(err, app.ErrRuleNotFound) {
					writeError(w, http.StatusNotFound, "RULE_NOT_FOUND", err.Error())
					return
				}
				writeError(w, http.StatusInternalServerError, "PUBLISH_ERROR", err.Error())
				return
			}
			writeJSON(w, http.StatusOK, apiResponse{Success: true, Message: "Đã publish rule và làm mới cache", Data: pub})
		})

		api.Get("/limits", func(w http.ResponseWriter, req *http.Request) {
			limits, err := svc.ListLimits(req.Context())
			if err != nil {
				writeError(w, http.StatusInternalServerError, "LIST_LIMITS_ERROR", err.Error())
				return
			}
			writeJSON(w, http.StatusOK, apiResponse{Success: true, Message: "Danh sách hạn mức", Data: limits})
		})

		api.Put("/limits", func(w http.ResponseWriter, req *http.Request) {
			var body struct {
				TargetType             domain.TargetType `json:"targetType"`
				TargetID               string            `json:"targetId"`
				PerTransactionLimitVnd int64             `json:"perTransactionLimitVnd"`
				DailyLimitVnd          int64             `json:"dailyLimitVnd"`
				MonthlyLimitVnd        int64             `json:"monthlyLimitVnd"`
				Reason                 string            `json:"reason"`
			}
			if err := json.NewDecoder(req.Body).Decode(&body); err != nil {
				writeError(w, http.StatusBadRequest, "BAD_REQUEST", "Invalid JSON payload")
				return
			}
			saved, err := svc.UpsertLimit(req.Context(), domain.LimitPolicy{
				TargetType:             body.TargetType,
				TargetID:               body.TargetID,
				PerTransactionLimitVnd: body.PerTransactionLimitVnd,
				DailyLimitVnd:          body.DailyLimitVnd,
				MonthlyLimitVnd:        body.MonthlyLimitVnd,
				UpdatedBy:              headerOrDefault(req, "X-User-Id", "admin"),
			}, body.Reason)
			if err != nil {
				writeError(w, http.StatusBadRequest, "VALIDATION_ERROR", err.Error())
				return
			}
			writeJSON(w, http.StatusOK, apiResponse{Success: true, Message: "Đã cập nhật hạn mức", Data: saved})
		})

		api.Post("/evaluate", func(w http.ResponseWriter, req *http.Request) {
			var body struct {
				TransactionID   string `json:"transactionId"`
				UserID          string `json:"userId"`
				WalletID        string `json:"walletId"`
				AmountVnd       int64  `json:"amountVnd"`
				TransactionType string `json:"transactionType"`
				Channel         string `json:"channel"`
				KycTier         string `json:"kycTier"`
				DeviceID        string `json:"deviceId"`
				DeviceTrusted   *bool  `json:"deviceTrusted"`
				ShadowMode      bool   `json:"shadowMode"`
			}
			if err := json.NewDecoder(req.Body).Decode(&body); err != nil {
				writeError(w, http.StatusBadRequest, "BAD_REQUEST", "Invalid JSON payload")
				return
			}
			deviceTrusted := true
			if body.DeviceTrusted != nil {
				deviceTrusted = *body.DeviceTrusted
			}
			eval, err := svc.CheckRisk(req.Context(), domain.RiskInput{
				TransactionID:   body.TransactionID,
				TraceID:         req.Header.Get("X-Trace-Id"),
				UserID:          body.UserID,
				WalletID:        body.WalletID,
				AmountVnd:       body.AmountVnd,
				Currency:        "VND",
				TransactionType: body.TransactionType,
				Channel:         body.Channel,
				KycTier:         body.KycTier,
				DeviceID:        body.DeviceID,
				DeviceTrusted:   deviceTrusted,
				ShadowMode:      body.ShadowMode,
			})
			if err != nil {
				writeError(w, http.StatusBadRequest, "VALIDATION_ERROR", err.Error())
				return
			}
			writeJSON(w, http.StatusOK, apiResponse{Success: true, Message: "Đánh giá rủi ro hoàn tất", Data: eval})
		})

		api.Get("/decisions", func(w http.ResponseWriter, req *http.Request) {
			userID := req.URL.Query().Get("userId")
			txID := req.URL.Query().Get("transactionId")
			decs, err := svc.ListDecisions(req.Context(), userID, txID, 50)
			if err != nil {
				writeError(w, http.StatusInternalServerError, "LIST_DECISIONS_ERROR", err.Error())
				return
			}
			writeJSON(w, http.StatusOK, apiResponse{Success: true, Message: "Audit trail quyết định rủi ro", Data: decs})
		})
	})

	return r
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

func adminAuthMiddleware(auth AuthConfig) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, req *http.Request) {
			if !auth.RequireAuth {
				next.ServeHTTP(w, req)
				return
			}

			roles := strings.TrimSpace(req.Header.Get("X-User-Roles"))
			if roles == "" {
				roles = strings.TrimSpace(req.Header.Get("X-User-Role"))
			}

			internalKey := req.Header.Get("X-Internal-Key")
			authenticated := false
			if auth.InternalAPIKey != "" && internalKey != "" {
				if subtle.ConstantTimeCompare([]byte(internalKey), []byte(auth.InternalAPIKey)) == 1 {
					authenticated = true
				}
			}

			if !authenticated {
				authHdr := req.Header.Get("Authorization")
				if strings.HasPrefix(authHdr, "Bearer ") && auth.JWTSecret != "" {
					tokenStr := strings.TrimPrefix(authHdr, "Bearer ")
					claims := jwt.MapClaims{}
					tok, err := jwt.ParseWithClaims(tokenStr, claims, func(t *jwt.Token) (interface{}, error) {
						if _, ok := t.Method.(*jwt.SigningMethodHMAC); !ok {
							return nil, app.ErrUnauthorized
						}
						return []byte(auth.JWTSecret), nil
					})
					if err == nil && tok != nil && tok.Valid {
						authenticated = true
						if r, ok := claims["role"].(string); ok && roles == "" {
							roles = r
						}
					}
				}
			}

			if !authenticated {
				writeError(w, http.StatusUnauthorized, "UNAUTHORIZED", "Missing or invalid authentication")
				return
			}
			if !isAdminOrOpsRole(roles) && !(req.Method == http.MethodGet && strings.Contains(strings.ToUpper(roles), "TELLER")) {
				writeError(w, http.StatusForbidden, "FORBIDDEN", "Admin or Risk Ops role required")
				return
			}
			next.ServeHTTP(w, req)
		})
	}
}

func isAdminOrOpsRole(roles string) bool {
	upper := strings.ToUpper(roles)
	return strings.Contains(upper, "ADMIN") ||
		strings.Contains(upper, "MANAGER") ||
		strings.Contains(upper, "RISK")
}

func headerOrDefault(req *http.Request, key, fallback string) string {
	v := strings.TrimSpace(req.Header.Get(key))
	if v == "" {
		return fallback
	}
	return v
}

func writeJSON(w http.ResponseWriter, statusCode int, body any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(statusCode)
	_ = json.NewEncoder(w).Encode(body)
}

func writeError(w http.ResponseWriter, statusCode int, code, msg string) {
	writeJSON(w, statusCode, apiResponse{
		Success:   false,
		Message:   msg,
		Error:     msg,
		ErrorCode: code,
	})
}
