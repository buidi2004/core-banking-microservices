#!/usr/bin/env bash
# ==============================================================================
# 🏦 CORE BANKING TELLER PORTAL & MICROSERVICES - BỘ ĐIỀU KHIỂN TOÀN DIỆN (RUN.SH)
# ==============================================================================
# Tối ưu chuyên sâu:
#   - Incremental + Parallel Maven (-T 1C): chỉ biên dịch module có source mới/thiếu JAR
#   - BuildKit + Compose Bake parallel image build
#   - Auto-heal RabbitMQ cookie corruption ("Too short cookie string")
#   - Health polling song song + fail-fast khi container crash
#   - Quản trị tách biệt: start/restart/stop riêng BE (giữ Infra, FE, Ngrok)
# ==============================================================================

set -uo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR" || exit 1

if [ -d "/usr/bin" ] && [[ ":$PATH:" != *":/usr/bin:"* ]]; then
    export PATH="/usr/bin:$PATH"
fi
if [ -d "$HOME/.local/bin" ] && [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
    export PATH="$HOME/.local/bin:$PATH"
fi

FE_DIR="$ROOT_DIR/frontend/cash-deposit-portal"
FE_PID_FILE="$ROOT_DIR/.fe.pid"
FE_LOG_FILE="$ROOT_DIR/.fe.log"

NGROK_BIN="$(command -v ngrok 2>/dev/null || echo "$HOME/.local/bin/ngrok")"
NGROK_DOMAIN="drove-bats-joyous.ngrok-free.dev"
NGROK_LOG_FILE="$ROOT_DIR/.ngrok.log"

# Bảng mã màu ANSI (tôn trọng NO_COLOR)
if [ -z "${NO_COLOR:-}" ]; then
    BOLD='\033[1m'
    NC='\033[0m'
    GREEN='\033[0;32m'
    BLUE='\033[0;34m'
    CYAN='\033[0;36m'
    YELLOW='\033[1;33m'
    RED='\033[0;31m'
    PURPLE='\033[0;35m'
    GRAY='\033[0;90m'
else
    BOLD='' NC='' GREEN='' BLUE='' CYAN='' YELLOW='' RED='' PURPLE='' GRAY=''
fi

# Nhận diện binary docker an toàn (bỏ qua flatpak wrapper hỏng nếu có)
if [ -x "/usr/bin/docker" ] && (! command -v flatpak-spawn >/dev/null 2>&1); then
    DOCKER_BIN="/usr/bin/docker"
elif command -v docker >/dev/null 2>&1; then
    DOCKER_BIN="docker"
else
    echo -e "${RED}❌ Không tìm thấy Docker trên hệ thống! Vui lòng cài đặt Docker trước khi tiếp tục.${NC}"
    exit 1
fi

# Kích hoạt Docker BuildKit & Compose Bake (parallel multi-service builds)
export DOCKER_BUILDKIT=1
export COMPOSE_DOCKER_CLI_BUILD=1
if "$DOCKER_BIN" buildx version >/dev/null 2>&1; then
    export COMPOSE_BAKE="${COMPOSE_BAKE:-true}"
fi

COMPOSE_PROJECT_SLUG="${COMPOSE_PROJECT_NAME:-$(basename "$ROOT_DIR")}"
COMPOSE_PROJECT_SLUG="$(printf '%s' "$COMPOSE_PROJECT_SLUG" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9_-]//g')"

COMPOSE_FILES=(-f "$ROOT_DIR/docker-compose.yml")
for extra_compose in \
    "$ROOT_DIR/deploy/docker-compose.polyglot-db.yml" \
    "$ROOT_DIR/deploy/docker-compose.polyglot-3-services.yml" \
    "$ROOT_DIR/deploy/docker-compose.polyglot-3-next.yml"; do
    if [ -f "$extra_compose" ]; then
        COMPOSE_FILES+=(-f "$extra_compose")
    fi
done

dc() {
    "$DOCKER_BIN" compose "${COMPOSE_FILES[@]}" "$@"
}

ensure_docker_daemon() {
    if ! "$DOCKER_BIN" info >/dev/null 2>&1; then
        echo -e "${RED}❌ Docker daemon chưa chạy hoặc user hiện tại chưa có quyền truy cập socket Docker.${NC}"
        echo -e "   👉 Kiểm tra bằng: sudo systemctl start docker"
        return 1
    fi
    return 0
}

# ==============================================================================
# DANH SÁCH & METADATA THỐNG NHẤT CHO TOÀN BỘ DỊCH VỤ
# ==============================================================================
CORE_JAVA_SERVICES=(
    api-gateway identity-service wallet-service
    payment-service ledger-service notification-service
)
JAVA_BE_SERVICES=("${CORE_JAVA_SERVICES[@]}" ekyc-service)
NON_JAVA_BE_SERVICES=(
    ai-inference-service chatbot-service
    risk-limit-service card-auth-switch card-service
    reconciliation-service lending-service
    fx-remittance-service aml-compliance-service lifestyle-vas-service
    realtime-chat-presence-service crypto-signing-otp-service savings-wealth-service
)
ALL_BE_SERVICES=("${JAVA_BE_SERVICES[@]}" "${NON_JAVA_BE_SERVICES[@]}")

CORE_INFRA_SERVICES=(
    postgres-identity postgres-wallet postgres-payment
    postgres-ledger postgres-notification redis rabbitmq kafka
)
NO_AI_INFRA_SERVICES=(
    "${CORE_INFRA_SERVICES[@]}"
    postgres-ekyc postgres-polyglot cockroachdb mongodb-aml mariadb-lifestyle minio
)
INFRA_SERVICES=(
    "${CORE_INFRA_SERVICES[@]}"
    postgres-chatbot postgres-ekyc postgres-polyglot cockroachdb mongodb-aml mariadb-lifestyle minio
)

declare -A SVC_PORT=()
declare -A SVC_HEALTH=()
declare -A SVC_CONTAINER=()
declare -A SVC_IS_JAVA=()
declare -A SVC_LABEL=()

register_service() {
    local svc="$1" port="$2" health="$3" is_java="$4" label="$5"
    SVC_PORT["$svc"]="$port"
    SVC_HEALTH["$svc"]="$health"
    SVC_CONTAINER["$svc"]="ewallet-$svc"
    SVC_IS_JAVA["$svc"]="$is_java"
    SVC_LABEL["$svc"]="$label"
}

register_service api-gateway                    8080     /actuator/health 1 "API Gateway (Route & Auth)"
register_service identity-service               8081     /actuator/health 1 "Identity Service (KYC/Auth)"
register_service wallet-service                 8082     /actuator/health 1 "Wallet Service (Core/gRPC)"
register_service payment-service                8083     /actuator/health 1 "Payment Service (Saga P2P)"
register_service ledger-service                 8084     /actuator/health 1 "Ledger Service (Double-Entry)"
register_service notification-service           8085     /actuator/health 1 "Notification (STOMP/Push)"
register_service ekyc-service                   8091     /actuator/health 1 "eKYC Service (Java Orch)"
register_service ai-inference-service           internal internal         0 "AI Inference (ONNX Internal)"
register_service chatbot-service                8000     /health          0 "Chatbot AI Service (RAG)"
register_service risk-limit-service             8086     /healthz         0 "Risk & Limit Service (Go)"
register_service card-service                   8087     /healthz         0 "Card Service (Go/gRPC)"
register_service reconciliation-service         8088     /healthz         0 "Reconciliation Service (C#)"
register_service lending-service                8089     /healthz         0 "Lending Service (C#)"
register_service card-auth-switch               8093     /healthz         0 "Card Auth Switch (Rust)"
register_service fx-remittance-service          8094     /healthz         0 "FX Remittance (TS/CRDB)"
register_service aml-compliance-service         8095     /healthz         0 "AML Compliance (Ruby/Mongo)"
register_service lifestyle-vas-service          8096     /healthz         0 "Lifestyle VAS (PHP/MariaDB)"
register_service realtime-chat-presence-service 8097     /healthz         0 "Realtime Chat (Elixir)"
register_service crypto-signing-otp-service     8098     /healthz         0 "Crypto OTP/PKI (Rust/gRPC)"
register_service savings-wealth-service         8099     /healthz         0 "Savings Wealth (Kotlin)"

# Danh sách Postgres DBs: "Tên hiển thị|service_compose|container|user|db|port"
PG_DBS=(
    "Postgres Identity DB|postgres-identity|ewallet-postgres-identity|identity_db_user|ewallet_identity_db|5433"
    "Postgres Wallet DB|postgres-wallet|ewallet-postgres-wallet|wallet_db_user|ewallet_wallet_db|5434"
    "Postgres Payment DB|postgres-payment|ewallet-postgres-payment|payment_db_user|ewallet_payment_db|5435"
    "Postgres Ledger DB|postgres-ledger|ewallet-postgres-ledger|ledger_app_user|ewallet_ledger_db|5436"
    "Postgres Notification DB|postgres-notification|ewallet-postgres-notification|notification_db_user|ewallet_notification_db|5437"
    "Postgres Chatbot Vector DB|postgres-chatbot|ewallet-postgres-chatbot|chatbot_db_user|ewallet_chatbot_db|5438"
    "Postgres Polyglot DB (4 DBs)|postgres-polyglot|ewallet-postgres-polyglot|postgres|postgres|5439"
    "Postgres eKYC DB|postgres-ekyc|ewallet-postgres-ekyc|ekyc_db_user|ewallet_ekyc_db|5440"
)

# ==============================================================================
# CÁC HÀM TIỆN ÍCH CỐT LÕI
# ==============================================================================
print_banner() {
    if [ -t 1 ] && [ "${NO_CLEAR:-0}" != "1" ]; then
        clear 2>/dev/null || true
    fi
    echo -e "${CYAN}${BOLD}"
    echo "  ██████╗ ██████╗ ██████╗ ███████╗   ██████╗  █████╗ ███╗   ██╗██╗  ██╗██╗███╗   ██╗ ██████╗ "
    echo " ██╔════╝██╔═══██╗██╔══██╗██╔════╝   ██╔══██╗██╔══██╗████╗  ██║██║ ██╔╝██║████╗  ██║██╔════╝ "
    echo " ██║     ██║   ██║██████╔╝█████╗     ██████╔╝███████║██╔██╗ ██║█████═╝ ██║██╔██╗ ██║██║  ███╗"
    echo " ██║     ██║   ██║██╔══██╗██╔══╝     ██╔══██╗██╔══██║██║╚██╗██║██╔═██╗ ██║██║╚██╗██║██║   ██║"
    echo " ╚██████╗╚██████╔╝██║  ██║███████╗   ██████╔╝██║  ██║██║ ╚████║██║ ╚██╗██║██║ ╚████║╚██████╔╝"
    echo "  ╚═════╝ ╚═════╝ ╚═╝  ╚═╝╚══════╝   ╚═════╝ ╚═╝  ╚═╝╚═╝  ╚═══╝╚═╝  ╚═╝╚═╝╚═╝  ╚═══╝ ╚═════╝ "
    echo -e "${NC}"
    echo -e " ${BOLD}BỘ ĐIỀU KHIỂN VẬN HÀNH TOÀN TRÌNH (CORE BANKING MANAGEMENT CLI)${NC}"
    echo -e " Kiến trúc: ${BLUE}Polyglot Microservices (8 DBs) + Event-Driven (Kafka/RabbitMQ) + eKYC AI + Portal${NC}"
    echo -e " ----------------------------------------------------------------------------------------"
}

is_valid_service() {
    [ -n "${SVC_PORT[$1]+x}" ]
}

is_java_service() {
    [ "${SVC_IS_JAVA[$1]:-0}" = "1" ]
}

container_status() {
    local container="$1"
    local state
    state=$("$DOCKER_BIN" inspect --format '{{if .State.Restarting}}restarting{{else if eq .State.Status "running"}}{{if .State.Health}}{{.State.Health.Status}}{{else}}running{{end}}{{else}}{{.State.Status}}{{end}}' "$container" 2>/dev/null) || state="missing"
    state="${state//$'\n'/}"
    [ -z "$state" ] && state="missing"
    printf '%s' "$state"
}

# Trả về "<http_code> <latency_ms>" (000 0.0 khi không kết nối được)
http_probe() {
    local url="$1"
    local timeout_s="${2:-3}"
    local raw code time_s latency_ms
    raw=$(curl -sS -o /dev/null -w "%{http_code} %{time_total}" -m "$timeout_s" \
        -H "ngrok-skip-browser-warning: true" "$url" 2>/dev/null) || raw="000 0.0"
    code="${raw%% *}"
    time_s="${raw#* }"
    latency_ms=$(LC_ALL=C awk -v t="$time_s" 'BEGIN { printf "%.1f ms", t * 1000 }')
    printf '%s|%s' "$code" "$latency_ms"
}

http_is_ok() {
    local code="$1"
    local strict="${2:-0}"
    if [ "$strict" = "1" ]; then
        [[ "$code" =~ ^(200|204)$ ]]
    else
        [[ "$code" =~ ^(200|204|302|401)$ ]]
    fi
}

# Tìm đúng Spring Boot fat JAR (loại bỏ *.jar.original, *-plain.jar, sources/javadoc)
find_service_jar() {
    local svc="$1"
    local target_dir="$ROOT_DIR/backend/services/$svc/target"
    [ -d "$target_dir" ] || return 1
    find "$target_dir" -maxdepth 1 -type f -name '*.jar' \
        ! -name '*-plain.jar' \
        ! -name 'original-*.jar' \
        ! -name '*-sources.jar' \
        ! -name '*-javadoc.jar' 2>/dev/null | sort | head -n 1
}

# Kiểm tra service Java có cần chạy Maven lại không (thiếu JAR hoặc source/pom/common-library mới hơn JAR)
java_service_needs_build() {
    local svc="$1"
    local jar
    jar=$(find_service_jar "$svc" || true)
    if [ -z "$jar" ] || [ ! -f "$jar" ]; then
        return 0
    fi

    local check_paths=(
        "$ROOT_DIR/backend/services/$svc/src"
        "$ROOT_DIR/backend/services/$svc/pom.xml"
        "$ROOT_DIR/backend/common-library/src"
        "$ROOT_DIR/backend/common-library/pom.xml"
        "$ROOT_DIR/backend/pom.xml"
        "$ROOT_DIR/pom.xml"
    )
    local p newer
    for p in "${check_paths[@]}"; do
        [ -e "$p" ] || continue
        newer=$(find "$p" -type f -newer "$jar" 2>/dev/null | head -n 1 || true)
        if [ -n "$newer" ]; then
            return 0
        fi
    done
    return 1
}

resolve_service_image_ref() {
    local svc="$1"
    local img_id
    img_id=$(dc images -q "$svc" 2>/dev/null | head -n 1 || true)
    if [ -n "$img_id" ]; then
        printf '%s' "$img_id"
        return 0
    fi
    local candidate="${COMPOSE_PROJECT_SLUG}-${svc}:latest"
    if "$DOCKER_BIN" image inspect "$candidate" >/dev/null 2>&1; then
        printf '%s' "$candidate"
        return 0
    fi
    return 1
}

image_created_epoch() {
    local svc="$1"
    local img_ref created_iso epoch
    img_ref=$(resolve_service_image_ref "$svc" || true)
    if [ -z "$img_ref" ]; then
        printf '0'
        return 0
    fi
    created_iso=$("$DOCKER_BIN" image inspect -f '{{.Created}}' "$img_ref" 2>/dev/null || true)
    if [ -z "$created_iso" ]; then
        printf '0'
        return 0
    fi
    epoch=$(date -d "$created_iso" +%s 2>/dev/null || printf '0')
    printf '%s' "$epoch"
}

# Kiểm tra image Docker của 1 service có thiếu hoặc cũ không.
# check_full=0 (mặc định khi start_be): chỉ build nếu thiếu image hoặc JAR Java mới hơn image (~1s).
# check_full=1 (dùng cho 'rebuild changed'): kiểm tra thêm Dockerfile và source code mới hơn image.
service_image_needs_build() {
    local svc="$1"
    local check_full="${2:-0}"
    local img_epoch
    img_epoch=$(image_created_epoch "$svc")
    if [ "$img_epoch" -eq 0 ]; then
        return 0
    fi

    if [ "$check_full" = "1" ]; then
        local dockerfile="$ROOT_DIR/backend/services/$svc/Dockerfile"
        if [ -f "$dockerfile" ]; then
            local df_mtime
            df_mtime=$(stat -c %Y "$dockerfile" 2>/dev/null || printf '0')
            if [ "$df_mtime" -gt "$img_epoch" ]; then
                return 0
            fi
        fi
    fi

    if is_java_service "$svc"; then
        local jar jar_mtime
        jar=$(find_service_jar "$svc" || true)
        if [ -n "$jar" ] && [ -f "$jar" ]; then
            jar_mtime=$(stat -c %Y "$jar" 2>/dev/null || printf '0')
            if [ "$jar_mtime" -gt "$img_epoch" ]; then
                return 0
            fi
        fi
    elif [ "$check_full" = "1" ]; then
        local svc_dir="$ROOT_DIR/backend/services/$svc"
        local newest_src
        newest_src=$(find "$svc_dir" \
            \( -name .git -o -name target -o -name node_modules -o -name __pycache__ -o -name .venv -o -name bin -o -name obj -o -name build \) -prune \
            -o -type f -printf '%T@\n' 2>/dev/null | LC_ALL=C sort -rn | head -n 1 | cut -d. -f1 || true)
        if [ -n "$newest_src" ] && [ "$newest_src" -gt "$img_epoch" ]; then
            return 0
        fi
    fi
    return 1
}

# Maven song song (-T 1C + -ntp) với fallback Docker nếu máy chưa cài mvn
run_mvn_fast() {
    local threads="${MVN_THREADS:-1C}"
    local mvn_flags=(-f "$ROOT_DIR/pom.xml" -B -ntp -T "$threads")
    if command -v mvn >/dev/null 2>&1; then
        mvn "${mvn_flags[@]}" "$@"
    else
        echo -e "  ${YELLOW}ℹ️ Không tìm thấy mvn cục bộ, dùng Maven container (-T ${threads})...${NC}"
        "$DOCKER_BIN" run --rm \
            -v "$HOME/.m2:/root/.m2" \
            -v "$ROOT_DIR:/app" \
            -w /app \
            maven:3.9.11-eclipse-temurin-25 \
            mvn -f /app/pom.xml -B -ntp -T "$threads" "$@"
    fi
}

# Biên dịch một nhóm Java modules trong 1 reactor duy nhất (kèm common-library qua -am)
build_java_modules() {
    local mode="${1:-package}"
    shift
    local -a svcs=("$@")
    [ ${#svcs[@]} -eq 0 ] && return 0

    local -a modules=()
    local svc
    for svc in "${svcs[@]}"; do
        modules+=("backend/services/$svc")
    done
    local module_list
    module_list=$(IFS=,; echo "${modules[*]}")

    local -a goals=(package)
    if [ "$mode" = "clean" ]; then
        goals=(clean package)
    fi

    echo -e "  ${BLUE}⚙️  Maven song song (-T ${MVN_THREADS:-1C}): ${svcs[*]} (-am kéo common-library)...${NC}"
    local log_tmp
    log_tmp=$(mktemp)
    if run_mvn_fast -DskipTests -pl "$module_list" -am "${goals[@]}" >"$log_tmp" 2>&1; then
        rm -f "$log_tmp"
        echo -e "  ${GREEN}✓ Biên dịch Maven thành công: ${svcs[*]}${NC}"
        return 0
    else
        echo -e "  ${RED}❌ Biên dịch Maven thất bại! Trích đoạn lỗi cuối:${NC}"
        tail -n 35 "$log_tmp"
        rm -f "$log_tmp"
        return 1
    fi
}

# ==============================================================================
# AUTO-HEAL RABBITMQ & KHỞI ĐỘNG HẠ TẦNG DOCKER
# ==============================================================================
heal_rabbitmq_if_broken() {
    local status
    status=$(container_status "ewallet-rabbitmq")
    if [ "$status" = "missing" ] || [ "$status" = "healthy" ]; then
        return 0
    fi

    local logs
    logs=$(timeout 4 "$DOCKER_BIN" logs --tail 50 ewallet-rabbitmq 2>&1 || true)
    if echo "$logs" | grep -qE 'Too short cookie string|init_no_setcookie'; then
        echo -e "  ${YELLOW}🩹 Phát hiện ewallet-rabbitmq bị hỏng Erlang cookie ('Too short cookie string') — đang tự động sửa...${NC}"
        local rmq_vol
        rmq_vol=$("$DOCKER_BIN" inspect -f '{{range .Mounts}}{{if eq .Destination "/var/lib/rabbitmq"}}{{.Name}}{{end}}{{end}}' ewallet-rabbitmq 2>/dev/null || true)
        dc rm -sf rabbitmq >/dev/null 2>&1 || "$DOCKER_BIN" rm -f ewallet-rabbitmq >/dev/null 2>&1 || true
        if [ -n "$rmq_vol" ]; then
            "$DOCKER_BIN" volume rm "$rmq_vol" >/dev/null 2>&1 || true
        fi
        dc up -d rabbitmq >/dev/null 2>&1 || return 1
        echo -e "  ${GREEN}✓ Đã tạo lại container & volume sạch cho ewallet-rabbitmq.${NC}"
    fi
    return 0
}

resolve_infra_targets() {
    local mode="${1:-all}"
    case "$mode" in
        --core)  printf '%s\n' "${CORE_INFRA_SERVICES[@]}" ;;
        --no-ai) printf '%s\n' "${NO_AI_INFRA_SERVICES[@]}" ;;
        *)       printf '%s\n' "${INFRA_SERVICES[@]}" ;;
    esac
}

