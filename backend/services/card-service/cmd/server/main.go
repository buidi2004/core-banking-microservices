package main

import (
	"context"
	"errors"
	"fmt"
	"log"
	"net"
	"net/http"
	"os"
	"os/signal"
	"strconv"
	"strings"
	"syscall"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
	cardv1 "github.com/senhong/core-banking/card-service/gen/card/v1"
	grpcadapter "github.com/senhong/core-banking/card-service/internal/adapter/grpc"
	httpadapter "github.com/senhong/core-banking/card-service/internal/adapter/http"
	kafkaadapter "github.com/senhong/core-banking/card-service/internal/adapter/kafka"
	postgresadapter "github.com/senhong/core-banking/card-service/internal/adapter/postgres"
	"github.com/senhong/core-banking/card-service/internal/app"
	"google.golang.org/grpc"
	"google.golang.org/grpc/health"
	healthpb "google.golang.org/grpc/health/grpc_health_v1"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()

	httpPort := envOr("HTTP_PORT", "8087")
	grpcPort := envOr("GRPC_PORT", "9292")
	dbURL := envOr("DATABASE_URL", "postgres://card_db_user:CardDb#Secure2026!@localhost:5439/ewallet_card_db?sslmode=disable")
	kafkaBrokers := strings.Split(envOr("KAFKA_BOOTSTRAP_SERVERS", "localhost:9092"), ",")
	migrationFile := envOr("MIGRATION_FILE", "migrations/001_init_card_db.sql")

	pool, err := pgxpool.New(ctx, dbURL)
	if err != nil {
		log.Fatalf("connect postgres: %v", err)
	}
	defer pool.Close()

	pgStore := postgresadapter.NewStore(pool)
	if err := waitForPostgres(ctx, pgStore); err != nil {
		log.Fatalf("postgres not ready: %v", err)
	}
	if sqlBytes, err := os.ReadFile(migrationFile); err == nil {
		if err := pgStore.RunMigrations(ctx, string(sqlBytes)); err != nil {
			log.Fatalf("run migrations: %v", err)
		}
	}

	var pub app.EventPublisher = kafkaadapter.NoopPublisher{}
	if !strings.EqualFold(envOr("KAFKA_ENABLED", "true"), "false") {
		if fp, err := kafkaadapter.NewFranzPublisher(kafkaBrokers); err == nil {
			defer fp.Close()
			pub = fp
		} else {
			log.Printf("kafka publisher disabled (%v); using noop", err)
		}
	}

	svc := app.NewCardService(pgStore, pub)
	if switchAddr := strings.TrimSpace(os.Getenv("CARD_SWITCH_GRPC_ADDR")); switchAddr != "" {
		timeoutMs := 500
		if rawMs := strings.TrimSpace(os.Getenv("CARD_SWITCH_TIMEOUT_MS")); rawMs != "" {
			if parsed, err := strconv.Atoi(rawMs); err == nil && parsed > 0 {
				timeoutMs = parsed
			}
		}
		failOpen := !strings.EqualFold(envOr("CARD_SWITCH_FAIL_OPEN", "true"), "false")
		sc, err := grpcadapter.NewSwitchClient(switchAddr, time.Duration(timeoutMs)*time.Millisecond)
		if err != nil {
			log.Printf("card-auth-switch client init failed (%v); using local evaluator", err)
		} else {
			defer func() { _ = sc.Close() }()
			svc.WithSwitchEvaluator(sc, failOpen)
			log.Printf("card-service wired to Rust card-auth-switch at %s (failOpen=%v)", switchAddr, failOpen)
		}
	}

	grpcLis, err := net.Listen("tcp", ":"+grpcPort)
	if err != nil {
		log.Fatalf("listen grpc :%s: %v", grpcPort, err)
	}
	grpcServer := grpc.NewServer()
	cardv1.RegisterCardAuthorizationServiceServer(grpcServer, grpcadapter.NewServer(svc))
	hs := health.NewServer()
	hs.SetServingStatus("", healthpb.HealthCheckResponse_SERVING)
	healthpb.RegisterHealthServer(grpcServer, hs)

	go func() {
		log.Printf("card-service gRPC listening on :%s", grpcPort)
		if err := grpcServer.Serve(grpcLis); err != nil && !errors.Is(err, grpc.ErrServerStopped) {
			log.Printf("grpc server error: %v", err)
		}
	}()

	router := httpadapter.NewRouter(svc, httpadapter.AuthConfig{
		InternalAPIKey: envOr("INTERNAL_API_KEY", "senhong-internal-chatbot-key-2026"),
		JWTSecret:      envOr("JWT_SECRET", ""),
		RequireAuth:    !strings.EqualFold(envOr("CARD_AUTH_DISABLED", "false"), "true"),
	}, func() error {
		c, cancel := context.WithTimeout(context.Background(), time.Second)
		defer cancel()
		return pgStore.Ping(c)
	})

	httpSrv := &http.Server{
		Addr:              ":" + httpPort,
		Handler:           router,
		ReadHeaderTimeout: 5 * time.Second,
	}
	go func() {
		log.Printf("card-service HTTP listening on :%s", httpPort)
		if err := httpSrv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			log.Printf("http server error: %v", err)
		}
	}()

	<-ctx.Done()
	log.Println("shutting down card-service...")
	grpcServer.GracefulStop()
	shutCtx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	_ = httpSrv.Shutdown(shutCtx)
}

func waitForPostgres(ctx context.Context, store *postgresadapter.Store) error {
	deadline := time.Now().Add(30 * time.Second)
	for {
		c, cancel := context.WithTimeout(ctx, 2*time.Second)
		err := store.Ping(c)
		cancel()
		if err == nil {
			return nil
		}
		if time.Now().After(deadline) {
			return fmt.Errorf("timeout waiting for postgres: %w", err)
		}
		select {
		case <-ctx.Done():
			return ctx.Err()
		case <-time.After(time.Second):
		}
	}
}

func envOr(key, fallback string) string {
	if v := strings.TrimSpace(os.Getenv(key)); v != "" {
		return v
	}
	return fallback
}
