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
	"strings"
	"syscall"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/redis/go-redis/v9"
	riskv1 "github.com/senhong/core-banking/risk-limit-service/gen/risk/v1"
	grpcadapter "github.com/senhong/core-banking/risk-limit-service/internal/adapter/grpc"
	httpadapter "github.com/senhong/core-banking/risk-limit-service/internal/adapter/http"
	kafkaadapter "github.com/senhong/core-banking/risk-limit-service/internal/adapter/kafka"
	postgresadapter "github.com/senhong/core-banking/risk-limit-service/internal/adapter/postgres"
	redisadapter "github.com/senhong/core-banking/risk-limit-service/internal/adapter/redis"
	"github.com/senhong/core-banking/risk-limit-service/internal/app"
	"google.golang.org/grpc"
	"google.golang.org/grpc/health"
	healthpb "google.golang.org/grpc/health/grpc_health_v1"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()

	httpPort := envOr("HTTP_PORT", "8086")
	grpcPort := envOr("GRPC_PORT", "9191")
	dbURL := envOr("DATABASE_URL", "postgres://risk_db_user:RiskDb#Secure2026!@localhost:5439/ewallet_risk_db?sslmode=disable")
	redisAddr := envOr("REDIS_ADDR", "localhost:6379")
	kafkaBrokers := strings.Split(envOr("KAFKA_BOOTSTRAP_SERVERS", "localhost:9092"), ",")
	migrationFile := envOr("MIGRATION_FILE", "migrations/001_init_risk_db.sql")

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

	rc := redis.NewClient(&redis.Options{
		Addr:        redisAddr,
		DialTimeout: 500 * time.Millisecond,
		ReadTimeout: 100 * time.Millisecond,
	})
	defer rc.Close()
	rtStore := redisadapter.NewRuntimeStore(rc)

	var pub app.EventPublisher = kafkaadapter.NoopPublisher{}
	if fp, err := kafkaadapter.NewFranzPublisher(kafkaBrokers); err == nil {
		defer fp.Close()
		pub = fp
	} else {
		log.Printf("kafka publisher disabled (%v); using noop", err)
	}

	cfg := app.DefaultServiceConfig()
	cfg.FailOpenLowRisk = strings.EqualFold(envOr("RISK_FAIL_OPEN_LOW_RISK", "false"), "true")
	svc := app.NewRiskService(pgStore, rtStore, pub, cfg)

	go kafkaadapter.RunLifecycleConsumer(ctx, kafkaBrokers, "risk-limit-lifecycle-group", svc.HandleLifecycleEvent)

	grpcLis, err := net.Listen("tcp", ":"+grpcPort)
	if err != nil {
		log.Fatalf("listen grpc :%s: %v", grpcPort, err)
	}
	grpcServer := grpc.NewServer()
	riskv1.RegisterRiskLimitServiceServer(grpcServer, grpcadapter.NewServer(svc))
	hs := health.NewServer()
	hs.SetServingStatus("", healthpb.HealthCheckResponse_SERVING)
	healthpb.RegisterHealthServer(grpcServer, hs)

	go func() {
		log.Printf("risk-limit-service gRPC listening on :%s", grpcPort)
		if err := grpcServer.Serve(grpcLis); err != nil && !errors.Is(err, grpc.ErrServerStopped) {
			log.Printf("grpc server error: %v", err)
		}
	}()

	router := httpadapter.NewRouter(svc, httpadapter.AuthConfig{
		InternalAPIKey: envOr("INTERNAL_API_KEY", "senhong-internal-chatbot-key-2026"),
		JWTSecret:      envOr("JWT_SECRET", ""),
		RequireAuth:    !strings.EqualFold(envOr("RISK_AUTH_DISABLED", "false"), "true"),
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
		log.Printf("risk-limit-service HTTP listening on :%s", httpPort)
		if err := httpSrv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			log.Printf("http server error: %v", err)
		}
	}()

	<-ctx.Done()
	log.Println("shutting down risk-limit-service...")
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
		if time.Now().After(deadline) || ctx.Err() != nil {
			return fmt.Errorf("timeout waiting for postgres: %w", err)
		}
		time.Sleep(1 * time.Second)
	}
}

func envOr(k, def string) string {
	if v := strings.TrimSpace(os.Getenv(k)); v != "" {
		return v
	}
	return def
}