wait_infra_ready() {
    local mode="${1:-all}"
    local max_wait="${2:-45}"
    local -a targets=()
    mapfile -t targets < <(resolve_infra_targets "$mode")

    local -A need_target=()
    local t
    for t in "${targets[@]}"; do
        need_target["$t"]=1
    done

    local waited=0
    local healed_rmq=0
    local -a failed=()

    while [ $waited -lt "$max_wait" ]; do
        failed=()
        local all_ready=1

        # Kiểm tra toàn bộ Postgres nằm trong targets
        local db_entry label svc container user db port
        for db_entry in "${PG_DBS[@]}"; do
            IFS="|" read -r label svc container user db port <<< "$db_entry"
            [ -n "${need_target[$svc]:-}" ] || continue
            if ! "$DOCKER_BIN" exec "$container" pg_isready -U "$user" -d "$db" >/dev/null 2>&1; then
                all_ready=0
                failed+=("$svc")
            fi
        done

        # Redis
        if [ -n "${need_target[redis]:-}" ]; then
            if ! "$DOCKER_BIN" exec ewallet-redis redis-cli ping >/dev/null 2>&1; then
                all_ready=0
                failed+=("redis")
            fi
        fi

        # RabbitMQ (tự sửa nếu bị crash cookie)
        if [ -n "${need_target[rabbitmq]:-}" ]; then
            local rmq_state
            rmq_state=$(container_status "ewallet-rabbitmq")
            if [ "$rmq_state" != "healthy" ]; then
                if [ "$healed_rmq" -eq 0 ] && { [ "$rmq_state" = "restarting" ] || [ "$rmq_state" = "exited" ]; }; then
                    heal_rabbitmq_if_broken || true
                    healed_rmq=1
                fi
                all_ready=0
                failed+=("rabbitmq($rmq_state)")
            fi
        fi

        # Kafka
        if [ -n "${need_target[kafka]:-}" ]; then
            local kafka_state
            kafka_state=$(container_status "ewallet-kafka")
            if [ "$kafka_state" != "healthy" ] && [ "$kafka_state" != "running" ]; then
                all_ready=0
                failed+=("kafka($kafka_state)")
            fi
        fi

        # MinIO & Polyglot DBs
        if [ -n "${need_target[minio]:-}" ]; then
            local minio_state
            minio_state=$(container_status "ewallet-minio")
            if [ "$minio_state" != "healthy" ] && [ "$minio_state" != "running" ]; then
                all_ready=0
                failed+=("minio($minio_state)")
            fi
        fi

        local extra_c
        for extra_c in "cockroachdb:ewallet-cockroach-remittance" "mongodb-aml:ewallet-mongo-aml" "mariadb-lifestyle:ewallet-mariadb-lifestyle"; do
            local key="${extra_c%%:*}" cname="${extra_c#*:}"
            [ -n "${need_target[$key]:-}" ] || continue
            local st
            st=$(container_status "$cname")
            if [ "$st" != "healthy" ]; then
                all_ready=0
                failed+=("$key($st)")
            fi
        done

        [ $all_ready -eq 1 ] && break
        sleep 1
        waited=$((waited + 1))
        echo -ne "  • Chờ hạ tầng sẵn sàng (${waited}/${max_wait}s) — đang đợi: ${failed[*]}...   \r"
    done
    echo ""

    if [ ${#failed[@]} -gt 0 ]; then
        echo -e "  ${YELLOW}⚠️  Một số thành phần hạ tầng chưa healthy sau ${max_wait}s: ${failed[*]}${NC}"
        if [[ " ${failed[*]} " == *"rabbitmq("* ]]; then
            echo -e "  ${RED}❌ RabbitMQ vẫn chưa sẵn sàng — API Gateway phụ thuộc RabbitMQ sẽ không thể khởi chạy.${NC}"
            timeout 4 "$DOCKER_BIN" logs --tail 15 ewallet-rabbitmq 2>&1 || true
            return 1
        fi
    else
        echo -e "  ${GREEN}✓ Toàn bộ hạ tầng (${mode}) đã healthy 100% trong ${waited}s!${NC}"
    fi
    return 0
}

start_infra() {
    local mode="${1:-all}"
    ensure_docker_daemon || return 1

    local -a targets=()
    mapfile -t targets < <(resolve_infra_targets "$mode")

    echo -e "\n${BLUE}🐳 [1/4] KHỞI ĐỘNG CỤM HẠ TẦNG DOCKER (${mode})...${NC}"
    heal_rabbitmq_if_broken || true

    if ! dc up -d "${targets[@]}"; then
        echo -e "${RED}❌ Khởi động container hạ tầng thất bại.${NC}"
        return 1
    fi

    wait_infra_ready "$mode" 45 || return 1

    if [ "$mode" != "--core" ] && [ -f "$ROOT_DIR/scripts/init-polyglot-next-databases.sql" ]; then
        if "$DOCKER_BIN" exec ewallet-postgres-polyglot pg_isready -U postgres -d postgres >/dev/null 2>&1; then
            if ! "$DOCKER_BIN" exec -i ewallet-postgres-polyglot psql -U postgres -d postgres < "$ROOT_DIR/scripts/init-polyglot-next-databases.sql" >/dev/null 2>&1; then
                echo -e "  ${YELLOW}⚠️  Lưu ý: init-polyglot-next-databases.sql báo cảnh báo (có thể DB đã khởi tạo trước đó).${NC}"
            fi
        fi
    fi
    return 0
}

# ==============================================================================
# ĐỢI HEALTH CHECK SONG SONG CHO CÁC MICROSERVICES
# ==============================================================================
wait_services_ready() {
    local max_wait="${1:-60}"
    shift
    local -a pending=("$@")
    [ ${#pending[@]} -eq 0 ] && return 0

    local start_ts=$SECONDS
    local elapsed=0
    local -a next_pending=()
    local -a crashed=()

    while [ ${#pending[@]} -gt 0 ] && [ "$elapsed" -lt "$max_wait" ]; do
        next_pending=()
        local svc
        for svc in "${pending[@]}"; do
            local port="${SVC_PORT[$svc]}"
            local path="${SVC_HEALTH[$svc]}"
            local cname="${SVC_CONTAINER[$svc]}"
            local st
            st=$(container_status "$cname")

            if [ "$st" = "exited" ] || [ "$st" = "dead" ]; then
                crashed+=("$svc($st)")
                continue
            fi

            if [ "$port" = "internal" ]; then
                if [ "$st" = "healthy" ]; then
                    echo -e "\r\033[K  ${GREEN}✓ ${svc}:${NC} ONLINE (${st}, $((SECONDS - start_ts))s)"
                else
                    next_pending+=("$svc")
                fi
            else
                local probe code latency
                probe=$(http_probe "http://localhost:$port$path" 5)
                code="${probe%%|*}"
                latency="${probe#*|}"
                if http_is_ok "$code" 1; then
                    echo -e "\r\033[K  ${GREEN}✓ ${svc}:${NC} ONLINE (:${port}, HTTP ${code}, ${latency})"
                else
                    next_pending+=("$svc")
                fi
            fi
        done

        if [ ${#next_pending[@]} -eq 0 ]; then
            pending=()
            break
        fi
        pending=("${next_pending[@]}")
        elapsed=$((SECONDS - start_ts))
        [ "$elapsed" -ge "$max_wait" ] && break

        echo -ne "  • Chờ ${#pending[@]} service lên (${elapsed}/${max_wait}s): ${pending[*]:0:4}...   \r"
        sleep 1
        elapsed=$((SECONDS - start_ts))
    done
    echo -ne "\r\033[K"

    local fail=0
    local svc
    for svc in "${crashed[@]}"; do
        local base_svc="${svc%%(*}"
        echo -e "  ${RED}❌ ${base_svc} bị thoát đột ngột (${svc}) — log gần nhất:${NC}"
        timeout 4 "$DOCKER_BIN" logs --tail 15 "${SVC_CONTAINER[$base_svc]}" 2>&1 || true
        fail=1
    done
    for svc in "${pending[@]}"; do
        local st
        st=$(container_status "${SVC_CONTAINER[$svc]}")
        echo -e "  ${RED}❌ ${svc} chưa phản hồi HTTP healthy sau ${max_wait}s (container=${st}) — xem: ./run.sh logs ${svc}${NC}"
        fail=1
    done
    return $fail
}

# ==============================================================================
# KHỞI ĐỘNG / RESTART / DỪNG BACKEND MICROSERVICES
# ==============================================================================
resolve_be_targets() {
    local mode="${1:-all}"
    case "$mode" in
        --core)
            printf '%s\n' "${CORE_JAVA_SERVICES[@]}"
            ;;
        --no-ai)
            local svc
            for svc in "${ALL_BE_SERVICES[@]}"; do
                if [ "$svc" != "ai-inference-service" ] && [ "$svc" != "chatbot-service" ]; then
                    printf '%s\n' "$svc"
                fi
            done
            ;;
        *)
            printf '%s\n' "${ALL_BE_SERVICES[@]}"
            ;;
    esac
}

warn_missing_env() {
    if [ ! -f "$ROOT_DIR/.env" ] && [ -f "$ROOT_DIR/.env.example" ]; then
        echo -e "  ${YELLOW}⚠️  Chưa có file .env (có .env.example). Một số secret sẽ dùng fallback mặc định.${NC}"
    fi
}

prepare_backend_artifacts_and_images() {
    local force_rebuild="$1"
    local clean_maven="$2"
    local skip_build="$3"
    shift 3
    local -a targets=("$@")

    [ "$skip_build" = "1" ] && return 0

    local -a java_targets=()
    local -a dirty_java=()
    local svc
    for svc in "${targets[@]}"; do
        if is_java_service "$svc"; then
            java_targets+=("$svc")
            if [ "$clean_maven" = "1" ] || java_service_needs_build "$svc"; then
                dirty_java+=("$svc")
            fi
        fi
    done

    if [ ${#dirty_java[@]} -gt 0 ]; then
        local mvn_mode="package"
        [ "$clean_maven" = "1" ] && mvn_mode="clean"
        build_java_modules "$mvn_mode" "${dirty_java[@]}" || return 1
    elif [ ${#java_targets[@]} -gt 0 ]; then
        echo -e "  ${GREEN}✓ Toàn bộ JAR Java (${#java_targets[@]} service) đều mới hơn source — bỏ qua Maven.${NC}"
    fi

    local -a img_build_targets=()
    for svc in "${targets[@]}"; do
        if [ "$force_rebuild" = "1" ] || service_image_needs_build "$svc" 0; then
            img_build_targets+=("$svc")
        fi
    done

    if [ ${#img_build_targets[@]} -gt 0 ]; then
        echo -e "  ${BLUE}🐳 Build song song Docker image (BuildKit/Bake) cho: ${img_build_targets[*]}...${NC}"
        if ! dc build "${img_build_targets[@]}"; then
            echo -e "  ${RED}❌ Build Docker image thất bại!${NC}"
            return 1
        fi
        echo -e "  ${GREEN}✓ Đã build xong ${#img_build_targets[@]} Docker image.${NC}"
    fi
    return 0
}

start_be() {
    local mode="all"
    local force_rebuild=0
    local clean_maven=0
    local skip_infra=0
    local skip_build=0

    while [ $# -gt 0 ]; do
        case "$1" in
            --core|--no-ai|all) mode="$1" ;;
            --rebuild)          force_rebuild=1 ;;
            --clean-build)      clean_maven=1; force_rebuild=1 ;;
            --skip-infra)       skip_infra=1 ;;
            --skip-build)       skip_build=1 ;;
            *)
                echo -e "${RED}❌ Tham số không hợp lệ cho 'be': $1${NC}"
                return 1
                ;;
        esac
        shift
    done

    ensure_docker_daemon || return 1
    warn_missing_env

    if [ "$skip_infra" -eq 0 ]; then
        start_infra "$mode" || return 1
    fi

    local -a targets=()
    mapfile -t targets < <(resolve_be_targets "$mode")
    local -a extra_flags=()
    if [ "$mode" = "--core" ] || [ "$mode" = "--no-ai" ]; then
        extra_flags=(--no-deps)
    fi

    echo -e "\n${BLUE}⚙️  [2/4] CHUẨN BỊ & KHỞI ĐỘNG BACKEND (${mode}: ${#targets[@]} dịch vụ)...${NC}"
    prepare_backend_artifacts_and_images "$force_rebuild" "$clean_maven" "$skip_build" "${targets[@]}" || return 1

    echo -e "  • Khởi chạy ${#targets[@]} microservices containers..."
    if ! dc up -d --no-build "${extra_flags[@]}" "${targets[@]}"; then
        echo -e "  ${RED}❌ Không thể khởi chạy containers Backend!${NC}"
        return 1
    fi

    echo -e "  • Kiểm tra trạng thái sẵn sàng song song (tối đa 90s)..."
    if ! wait_services_ready 90 "${targets[@]}"; then
        echo -e "  ${RED}❌ Một hoặc nhiều dịch vụ Backend chưa lên thành công! Xem log: ./run.sh logs <service>${NC}"
        return 1
    fi

    echo -e "\n  ${GREEN}✓ Cụm Backend (${mode}) đã khởi động và sẵn sàng 100%!${NC}"
    echo -e "    - API Gateway Routing:     ${CYAN}http://localhost:8080${NC}"
    echo -e "    - Identity / Wallet / Pay: ${CYAN}:8081 / :8082 (gRPC :9090) / :8083${NC}"
    echo -e "    - Ledger / Notification:   ${CYAN}:8084 / :8085${NC}"
    if [ "$mode" != "--core" ]; then
        echo -e "    - Risk / Card / Switch:    ${CYAN}:8086 / :8087 / :8093${NC}"
        echo -e "    - Recon / Lending (.NET):  ${CYAN}:8088 / :8089${NC}"
        echo -e "    - eKYC / Chatbot / Wealth: ${CYAN}:8091 / :8000 / :8099${NC}"
    fi
    return 0
}

stop_be() {
    ensure_docker_daemon || return 1
    local -a targets=()
    if [ $# -gt 0 ]; then
        targets=("$@")
    else
        targets=("${ALL_BE_SERVICES[@]}")
    fi
    echo -e "\n${YELLOW}🛑 ĐANG DỪNG RIÊNG CỤM BACKEND (${#targets[@]} dịch vụ — giữ nguyên Infra/FE/Ngrok)...${NC}"
    dc stop "${targets[@]}"
    echo -e "  ${GREEN}✓ Đã dừng các container Backend.${NC}"
}

restart_be() {
    local mode="all"
    local force_rebuild=0
    local skip_build=0
    local -a custom_svcs=()

    while [ $# -gt 0 ]; do
        case "$1" in
            --core|--no-ai|all) mode="$1" ;;
            --rebuild)          force_rebuild=1 ;;
            --skip-build)       skip_build=1 ;;
            *)
                if is_valid_service "$1"; then
                    custom_svcs+=("$1")
                else
                    echo -e "${RED}❌ Service hoặc cờ không hợp lệ: $1${NC}"
                    return 1
                fi
                ;;
        esac
        shift
    done

    ensure_docker_daemon || return 1
    warn_missing_env

    # Đảm bảo hạ tầng cốt lõi (đặc biệt RabbitMQ/Redis/Postgres) healthy trước khi bật lại BE
    start_infra "$mode" || return 1

    local -a targets=()
    if [ ${#custom_svcs[@]} -gt 0 ]; then
        targets=("${custom_svcs[@]}")
    else
        mapfile -t targets < <(resolve_be_targets "$mode")
    fi

    echo -e "\n${BLUE}🔄 KHỞI ĐỘNG LẠI RIÊNG CỤM BACKEND (${#targets[@]} dịch vụ — giữ nguyên FE & Ngrok)...${NC}"
    prepare_backend_artifacts_and_images "$force_rebuild" 0 "$skip_build" "${targets[@]}" || return 1

    if ! dc up -d --force-recreate --no-deps --no-build "${targets[@]}"; then
        echo -e "  ${RED}❌ Recreate containers Backend thất bại!${NC}"
        return 1
    fi

    if ! wait_services_ready 90 "${targets[@]}"; then
        echo -e "  ${RED}❌ Restart Backend hoàn tất nhưng có service chưa healthy.${NC}"
        return 1
    fi
    echo -e "  ${GREEN}✓ Đã restart xong cụm Backend — API Gateway sẵn sàng tại http://localhost:8080!${NC}"
    return 0
}

# ==============================================================================
# FRONTEND REACT PORTAL (VITE :5173)
# ==============================================================================
stop_fe() {
    local had_proc=0
    if [ -f "$FE_PID_FILE" ]; then
        local pid
        pid=$(cat "$FE_PID_FILE" 2>/dev/null || true)
        if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
            had_proc=1
            echo -e "  • Đang dừng Frontend React (PID: $pid)..."
            kill -TERM "$pid" 2>/dev/null || true
            local w=0
            while kill -0 "$pid" 2>/dev/null && [ $w -lt 6 ]; do
                sleep 0.5
                w=$((w + 1))
            done
            if kill -0 "$pid" 2>/dev/null; then
                kill -KILL "$pid" 2>/dev/null || true
            fi
        fi
        rm -f "$FE_PID_FILE"
    fi

    if command -v fuser >/dev/null 2>&1 && fuser 5173/tcp >/dev/null 2>&1; then
        fuser -k -TERM 5173/tcp >/dev/null 2>&1 || true
        sleep 0.5
        fuser -k -KILL 5173/tcp >/dev/null 2>&1 || true
        had_proc=1
    fi

    if [ "$had_proc" -eq 1 ]; then
        echo -e "  ${GREEN}✓ Đã dừng Frontend React (:5173).${NC}"
    fi
}

start_fe() {
    echo -e "\n${BLUE}🌐 [3/4] KHỞI ĐỘNG FRONTEND REACT TELLER PORTAL...${NC}"
    if [ ! -d "$FE_DIR" ]; then
        echo -e "  ${RED}❌ Không tìm thấy thư mục Frontend: $FE_DIR${NC}"
        return 1
    fi

    if [ -f "$FE_PID_FILE" ] && kill -0 "$(cat "$FE_PID_FILE" 2>/dev/null || echo 0)" 2>/dev/null; then
        local fe_probe fe_code
        fe_probe=$(http_probe "http://localhost:5173" 2)
        fe_code="${fe_probe%%|*}"
        if http_is_ok "$fe_code" 0; then
            echo -e "  ${YELLOW}⚠️ Frontend đang chạy tại PID: $(cat "$FE_PID_FILE") (${CYAN}http://localhost:5173${NC})${NC}"
            return 0
        fi
    fi

    stop_fe

    (
        cd "$FE_DIR" || exit 1
        if [ ! -x "node_modules/.bin/vite" ] || \
           { [ -f "package-lock.json" ] && [ -f "node_modules/.package-lock.json" ] && [ "package-lock.json" -nt "node_modules/.package-lock.json" ]; }; then
            echo -e "  • Đang cài đặt dependencies cho Frontend..."
            if [ -f "package-lock.json" ] && [ ! -d "node_modules" ]; then
                npm ci --no-audit --no-fund < /dev/null || npm install --no-audit --no-fund < /dev/null
            else
                npm install --no-audit --no-fund < /dev/null
            fi
        fi
        echo -e "  • Đang khởi động Vite Dev Server..."
        setsid ./node_modules/.bin/vite --host 0.0.0.0 --port 5173 < /dev/null > "$FE_LOG_FILE" 2>&1 &
        echo "$!" > "$FE_PID_FILE"
    ) || return 1

    local ticks=0
    local ready=0
    while [ $ticks -lt 30 ]; do
        local fe_probe fe_code
        fe_probe=$(http_probe "http://localhost:5173" 1)
        fe_code="${fe_probe%%|*}"
        if http_is_ok "$fe_code" 0; then
            ready=1
            break
        fi
        sleep 0.5
        ticks=$((ticks + 1))
        echo -ne "  • Chờ Vite React khởi động... ($((ticks / 2))/15s)   \r"
    done
    echo ""

    if [ "$ready" -eq 1 ]; then
        echo -e "  ${GREEN}✓ Cổng Quản lý Nạp tiền Quầy (React Vite) đã chạy thành công!${NC}"
        echo -e "  👉 TRUY CẬP NGAY: ${BOLD}${CYAN}http://localhost:5173${NC}"
        return 0
    else
        echo -e "  ${RED}❌ Khởi động Frontend thất bại. Xem log: $FE_LOG_FILE${NC}"
        tail -n 15 "$FE_LOG_FILE" 2>/dev/null || true
        return 1
    fi
}

# ==============================================================================
# MOBILE FLUTTER CLI
# ==============================================================================
run_mobile() {
    local subcmd="${1:-menu}"
    shift 2>/dev/null || true

    print_banner
    echo -e "${BLUE}${BOLD}[MOBILE] Sen Hồng Bank Flutter E-Wallet Client${NC}"
    echo -e "Thư mục: ${CYAN}$ROOT_DIR/mobile${NC}\n"

    if ! command -v flutter >/dev/null 2>&1; then
        echo -e "  ${YELLOW}⚠️  Flutter SDK chưa được cài đặt trong PATH hệ thống.${NC}"
        echo -e "  👉 Hướng dẫn: cd $ROOT_DIR/mobile && flutter pub get && flutter run"
        return 0
    fi

    echo -e "  ${GREEN}✓ Tìm thấy Flutter SDK: $(flutter --version | head -n 1)${NC}"

    case "$subcmd" in
        run)
            ( cd "$ROOT_DIR/mobile" && flutter pub get && flutter run "$@" )
            ;;
        test)
            echo -e "  ${PURPLE}🧪 Đang chạy toàn bộ Widget & Logic Tests trên Mobile...${NC}"
            ( cd "$ROOT_DIR/mobile" && flutter test "$@" )
            ;;
        build|build-apk)
            echo -e "  ${BLUE}📦 Đang đóng gói Release APK (Arm64/V7a)...${NC}"
            ( cd "$ROOT_DIR/mobile" && flutter build apk --release "$@" ) && \
                echo -e "  ${GREEN}✓ File APK thành phẩm: mobile/build/app/outputs/flutter-apk/app-release.apk${NC}"
            ;;
        clean)
            echo -e "  🧹 Đang dọn dẹp cache build của Flutter Mobile..."
            ( cd "$ROOT_DIR/mobile" && flutter clean && flutter pub get ) && \
                echo -e "  ${GREEN}✓ Đã dọn sạch build cache!${NC}"
            ;;
        devices)
            flutter devices
            ;;
        menu|*)
            echo -e "  ${BOLD}CÁC THAO TÁC VỚI FLUTTER MOBILE:${NC}"
            echo -e "  ${GREEN}1.${NC} 🚀 Khởi chạy ứng dụng (flutter run)"
            echo -e "  ${GREEN}2.${NC} 🧪 Chạy bộ kiểm thử (flutter test)"
            echo -e "  ${GREEN}3.${NC} 📦 Đóng gói file APK Release (flutter build apk)"
            echo -e "  ${GREEN}4.${NC} 📱 Xem danh sách thiết bị kết nối (flutter devices)"
            echo -e "  ${GREEN}5.${NC} 🧹 Dọn dẹp cache (flutter clean && pub get)"
            echo -e "  ${YELLOW}0.${NC} ↩️  Quay lại menu chính"
            read -rp "👉 Chọn thao tác [0-5]: " m_choice
            case "$m_choice" in
                1) ( cd "$ROOT_DIR/mobile" && flutter pub get && flutter run ) ;;
                2) ( cd "$ROOT_DIR/mobile" && flutter test ) ;;
                3) ( cd "$ROOT_DIR/mobile" && flutter build apk --release ) ;;
                4) flutter devices ;;
                5) ( cd "$ROOT_DIR/mobile" && flutter clean && flutter pub get ) ;;
                0) return 0 ;;
                *) echo -e "${RED}Lựa chọn không hợp lệ!${NC}" ;;
            esac
            ;;
    esac
}

# ==============================================================================
# GITHUB CODESPACES SYNC & NGROK PUBLIC TUNNEL
# ==============================================================================
sync_codespace_endpoint() {
    if [ -z "${CODESPACE_NAME:-}" ]; then
        return 0
    fi

    local domain="${GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN:-app.github.dev}"
    local gateway_url="https://${CODESPACE_NAME}-8080.${domain}"
    local api_url="${gateway_url}/api/v1"
    local ws_url="wss://${CODESPACE_NAME}-8080.${domain}/ws-native"
    local portal_url="https://${CODESPACE_NAME}-5173.${domain}"
    local ekyc_url="https://${CODESPACE_NAME}-8091.${domain}"
    local now_utc
    now_utc=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

    echo -e "\n${PURPLE}${BOLD}☁️  ĐỒNG BỘ TỰ ĐỘNG LINK CODESPACES CHO MOBILE APK & CLIENTS...${NC}"

    if command -v gh >/dev/null 2>&1; then
        gh codespace ports visibility 8080:public 5173:public 8091:public -c "$CODESPACE_NAME" 2>/dev/null || true
    fi

    cat > "$ROOT_DIR/cloud-endpoint.json" <<EOF
{
  "codespaceName": "${CODESPACE_NAME}",
  "gatewayUrl": "${gateway_url}",
  "apiUrl": "${api_url}",
  "wsUrl": "${ws_url}",
  "portalUrl": "${portal_url}",
  "ekycUrl": "${ekyc_url}",
  "updatedAt": "${now_utc}"
}
EOF

    local api_const_file="$ROOT_DIR/mobile/lib/core/constants/api_constants.dart"
    if [ -f "$api_const_file" ]; then
        sed -i -E "s|defaultValue: 'https?://[^']*'|defaultValue: '${api_url}'|g" "$api_const_file"
        sed -i -E "s|defaultValue: 'wss?://[^']*'|defaultValue: '${ws_url}'|g" "$api_const_file"
    fi

    if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        git add "$ROOT_DIR/cloud-endpoint.json" "$api_const_file" 2>/dev/null || true
        if ! git diff --cached --quiet 2>/dev/null; then
            git commit -m "chore: auto-sync active Codespace endpoint (${CODESPACE_NAME}) [skip ci]" >/dev/null 2>&1 || true
            git push origin HEAD:main >/dev/null 2>&1 || true
            echo -e "  ${GREEN}✓ Đã tự động đẩy cấu hình Cloud Endpoint lên GitHub!${NC}"
        else
            echo -e "  ${GREEN}✓ Cấu hình Cloud Endpoint trên GitHub đã là bản mới nhất!${NC}"
        fi
    fi

    echo -e "  • Link Web Quầy Giao Dịch (5173): ${BOLD}${CYAN}${portal_url}${NC}"
    echo -e "  • Link API Gateway Mobile (8080): ${BOLD}${CYAN}${gateway_url}${NC}"
    echo -e "  • Link eKYC AI Server (8091):     ${BOLD}${CYAN}${ekyc_url}${NC}"
}

is_ngrok_active() {
    local tunnels_json
    tunnels_json=$(curl -fsS -m 2 http://127.0.0.1:4040/api/tunnels 2>/dev/null || true)
    if [[ "$tunnels_json" == *'"public_url"'* ]]; then
        return 0
    fi
    if systemctl --user is-active ngrok >/dev/null 2>&1 || pgrep -x ngrok >/dev/null 2>&1; then
        return 0
    fi
    return 1
}

start_ngrok() {
    echo -e "\n${BLUE}🌐 [NGROK] KHỞI ĐỘNG PUBLIC TUNNEL CHO MOBILE APP & EXTERNAL CLIENTS...${NC}"

    if is_ngrok_active; then
        echo -e "  ${GREEN}✓ Ngrok tunnel đã đang hoạt động!${NC}"
        echo -e "  🌐 Gateway Public:    ${BOLD}${CYAN}https://${NGROK_DOMAIN}${NC}"
        echo -e "  📡 WebSocket Public:  ${BOLD}${CYAN}wss://${NGROK_DOMAIN}/ws-native${NC}"
        echo -e "  📊 Web Inspector:     ${CYAN}http://127.0.0.1:4040${NC}"
        return 0
    fi

    if [ ! -x "$NGROK_BIN" ]; then
        echo -e "  ${YELLOW}⚠️ Không tìm thấy binary ngrok tại: $NGROK_BIN (bỏ qua).${NC}"
        return 0
    fi

    echo -e "  • Đang khởi chạy Ngrok Tunnel (chuyển tiếp tới http://localhost:8080)..."
    if command -v systemd-run >/dev/null 2>&1 && systemctl --user status >/dev/null 2>&1; then
        systemd-run --user --unit=ngrok "$NGROK_BIN" start --all >/dev/null 2>&1 || \
            nohup "$NGROK_BIN" start --all > "$NGROK_LOG_FILE" 2>&1 &
    else
        nohup "$NGROK_BIN" start --all > "$NGROK_LOG_FILE" 2>&1 &
    fi

    local wait_n=0 tunnels_json=""
    while [ $wait_n -lt 10 ]; do
        tunnels_json=$(curl -fsS -m 2 http://127.0.0.1:4040/api/tunnels 2>/dev/null || true)
        if [[ "$tunnels_json" == *'"public_url"'* ]]; then
            break
        fi
        sleep 1
        wait_n=$((wait_n + 1))
        echo -ne "  • Chờ Ngrok Tunnel sẵn sàng... ($wait_n/10s)   \r"
    done
    echo ""

    if [[ "$tunnels_json" == *'"public_url"'* ]]; then
        echo -e "  ${GREEN}✓ Ngrok Public Tunnel đã sẵn sàng 100%!${NC}"
        echo -e "  🌐 Gateway Public:    ${BOLD}${CYAN}https://${NGROK_DOMAIN}${NC}"
        echo -e "  📡 WebSocket Public:  ${BOLD}${CYAN}wss://${NGROK_DOMAIN}/ws-native${NC}"
        echo -e "  📊 Local Dashboard:   ${CYAN}http://127.0.0.1:4040${NC}"
    else
        echo -e "  ${YELLOW}⚠️ Ngrok chưa mở tunnel trong 10s. Kiểm tra log: ./run.sh logs ngrok${NC}"
    fi
}

stop_ngrok() {
    echo -e "\n${YELLOW}🛑 [NGROK] ĐANG DỪNG PUBLIC TUNNEL...${NC}"
    systemctl --user stop ngrok 2>/dev/null || true
    pkill -x ngrok 2>/dev/null || true
    echo -e "  ${GREEN}✓ Đã dừng toàn bộ tiến trình Ngrok Tunnel an toàn.${NC}"
}

status_ngrok() {
    echo -e "\n${BOLD}${CYAN}🌐 [NGROK STATUS] KIỂM TRA TRẠNG THÁI PUBLIC TUNNEL...${NC}"
    if is_ngrok_active; then
        echo -e "  • Trạng thái Service:  ${GREEN}🟢 ĐANG CHẠY (ACTIVE)${NC}"
        echo -e "  • Domain Thường Trực:  ${BOLD}${CYAN}https://${NGROK_DOMAIN}${NC}"
        echo -e "  • WebSocket STOMP:     ${BOLD}${CYAN}wss://${NGROK_DOMAIN}/ws-native${NC}"
        echo -e "  • Chuyển tiếp tới:     ${YELLOW}http://localhost:8080 (API Gateway)${NC}"
        echo -e "  • Bảng điều khiển Web: ${CYAN}http://127.0.0.1:4040${NC}"

        echo -ne "  • Kiểm tra Gateway qua Ngrok: "
        local probe code lat
        probe=$(http_probe "https://$NGROK_DOMAIN/actuator/health" 6)
        code="${probe%%|*}"
        lat="${probe#*|}"
        if http_is_ok "$code" 0; then
            echo -e "${GREEN}🟢 SẴN SÀNG (${lat}, HTTP ${code})${NC}"
        elif [ "$code" = "502" ]; then
            echo -e "${RED}🔴 LỖI 502 (ERR_NGROK_8012)${NC} — Ngrok đã bật nhưng API Gateway :8080 chưa chạy!"
        else
            echo -e "${RED}🔴 KHÔNG PHẢN HỒI (HTTP ${code})${NC}"
        fi
    else
        echo -e "  • Trạng thái Service:  ${RED}🔴 ĐÃ DỪNG (INACTIVE)${NC}"
        echo -e "  👉 Sử dụng lệnh: './run.sh ngrok start' để kích hoạt."
    fi
}

restart_ngrok() {
    stop_ngrok
    sleep 1
    start_ngrok
}

manage_ngrok() {
    local action="${1:-menu}"
    case "$action" in
        start)   start_ngrok ;;
        stop)    stop_ngrok ;;
        status)  status_ngrok ;;
        restart) restart_ngrok ;;
        menu|*)
            echo -e "\n${BOLD}${CYAN}🌐 QUẢN TRỊ NGROK PUBLIC TUNNEL (CHO THIẾT BỊ DI ĐỘNG & TEST THẬT):${NC}"
            echo -e "  ${GREEN}1.${NC} 🚀 Khởi động Ngrok Tunnel (https://$NGROK_DOMAIN)"
            echo -e "  ${YELLOW}2.${NC} 🛑 Dừng Ngrok Tunnel"
            echo -e "  ${BLUE}3.${NC} 🔄 Khởi động lại Ngrok Tunnel"
            echo -e "  ${CYAN}4.${NC} 🔍 Kiểm tra chi tiết trạng thái & ping"
            echo -e "  ${GRAY}0.${NC} ↩️  Quay lại menu chính"
            read -rp "👉 Chọn thao tác [0-4]: " n_choice
            case "$n_choice" in
                1) start_ngrok ;;
                2) stop_ngrok ;;
                3) restart_ngrok ;;
                4) status_ngrok ;;
                0) return 0 ;;
                *) echo -e "${RED}Lựa chọn không hợp lệ!${NC}" ;;
            esac
            ;;
    esac
}

# ==============================================================================
# KHỞI ĐỘNG & DỪNG TOÀN BỘ HỆ THỐNG
# ==============================================================================
start_all() {
    print_banner
    echo -e "${GREEN}${BOLD}🚀 ĐANG KHỞI ĐỘNG TOÀN BỘ HỆ THỐNG CORE BANKING (INFRA + BE + AI + FE + NGROK)...${NC}\n"
    start_infra all || return 1
    start_be all --skip-infra || return 1
    start_fe || return 1
    sync_codespace_endpoint
    start_ngrok

    echo -e "\n${GREEN}${BOLD}================================================================================${NC}"
    echo -e "${GREEN}${BOLD}🎉 TOÀN BỘ HỆ THỐNG ĐÃ HOẠT ĐỘNG HOÀN TOÀN!${NC}"
    if [ -n "${CODESPACE_NAME:-}" ]; then
        local domain="${GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN:-app.github.dev}"
        echo -e "   • Web Teller Portal (Public): ${BOLD}${CYAN}https://${CODESPACE_NAME}-5173.${domain}${NC}"
        echo -e "   • Mobile Cloud Gateway:       ${BOLD}${CYAN}https://${CODESPACE_NAME}-8080.${domain}${NC}"
        echo -e "   • eKYC Orchestrator (Public): ${BOLD}${CYAN}https://${CODESPACE_NAME}-8091.${domain}${NC}"
    else
        echo -e "   • Frontend React Portal:      ${BOLD}${CYAN}http://localhost:5173${NC}"
        echo -e "   • API Gateway Routing:        ${BOLD}${CYAN}http://localhost:8080${NC}"
        echo -e "   • Mobile Public Tunnel (ngrok):${BOLD}${CYAN}https://${NGROK_DOMAIN}${NC}"
        echo -e "   • Mobile WebSocket (STOMP):   ${BOLD}${CYAN}wss://${NGROK_DOMAIN}/ws-native${NC}"
        echo -e "   • eKYC / Chatbot / Wealth:    ${BOLD}${CYAN}http://localhost:8091 / :8000 / :8099${NC}"
        echo -e "   • Lending / Recon (.NET 9):   ${BOLD}${CYAN}http://localhost:8089 / :8088${NC}"
        echo -e "   • Risk / Card / Switch:       ${BOLD}${CYAN}http://localhost:8086 / :8087 / :8093${NC}"
        echo -e "   • MinIO / Kafka UI / RabbitMQ:${BOLD}${CYAN}http://localhost:9001 / :8090 / :15672${NC}"
        echo -e "   • Ngrok Web Inspector:        ${BOLD}${CYAN}http://127.0.0.1:4040${NC}"
    fi
    echo -e "${GREEN}${BOLD}================================================================================${NC}"
}

stop_all() {
    echo -e "\n${YELLOW}🛑 ĐANG DỪNG CÁC TIẾN TRÌNH HỆ THỐNG...${NC}"
    if is_ngrok_active; then
        stop_ngrok >/dev/null 2>&1 || true
        echo -e "  ${GREEN}✓ Đã dừng Ngrok Tunnel.${NC}"
    fi
    stop_fe
    if ensure_docker_daemon >/dev/null 2>&1; then
        echo -e "  • Đang dừng toàn bộ Backend Microservices & Cụm Hạ Tầng Docker..."
        dc down --remove-orphans 2>/dev/null || true
        echo -e "  ${GREEN}✓ Đã dừng toàn bộ Backend & Cụm Hạ Tầng Docker an toàn.${NC}"
    fi
}

# ==============================================================================
# KIỂM TRA SỨC KHỎE, ĐỘ TRỄ & CHẨN ĐOÁN LỖI (STATUS / DOCTOR)
# ==============================================================================
print_http_status_row() {
    local name="$1" url="$2" port_desc="$3" strict="${4:-0}"
    local probe code latency
    probe=$(http_probe "$url" 4)
    code="${probe%%|*}"
    latency="${probe#*|}"
    if http_is_ok "$code" "$strict"; then
        printf "%-32s %-16s ${GREEN}%-12s${NC} %s\n" "$name" "$port_desc" "🟢 ONLINE" "$latency"
    else
        printf "%-32s %-16s ${RED}%-12s${NC} %s\n" "$name" "$port_desc" "🔴 OFFLINE" "(HTTP $code)"
    fi
}

check_status() {
    echo -e "\n${BOLD}${CYAN}================================================================================${NC}"
    echo -e "${BOLD}${CYAN}🔍 BẢNG TRẠNG THÁI SỨC KHỎE TOÀN BỘ HỆ THỐNG (HEALTH & LATENCY AUDIT)${NC}"
    echo -e "${BOLD}${CYAN}================================================================================${NC}"

    printf "%-32s %-16s %-12s %s\n" "THÀNH PHẦN HỆ THỐNG" "CỔNG / GIAO THỨC" "TRẠNG THÁI" "ĐỘ TRỄ / CHI TIẾT"
    echo "--------------------------------------------------------------------------------"

    print_http_status_row "Frontend React Portal" "http://localhost:5173" "HTTP :5173" 0

    local svc
    for svc in "${ALL_BE_SERVICES[@]}"; do
        local port="${SVC_PORT[$svc]}"
        local path="${SVC_HEALTH[$svc]}"
        local label="${SVC_LABEL[$svc]}"
        if [ "$port" = "internal" ]; then
            local st
            st=$(container_status "${SVC_CONTAINER[$svc]}")
            if [ "$st" = "healthy" ] || [ "$st" = "running" ]; then
                printf "%-32s %-16s ${GREEN}%-12s${NC} %s\n" "$label" "gRPC :50051" "🟢 ONLINE" "$st"
            else
                printf "%-32s %-16s ${RED}%-12s${NC} %s\n" "$label" "gRPC :50051" "🔴 OFFLINE" "$st"
            fi
        else
            print_http_status_row "$label" "http://localhost:$port$path" "HTTP :$port" 1
        fi
    done

    print_http_status_row "MinIO Object Storage" "http://localhost:9000/minio/health/live" "HTTP :9000/9001" 1
    print_http_status_row "Kafka UI Management" "http://localhost:8090" "HTTP :8090" 0
    print_http_status_row "RabbitMQ Management UI" "http://localhost:15672" "HTTP :15672" 0
    print_http_status_row "Ngrok Local Inspector UI" "http://127.0.0.1:4040/api/tunnels" "HTTP :4040" 1
    if [ -n "$NGROK_DOMAIN" ]; then
        print_http_status_row "Ngrok Public Gateway (Mobile)" "https://$NGROK_DOMAIN/actuator/health" "HTTPS :443" 0
    fi

    echo "--------------------------------------------------------------------------------"
    local db_entry label _svc container user db port
    for db_entry in "${PG_DBS[@]}"; do
        IFS="|" read -r label _svc container user db port <<< "$db_entry"
        if "$DOCKER_BIN" exec "$container" pg_isready -U "$user" -d "$db" >/dev/null 2>&1; then
            printf "%-32s %-16s ${GREEN}%-12s${NC} %s\n" "$label" "TCP :$port" "🟢 ONLINE" "pg_isready"
        else
            printf "%-32s %-16s ${RED}%-12s${NC} %s\n" "$label" "TCP :$port" "🔴 OFFLINE" "-"
        fi
    done

    if "$DOCKER_BIN" exec ewallet-redis redis-cli ping >/dev/null 2>&1; then
        printf "%-32s %-16s ${GREEN}%-12s${NC} %s\n" "Redis Cluster & Distributed Lock" "TCP :6379" "🟢 ONLINE" "PONG"
    else
        printf "%-32s %-16s ${RED}%-12s${NC} %s\n" "Redis Cluster" "TCP :6379" "🔴 OFFLINE" "-"
    fi

    echo -e "${BOLD}${CYAN}================================================================================${NC}"
    echo -e "  • Danh sách Containers Docker:"
    dc ps --format "table {{.Name}}\t{{.Status}}\t{{.Ports}}" 2>/dev/null || "$DOCKER_BIN" ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
    echo -e "${BOLD}${CYAN}================================================================================${NC}"
}

run_doctor() {
    echo -e "\n${BOLD}${CYAN}🩺 [DOCTOR] CHẨN ĐOÁN MÔI TRƯỜNG & HẠ TẦNG BUILD/RUNTIME:${NC}"
    ensure_docker_daemon || return 1
    echo -e "  ${GREEN}✓ Docker Compose:${NC} $(dc version --short 2>/dev/null || echo ok) | BuildKit=$DOCKER_BUILDKIT | Bake=${COMPOSE_BAKE:-false}"
    if "$DOCKER_BIN" buildx version >/dev/null 2>&1; then
        echo -e "  ${GREEN}✓ Docker Buildx:${NC} $($DOCKER_BIN buildx version 2>/dev/null | head -n 1)"
    else
        echo -e "  ${YELLOW}⚠️ Không có docker buildx — build chạy tuần tự hơn.${NC}"
    fi
    if command -v mvn >/dev/null 2>&1; then
        echo -e "  ${GREEN}✓ Maven:${NC} $(mvn -v 2>/dev/null | head -n 1) (-T ${MVN_THREADS:-1C})"
    else
        echo -e "  ${YELLOW}⚠️ Chưa cài mvn local (sẽ dùng Maven container fallback).${NC}"
    fi
    if [ -f "$ROOT_DIR/.env" ]; then
        echo -e "  ${GREEN}✓ File .env:${NC} tồn tại"
    else
        echo -e "  ${YELLOW}⚠️ Thiếu .env (cp .env.example .env nếu cần custom secrets).${NC}"
    fi

    local rmq_st
    rmq_st=$(container_status "ewallet-rabbitmq")
    echo -e "  • Trạng thái ewallet-rabbitmq: ${BOLD}${rmq_st}${NC}"
    if [ "$rmq_st" = "restarting" ] || [ "$rmq_st" = "exited" ]; then
        heal_rabbitmq_if_broken || true
    fi

    local -a dirty_java=()
    local svc
    for svc in "${JAVA_BE_SERVICES[@]}"; do
        if java_service_needs_build "$svc"; then
            dirty_java+=("$svc")
        fi
    done
    if [ ${#dirty_java[@]} -gt 0 ]; then
        echo -e "  ${YELLOW}• Java services cần build lại JAR:${NC} ${dirty_java[*]}"
    else
        echo -e "  ${GREEN}✓ Toàn bộ JAR Java đều khớp với source mới nhất.${NC}"
    fi
}

# ==============================================================================
# KIỂM THỬ E2E, ĐỐI SOÁT SỔ CÁI, KÉT QUỸ, TOKENS
# ==============================================================================
run_test() {
    local scenario="${1:-menu}"
    shift 2>/dev/null || true

    case "$scenario" in
        08|multi|8)       "$ROOT_DIR/scripts/e2e/08-multi-scenario-real-test.sh" ;;
        ekyc|nfc)         python3 "$ROOT_DIR/scripts/e2e/24-ekyc-ai-full-pipeline-test.py" ;;
        ekyc-deep|exceptions) python3 "$ROOT_DIR/scripts/e2e/25-ekyc-comprehensive-real-data-exceptions-e2e.py" ;;
        chatbot|rag)      python3 "$ROOT_DIR/scripts/e2e/23-chatbot-deep-e2e-audit.py" ;;
        master|all)       "$ROOT_DIR/scripts/e2e/19-master-full-ecosystem-test.sh" ;;
        suite|business)   "$ROOT_DIR/scripts/e2e/14-comprehensive-business-suite.sh" ;;
        risk)             "$ROOT_DIR/scripts/e2e/27-risk-limit.sh" ;;
        card)             "$ROOT_DIR/scripts/e2e/28-card-service.sh" ;;
        recon)            "$ROOT_DIR/scripts/e2e/29-reconciliation-eod.sh" ;;
        lending|loan)     "$ROOT_DIR/scripts/e2e/30-lending-lifecycle.sh" ;;
        polyglot)
            "$ROOT_DIR/scripts/e2e/27-risk-limit.sh" && \
            "$ROOT_DIR/scripts/e2e/28-card-service.sh" && \
            "$ROOT_DIR/scripts/e2e/29-reconciliation-eod.sh" && \
            "$ROOT_DIR/scripts/e2e/30-lending-lifecycle.sh" && \
            "$ROOT_DIR/scripts/e2e/32-polyglot-3-services.sh" && \
            "$ROOT_DIR/scripts/e2e/33-realtime-elixir-chat.sh" && \
            "$ROOT_DIR/scripts/e2e/34-crypto-rust-otp-signing.sh" && \
            "$ROOT_DIR/scripts/e2e/35-savings-kotlin-lifecycle.sh"
            ;;
        menu|*)
            echo -e "\n${PURPLE}${BOLD}🧪 CHỌN KỊCH BẢN KIỂM THỬ TỰ ĐỘNG (E2E TEST SUITES):${NC}"
            echo -e "  ${GREEN}1.${NC} 🎯 8 Kịch Bản Giao Dịch Dữ Liệu Thật Lõi (scripts/e2e/08-...)"
            echo -e "  ${GREEN}2.${NC} 🪪 eKYC AI & NFC Chip CCCD Toàn Trình (scripts/e2e/24-...)"
            echo -e "  ${GREEN}3.${NC} 🛡️  Kiểm Thử Ngoại Lệ eKYC (scripts/e2e/25-...)"
            echo -e "  ${GREEN}4.${NC} 🤖 Chatbot GenAI RAG Cố Vấn Tài Chính (scripts/e2e/23-...)"
            echo -e "  ${GREEN}5.${NC} 👑 Master Ecosystem Full Test Suite (scripts/e2e/19-...)"
            echo -e "  ${GREEN}6.${NC} 💼 Bộ Nghiệp Vụ Toàn Diện (scripts/e2e/14-...)"
            echo -e "  ${GREEN}7.${NC} 🧩 Polyglot E2E: Risk / Card / Reconciliation / Lending (27..30)"
            echo -e "  ${YELLOW}0.${NC} ↩️  Quay lại menu chính"
            read -rp "👉 Chọn kịch bản kiểm thử [0-7]: " t_choice
            case "$t_choice" in
                1) run_test 08 ;;
                2) run_test ekyc ;;
                3) run_test ekyc-deep ;;
                4) run_test chatbot ;;
                5) run_test master ;;
                6) run_test suite ;;
                7) run_test risk && run_test card && run_test recon && run_test lending ;;
                0) return 0 ;;
                *) echo -e "${RED}Lựa chọn không hợp lệ!${NC}" ;;
            esac
            ;;
    esac
}

check_ledger() {
    echo -e "\n${CYAN}📊 [ĐỐI SOÁT SỔ CÁI] TRUY VẤN SỐ DƯ KÉP NỢ 1011 / CÓ 4211 THỜI GIAN THỰC...${NC}"
    "$DOCKER_BIN" exec -i ewallet-postgres-ledger psql -U ledger_app_user -d ewallet_ledger_db << 'EOF'
SELECT
    account_id,
    side,
    COUNT(*) AS total_postings,
    TO_CHAR(SUM(amount), 'FM999,999,999,999') || ' VND' AS total_amount
FROM ledger_postings
GROUP BY account_id, side
ORDER BY side DESC, account_id;

SELECT
    TO_CHAR(COALESCE(SUM(CASE WHEN side = 'DEBIT' THEN amount ELSE 0 END), 0), 'FM999,999,999,999.00') || ' VND' AS total_debit,
    TO_CHAR(COALESCE(SUM(CASE WHEN side = 'CREDIT' THEN amount ELSE 0 END), 0), 'FM999,999,999,999.00') || ' VND' AS total_credit,
    TO_CHAR(COALESCE(SUM(CASE WHEN side = 'DEBIT' THEN amount ELSE 0 END), 0) - COALESCE(SUM(CASE WHEN side = 'CREDIT' THEN amount ELSE 0 END), 0), 'FM999,999,999,999.00') || ' VND' AS delta_balance
FROM ledger_postings;
EOF
}

check_vault() {
    echo -e "\n${YELLOW}💰 [KÉT QUỸ CHI NHÁNH] TÌNH HÌNH TỒN QUỸ CHI NHÁNH QUẬN 1 (BR_Q1)...${NC}"
    "$DOCKER_BIN" exec -i ewallet-postgres-payment psql -U payment_db_user -d ewallet_payment_db << 'EOF'
SELECT
    branch_id,
    COUNT(CASE WHEN status = 'COMPLETED' THEN 1 END) AS successful_deposits,
    COUNT(CASE WHEN status = 'PENDING_APPROVAL' THEN 1 END) AS pending_approvals,
    COUNT(CASE WHEN status = 'REJECTED' THEN 1 END) AS rejected_deposits,
    TO_CHAR(COALESCE(SUM(CASE WHEN status = 'COMPLETED' THEN amount ELSE 0 END), 0), 'FM999,999,999,999') || ' VND' AS total_cash_collected
FROM cash_deposits
WHERE branch_id = 'BR_Q1'
GROUP BY branch_id;
EOF
}

generate_tokens() {
    echo -e "\n${BLUE}🔑 CẤP MỚI VÀ LÀM MỚI JWT BEARER TOKENS CHO CÁN BỘ NGÂN HÀNG...${NC}"
    if [ -f "$ROOT_DIR/scripts/e2e/generate-staff-tokens.sh" ]; then
        local jwt_secret="${JWT_SECRET:-}"
        if [ -z "$jwt_secret" ] && [ -f "$ROOT_DIR/.env" ]; then
            jwt_secret="$(grep -E '^JWT_SECRET=' "$ROOT_DIR/.env" | head -n1 | cut -d'=' -f2- || true)"
        fi
        if [ -n "$jwt_secret" ]; then
            JWT_SECRET="$jwt_secret" "$ROOT_DIR/scripts/e2e/generate-staff-tokens.sh"
        else
            "$ROOT_DIR/scripts/e2e/generate-staff-tokens.sh"
        fi
    else
        echo -e "  ${RED}Không tìm thấy script generate-staff-tokens.sh${NC}"
        return 1
    fi
}

# ==============================================================================
# BIÊN DỊCH & REBUILD CONTAINER SIÊU TỐC (INCREMENTAL + PARALLEL)
# ==============================================================================
build_all() {
    local target="all"
    local clean_flag=0
    local no_cache=0

    while [ $# -gt 0 ]; do
        case "$1" in
            be|backend|maven|docker|all) target="$1" ;;
            --clean)    clean_flag=1 ;;
            --no-cache) no_cache=1 ;;
            *)
                echo -e "${RED}❌ Tham số không hợp lệ cho 'build': $1${NC}"
                return 1
                ;;
        esac
        shift
    done

    local -a mvn_goals=(install)
    [ "$clean_flag" -eq 1 ] && mvn_goals=(clean install)

    local -a build_flags=()
    [ "$no_cache" -eq 1 ] && build_flags+=(--no-cache)

    echo -e "\n${BLUE}📦 [BIÊN DỊCH & ĐÓNG GÓI NHANH] TARGET: ${target} (Maven -T ${MVN_THREADS:-1C}, BuildKit/Bake=${COMPOSE_BAKE:-false})...${NC}"
    case "$target" in
        be|backend|maven)
            run_mvn_fast -DskipTests "${mvn_goals[@]}" || return 1
            echo -e "  ${GREEN}✓ Đã biên dịch xong toàn bộ Backend Java!${NC}"
            ;;
        docker)
            ensure_docker_daemon || return 1
            dc build "${build_flags[@]}" || return 1
            echo -e "  ${GREEN}✓ Đã build xong toàn bộ Docker images!${NC}"
            ;;
        all)
            ensure_docker_daemon || return 1
            echo -e "  • Bước 1/2: Maven song song (${mvn_goals[*]})..."
            run_mvn_fast -DskipTests "${mvn_goals[@]}" || return 1
            echo -e "  • Bước 2/2: Docker Compose build song song (Bake/BuildKit)..."
            dc build "${build_flags[@]}" || return 1
            echo -e "  ${GREEN}✓ Toàn bộ hệ thống Backend & Docker đã được đóng gói sẵn sàng!${NC}"
            ;;
    esac
}

verify_deployed_jar() {
    local svc="$1"
    local jar_label="$2"
    local skip_maven="${3:-0}"
    local jar
    jar=$(find_service_jar "$svc" || true)
    if [ -z "$jar" ]; then
        echo -e "  ${YELLOW}⚠️  $svc: không tìm thấy jar trong target/ để đối chiếu${NC}"
        return 0
    fi
    local host_sha container_sha
    host_sha=$(sha256sum "$jar" | awk '{print $1}')
    container_sha=$("$DOCKER_BIN" exec "${SVC_CONTAINER[$svc]}" sha256sum /app/app.jar 2>/dev/null | awk '{print $1}' || true)
    if [ -n "$container_sha" ] && [ "$host_sha" = "$container_sha" ]; then
        echo -e "  ${GREEN}✓ $svc: container chạy đúng ${jar_label}${NC} ${GRAY}($(basename "$jar"), sha ${host_sha:0:12})${NC}"
    else
        echo -e "  ${RED}❌ $svc: container KHÔNG khớp ${jar_label} (host=${host_sha:0:12} container=${container_sha:0:12})${NC}"
        return 1
    fi

    if [ "$skip_maven" -eq 0 ]; then
        local newer_src
        newer_src=$(find "$ROOT_DIR/backend/services/$svc/src" -type f -newer "$jar" 2>/dev/null | head -n 1 || true)
        if [ -n "$newer_src" ]; then
            echo -e "  ${YELLOW}⚠️  $svc: có source mới hơn jar (${newer_src##*/}) — hãy rebuild không kèm --skip-maven${NC}"
            return 1
        fi
    fi
    return 0
}

detect_changed_services() {
    local svc
    for svc in "${ALL_BE_SERVICES[@]}"; do
        if is_java_service "$svc"; then
            if java_service_needs_build "$svc" || service_image_needs_build "$svc" 1; then
                printf '%s\n' "$svc"
            fi
        else
            if service_image_needs_build "$svc" 1; then
                printf '%s\n' "$svc"
            fi
        fi
    done
}

rebuild_containers() {
    ensure_docker_daemon || return 1

    local max_wait=60
    local skip_maven=0
    local clean_maven=0
    local no_cache=0
    local -a requested=()

    while [ $# -gt 0 ]; do
        case "$1" in
            --skip-maven) skip_maven=1 ;;
            --clean)      clean_maven=1 ;;
            --no-cache)   no_cache=1 ;;
            --changed)    requested+=("changed") ;;
            *)            requested+=("$1") ;;
        esac
        shift
    done

    local target="${requested[0]:-menu}"
    if [ "$target" = "menu" ]; then
        print_banner
        echo -e "\n${BOLD}${CYAN}🔄 REBUILD & REDEPLOY NHANH (MAVEN -T ${MVN_THREADS:-1C} + BAKE PARALLEL BUILD)${NC}\n"
        local i=1 svc
        for svc in "${ALL_BE_SERVICES[@]}"; do
            echo -e "  ${GREEN}${i}.${NC} $svc ${GRAY}(:${SVC_PORT[$svc]})${NC}"
            i=$((i + 1))
        done
        local changed_idx=$i
        local all_idx=$((i + 1))
        echo -e "  ${CYAN}${changed_idx}.${NC} ⚡ CHỈ CÁC SERVICE CÓ THAY ĐỔI (changed)"
        echo -e "  ${GREEN}${all_idx}.${NC} 📦 TẤT CẢ ${#ALL_BE_SERVICES[@]} Backend & AI Services"
        echo -e "  ${GRAY}0.${NC} ↩️  Quay lại menu chính"
        read -rp "👉 Chọn service cần rebuild [0-${all_idx}]: " r_choice
        if [ "$r_choice" = "0" ]; then
            return 0
        elif [ "$r_choice" = "$changed_idx" ]; then
            target="changed"
        elif [ "$r_choice" = "$all_idx" ]; then
            target="all"
        elif [[ "$r_choice" =~ ^[0-9]+$ ]] && [ "$r_choice" -ge 1 ] && [ "$r_choice" -le "${#ALL_BE_SERVICES[@]}" ]; then
            requested=("${ALL_BE_SERVICES[$((r_choice - 1))]}")
            target="${requested[0]}"
        else
            echo -e "${RED}Lựa chọn không hợp lệ!${NC}"
            return 1
        fi
    fi

    if [ "$target" = "all" ]; then
        requested=("${ALL_BE_SERVICES[@]}")
    elif [ "$target" = "changed" ]; then
        mapfile -t requested < <(detect_changed_services)
        if [ ${#requested[@]} -eq 0 ]; then
            echo -e "\n${GREEN}✓ Không có service nào có thay đổi so với JAR/Docker image hiện tại.${NC}"
            return 0
        fi
        echo -e "\n${CYAN}⚡ Phát hiện ${#requested[@]} service cần rebuild:${NC} ${requested[*]}"
    fi

    local svc
    for svc in "${requested[@]}"; do
        if ! is_valid_service "$svc"; then
            echo -e "${RED}❌ Service không hợp lệ: $svc${NC}"
            echo -e "${GRAY}Danh sách hợp lệ: ${ALL_BE_SERVICES[*]} (hoặc 'changed' / 'all')${NC}"
            return 1
        fi
    done

    local -a java_targets=()
    for svc in "${requested[@]}"; do
        is_java_service "$svc" && java_targets+=("$svc")
    done

    local jar_label="jar vừa build"
    if [ ${#java_targets[@]} -gt 0 ]; then
        if [ "$skip_maven" -eq 1 ]; then
            jar_label="jar có sẵn trong target/"
            echo -e "\n${YELLOW}⚙️  [1/3] --skip-maven: bỏ qua biên dịch, dùng ${jar_label}${NC}"
        else
            echo -e "\n${BLUE}⚙️  [1/3] MAVEN PACKAGE SONG SONG (${java_targets[*]})...${NC}"
            local mvn_mode="package"
            [ "$clean_maven" -eq 1 ] && mvn_mode="clean"
            build_java_modules "$mvn_mode" "${java_targets[@]}" || return 1
        fi
    fi

    local -a build_flags=()
    [ "$no_cache" -eq 1 ] && build_flags+=(--no-cache)

    echo -e "\n${BLUE}🐳 [2/3] BUILD IMAGE SONG SONG & TÁI TẠO CONTAINER: ${requested[*]}...${NC}"
    if ! dc build "${build_flags[@]}" "${requested[@]}"; then
        echo -e "  ${RED}❌ Build Docker image thất bại!${NC}"
        return 1
    fi
    if ! dc up -d --no-deps --force-recreate --no-build "${requested[@]}"; then
        echo -e "  ${RED}❌ Tái tạo container thất bại!${NC}"
        return 1
    fi
    echo -e "  ${GREEN}✓ Đã build & tái tạo container: ${requested[*]}${NC}"

    echo -e "\n${BLUE}🩺 [3/3] KIỂM TRA SỨC KHỎE SONG SONG & ĐỐI CHIẾU JAR:${NC}"
    local failed=0
    if ! wait_services_ready "$max_wait" "${requested[@]}"; then
        failed=1
    fi
    for svc in "${java_targets[@]}"; do
        verify_deployed_jar "$svc" "$jar_label" "$skip_maven" || failed=1
    done

    if [ "$failed" -eq 0 ]; then
        echo -e "\n${GREEN}${BOLD}🎉 REBUILD HOÀN TẤT! Toàn bộ container đã lên và chạy đúng bản mới nhất.${NC}"
    else
        echo -e "\n${YELLOW}⚠️ Rebuild xong nhưng có service chưa sẵn sàng hoặc lệch JAR.${NC}"
    fi
    return "$failed"
}

# ==============================================================================
# XEM LOGS & DỌN DẸP
# ==============================================================================
view_logs() {
    local target="${1:-fe}"
    local tail_lines="${2:-100}"
    case "$target" in
        fe|frontend)
            echo -e "\n${CYAN}📄 Logs Frontend React ($FE_LOG_FILE)... (Ctrl+C để thoát)${NC}"
            if [ -f "$FE_LOG_FILE" ]; then
                tail -n "$tail_lines" -f "$FE_LOG_FILE"
            else
                echo -e "${YELLOW}Chưa có file log Frontend: $FE_LOG_FILE${NC}"
            fi
            ;;
        ngrok|tunnel)
            echo -e "\n${CYAN}📄 Logs Ngrok Tunnel... (Ctrl+C để thoát)${NC}"
            if journalctl --user -u ngrok -n 20 >/dev/null 2>&1; then
                journalctl --user -u ngrok -n "$tail_lines" -f
            elif [ -f "$NGROK_LOG_FILE" ]; then
                tail -n "$tail_lines" -f "$NGROK_LOG_FILE"
            else
                echo -e "${YELLOW}Chưa có log file cho Ngrok. Kiểm tra: ./run.sh ngrok status${NC}"
            fi
            ;;
        be|all)
            echo -e "\n${CYAN}📄 Logs cụm Backend... (Ctrl+C để thoát)${NC}"
            dc logs --tail="$tail_lines" -f "${ALL_BE_SERVICES[@]}"
            ;;
        *)
            echo -e "\n${CYAN}📄 Logs Docker service: $target... (Ctrl+C để thoát)${NC}"
            dc logs --tail="$tail_lines" -f "$target"
            ;;
    esac
}

clean_temp() {
    echo -e "${YELLOW}🧹 Đang dọn dẹp log, pid và các file tạm...${NC}"
    stop_fe
    rm -f "$FE_PID_FILE" "$FE_LOG_FILE" "$NGROK_LOG_FILE"
    stop_ngrok >/dev/null 2>&1 || true
    echo -e "${GREEN}✓ Đã dọn sạch các file tạm thời!${NC}"
}

# ==============================================================================
# MENU CLI TƯƠNG TÁC
# ==============================================================================
interactive_menu() {
    while true; do
        print_banner
        echo -e "  ${BOLD}VUI LÒNG CHỌN MỘT THAO TÁC:${NC}"
        echo -e "  ${GREEN}1.${NC} 🚀 ${BOLD}Khởi Động Toàn Bộ Hệ Thống${NC} (Infra + BE + AI + FE + Ngrok)"
        echo -e "  ${GREEN}2.${NC} ⚙️  ${BOLD}Khởi Động Backend Microservices & AI${NC} (Incremental Maven + Bake)"
        echo -e "  ${GREEN}3.${NC} 🌐 ${BOLD}Khởi Động Frontend React Portal${NC} (Vite: http://localhost:5173)"
        echo -e "  ${GREEN}4.${NC} 🐳 ${BOLD}Khởi Động Cụm Hạ Tầng Docker${NC} (8 DBs, MinIO, Kafka, Redis, RabbitMQ)"
        echo -e "  ${GREEN}5.${NC} 📱 ${BOLD}Quản Trị Mobile App E-Wallet${NC} (Flutter: Run / Test / APK)"
        echo -e "  ${GREEN}6.${NC} 🌐 ${BOLD}Quản Trị Ngrok Public Tunnel${NC} (Mobile Real Device / Gateway)"
        echo -e "  ${GREEN}7.${NC} 🔍 ${BOLD}Kiểm Tra Sức Khỏe & Độ Trễ Toàn Diện${NC} (Ports & Health Audit)"
        echo -e "  ${GREEN}8.${NC} 🧪 ${BOLD}Chạy Bộ Kiểm Thử Tự Động E2E${NC} (8 Kịch bản, eKYC AI, Chatbot)"
        echo -e "  ${GREEN}9.${NC} 📊 ${BOLD}Xem Bảng Đối Soát Sổ Cái Kép Trực Tiếp${NC} (Delta = 0.00 VND)"
        echo -e "  ${GREEN}10.${NC} 💰 ${BOLD}Xem Tồn Quỹ Két Quầy Chi Nhánh & Hạn Mức 500M${NC}"
        echo -e "  ${GREEN}11.${NC} 🔑 ${BOLD}Cấp Mới JWT Tokens Cán Bộ Quầy${NC} (Teller 1, Teller 2, Manager 1)"
        echo -e "  ${GREEN}12.${NC} 📦 ${BOLD}Biên Dịch & Đóng Gói Hệ Thống${NC} (Maven -T 1C + Docker Bake)"
        echo -e "  ${BLUE}13.${NC} 📄 ${BOLD}Xem Logs Dịch Vụ${NC} (Frontend React / Docker / Ngrok)"
        echo -e "  ${YELLOW}14.${NC} 🔄 ${BOLD}Khởi Động Lại Toàn Bộ Hệ Thống${NC} (Restart Toàn Diện)"
        echo -e "  ${RED}15.${NC} 🛑 ${BOLD}Dừng Toàn Bộ Hệ Thống${NC} (Tắt FE, BE, Ngrok & Cleanup)"
        echo -e "  ${CYAN}16.${NC} 🩹 ${BOLD}Rebuild Container Với Code Mới${NC} (changed / từng service / all)"
        echo -e "  ${YELLOW}17.${NC} ♻️  ${BOLD}Restart Riêng Backend${NC} (Giữ nguyên Infra, FE & Ngrok)"
        echo -e "  ${RED}18.${NC} ⏹️  ${BOLD}Dừng Riêng Backend${NC} (Giữ nguyên Infra, FE & Ngrok)"
        echo -e "  ${PURPLE}19.${NC} 🩺 ${BOLD}Chẩn Đoán Hệ Thống (Doctor)${NC} (Kiểm tra RabbitMQ, BuildKit, JAR)"
        echo -e "  ${GRAY}0.${NC}  🚪 ${BOLD}Thoát Menu${NC}"
        echo -e " ----------------------------------------------------------------------------------------"
        read -rp "👉 Nhập lựa chọn của bạn [0-19]: " choice

        case "$choice" in
            1)  start_all; read -rp "Ấn Enter để tiếp tục..." ;;
            2)  start_be; read -rp "Ấn Enter để tiếp tục..." ;;
            3)  start_fe; read -rp "Ấn Enter để tiếp tục..." ;;
            4)  start_infra; read -rp "Ấn Enter để tiếp tục..." ;;
            5)  run_mobile; read -rp "Ấn Enter để tiếp tục..." ;;
            6)  manage_ngrok; read -rp "Ấn Enter để tiếp tục..." ;;
            7)  check_status; read -rp "Ấn Enter để tiếp tục..." ;;
            8)  run_test; read -rp "Ấn Enter để tiếp tục..." ;;
            9)  check_ledger; read -rp "Ấn Enter để tiếp tục..." ;;
            10) check_vault; read -rp "Ấn Enter để tiếp tục..." ;;
            11) generate_tokens; read -rp "Ấn Enter để tiếp tục..." ;;
            12) build_all; read -rp "Ấn Enter để tiếp tục..." ;;
            13)
                echo -e "Chọn logs: 1) Frontend  2) Gateway  3) eKYC-Service  4) AI-Inference  5) Chatbot  6) Payment  7) Wallet  8) Lending  9) Card  10) Risk  11) Recon  12) Ngrok  13) RabbitMQ"
                read -rp "Nhập [1-13] hoặc tên container: " log_choice
                case "$log_choice" in
                    1)  view_logs fe ;;
                    2)  view_logs api-gateway ;;
                    3)  view_logs ekyc-service ;;
                    4)  view_logs ai-inference-service ;;
                    5)  view_logs chatbot-service ;;
                    6)  view_logs payment-service ;;
                    7)  view_logs wallet-service ;;
                    8)  view_logs lending-service ;;
                    9)  view_logs card-service ;;
                    10) view_logs risk-limit-service ;;
                    11) view_logs reconciliation-service ;;
                    12) view_logs ngrok ;;
                    13) view_logs rabbitmq ;;
                    *)  view_logs "$log_choice" ;;
                esac
                ;;
            14) stop_all; start_all; read -rp "Ấn Enter để tiếp tục..." ;;
            15) stop_all; read -rp "Ấn Enter để tiếp tục..." ;;
            16) rebuild_containers; read -rp "Ấn Enter để tiếp tục..." ;;
            17) restart_be; read -rp "Ấn Enter để tiếp tục..." ;;
            18) stop_be; read -rp "Ấn Enter để tiếp tục..." ;;
            19) run_doctor; read -rp "Ấn Enter để tiếp tục..." ;;
            0)  echo -e "\n${GREEN}Tạm biệt! Chúc bạn làm việc hiệu quả.${NC}\n"; exit 0 ;;
            *)  echo -e "${RED}Lựa chọn không hợp lệ! Vui lòng chọn từ 0 đến 19.${NC}"; sleep 1 ;;
        esac
    done
}

# ==============================================================================
# ĐIỀU PHỐI LỆNH CLI
# ==============================================================================
print_help() {
    echo -e "${BOLD}CÁCH SỬ DỤNG BỘ ĐIỀU KHIỂN RUN.SH:${NC}"
    echo "  ./run.sh                         Mở Menu tương tác CLI"
    echo "  ./run.sh all | start             Khởi động toàn bộ (Infra + BE + AI + FE + Ngrok)"
    echo "  ./run.sh fe | stop-fe | restart-fe Quản trị Frontend React Portal (Port 5173)"
    echo "  ./run.sh be [--core|--no-ai|--rebuild|--clean-build] Khởi động BE (tự incremental Maven + Bake)"
    echo "  ./run.sh restart-be [--core|--no-ai|--rebuild|svc...] Restart riêng BE (giữ Infra/FE/Ngrok)"
    echo "  ./run.sh stop-be [svc...]        Dừng riêng cụm Backend (giữ Infra/FE/Ngrok)"
    echo "  ./run.sh infra [--core|--no-ai]  Khởi động hạ tầng Docker (+ tự sửa RabbitMQ cookie)"
    echo "  ./run.sh monitoring              Bật Kafka UI (:8090)"
    echo "  ./run.sh mobile [cmd]            Quản trị Mobile Flutter (run, test, build-apk, clean)"
    echo "  ./run.sh ngrok [cmd]             Quản trị Ngrok Tunnel (start, stop, status, restart)"
    echo "  ./run.sh test [scenario]         Chạy kiểm thử E2E (08, ekyc, chatbot, polyglot, master...)"
    echo "  ./run.sh status | health         Kiểm tra sức khỏe, độ trễ và trạng thái ports"
    echo "  ./run.sh doctor                  Chẩn đoán Docker, BuildKit/Bake, RabbitMQ & JAR staleness"
    echo "  ./run.sh build [target] [--clean] [--no-cache] Biên dịch nhanh (-T 1C + Bake)"
    echo "  ./run.sh rebuild [svc...|changed|all] [--skip-maven] [--no-cache] [--clean]"
    echo "  ./run.sh ledger | vault | tokens Đối soát sổ cái / tồn két / cấp JWT tokens"
    echo "  ./run.sh logs [svc|fe|ngrok|be] [lines] Xem logs dịch vụ"
    echo "  ./run.sh clean                   Dọn dẹp pid, port và file log tạm thời"
    echo "  ./run.sh restart | stop          Khởi động lại / Dừng toàn bộ hệ thống"
}

COMMAND="${1:-menu}"
shift 2>/dev/null || true

case "$COMMAND" in
    start|all)          start_all ;;
    sync-cloud|cloud)   sync_codespace_endpoint ;;
    ngrok|tunnel)       manage_ngrok "$@" ;;
    fe|frontend)        start_fe ;;
    stop-fe)            stop_fe ;;
    restart-fe)         stop_fe && start_fe ;;
    be|backend)         start_be "$@" ;;
    restart-be)         restart_be "$@" ;;
    stop-be)            stop_be "$@" ;;
    monitoring|kafka-ui)
        ensure_docker_daemon && dc --profile monitoring up -d kafka-ui && \
            echo -e "  ${GREEN}✓ Kafka UI sẵn sàng tại http://localhost:8090${NC}"
        ;;
    mobile)             run_mobile "$@" ;;
    infra)              start_infra "${1:-all}" ;;
    stop|down)          stop_all ;;
    restart)            stop_all && start_all ;;
    test)               run_test "$@" ;;
    ledger)             check_ledger ;;
    vault)              check_vault ;;
    tokens)             generate_tokens ;;
    build|compile)      build_all "$@" ;;
    rebuild|redeploy)   rebuild_containers "$@" ;;
    status|health)      check_status ;;
    doctor)             run_doctor ;;
    logs)               view_logs "$@" ;;
    clean)              clean_temp ;;
    menu)               interactive_menu ;;
    help|-h|--help)     print_help ;;
    *)
        echo -e "${RED}Lệnh không hợp lệ: $COMMAND${NC}"
        echo "Gõ './run.sh help' để xem danh sách lệnh hỗ trợ."
        exit 1
        ;;
esac
