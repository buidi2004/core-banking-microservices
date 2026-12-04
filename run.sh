#!/usr/bin/env bash
# ==============================================================================
# 🏦 CORE BANKING TELLER PORTAL & MICROSERVICES - BỘ ĐIỀU KHIỂN TOÀN DIỆN (RUN.SH)
# ==============================================================================
# Hỗ trợ:
#   1. Khởi động / Dừng Frontend React (Vite Port 5173)
#   2. Khởi động / Dừng toàn bộ Backend Microservices & AI Services (14 services:
#      Gateway, Identity, Wallet, Payment, Ledger, Notification, eKYC, AI-Inference,
#      Chatbot, Risk-Limit, Card-Auth-Switch, Card, Reconciliation, Lending)
#   3. Quản lý Cụm Hạ Tầng (8 Postgres DBs, MinIO, Kafka, Redis, RabbitMQ)
#   4. Quản trị Mobile App (Flutter Run, Test, Build APK, Clean)
#   5. Quản trị Ngrok Public Tunnel (Mobile Real Device / External Gateway)
#   6. Chạy Kiểm thử Toàn diện E2E (8 Kịch bản, eKYC AI Pipeline, Chatbot RAG, Master Suite)
#   7. Bảng Đối soát Sổ cái kép trực tiếp (Live Ledger Balance Delta = 0.00 VND)
#   8. Tra cứu Két quỹ quầy chi nhánh (Vault Cash Limit 500M)
#   9. Cấp mới JWT Token cho Cán bộ quầy (Teller 1, Teller 2, Manager 1)
#   10. Kiểm tra Sức khỏe và Độ trễ toàn hệ thống (Health Check & Latency Audit)
#   11. Biên dịch, dọn dẹp và đóng gói hệ thống (Maven, Docker build)
#   12. Compile Java + rebuild & tái tạo container Docker với code mới nhất (./run.sh rebuild [svc|all])
# ==============================================================================

# Thiết lập thư mục gốc
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

# Đảm bảo /usr/bin và $HOME/.local/bin luôn được ưu tiên trong PATH
if [ -d "/usr/bin" ] && [[ "$PATH" != "/usr/bin:"* ]]; then
    export PATH="/usr/bin:$PATH"
fi
if [ -d "$HOME/.local/bin" ] && [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
    export PATH="$HOME/.local/bin:$PATH"
fi

FE_DIR="$ROOT_DIR/frontend/cash-deposit-portal"
FE_PID_FILE="$ROOT_DIR/.fe.pid"
FE_LOG_FILE="$ROOT_DIR/.fe.log"

# Cấu hình Ngrok Public Tunnel (chuyển tiếp tới API Gateway :8080)
NGROK_BIN="$(command -v ngrok 2>/dev/null || echo "$HOME/.local/bin/ngrok")"
NGROK_DOMAIN="drove-bats-joyous.ngrok-free.dev"
NGROK_LOG_FILE="$ROOT_DIR/.ngrok.log"

# Bảng mã màu ANSI
BOLD='\033[1m'
NC='\033[0m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
PURPLE='\033[0;35m'
GRAY='\033[0;90m'

# Nhận diện binary docker an toàn (bỏ qua flatpak wrapper hỏng nếu có)
if [ -x "/usr/bin/docker" ] && (! command -v flatpak-spawn >/dev/null 2>&1); then
    DOCKER_BIN="/usr/bin/docker"
elif command -v docker >/dev/null 2>&1; then
    DOCKER_BIN="docker"
else
    echo -e "${RED}❌ Không tìm thấy Docker trên hệ thống! Vui lòng cài đặt Docker trước khi tiếp tục.${NC}"
    exit 1
fi

COMPOSE_FILES=(-f "$ROOT_DIR/docker-compose.yml")
if [ -f "$ROOT_DIR/deploy/docker-compose.polyglot-db.yml" ]; then
    COMPOSE_FILES+=(-f "$ROOT_DIR/deploy/docker-compose.polyglot-db.yml")
fi
if [ -f "$ROOT_DIR/deploy/docker-compose.polyglot-3-services.yml" ]; then
    COMPOSE_FILES+=(-f "$ROOT_DIR/deploy/docker-compose.polyglot-3-services.yml")
fi
if [ -f "$ROOT_DIR/deploy/docker-compose.polyglot-3-next.yml" ]; then
    COMPOSE_FILES+=(-f "$ROOT_DIR/deploy/docker-compose.polyglot-3-next.yml")
fi

dc() {
    "$DOCKER_BIN" compose "${COMPOSE_FILES[@]}" "$@"
}

# Danh sách đồng bộ toàn bộ dịch vụ Backend & Hạ tầng (Java + Python + Go + Rust + C# + TS + Ruby + PHP + Elixir + Kotlin)
CORE_JAVA_SERVICES="api-gateway identity-service wallet-service payment-service ledger-service notification-service"
JAVA_BE_SERVICES="$CORE_JAVA_SERVICES ekyc-service"
NON_JAVA_BE_SERVICES="ai-inference-service chatbot-service risk-limit-service card-auth-switch card-service reconciliation-service lending-service fx-remittance-service aml-compliance-service lifestyle-vas-service realtime-chat-presence-service crypto-signing-otp-service savings-wealth-service"
ALL_BE_SERVICES="$JAVA_BE_SERVICES $NON_JAVA_BE_SERVICES"
CORE_INFRA_SERVICES="postgres-identity postgres-wallet postgres-payment postgres-ledger postgres-notification redis rabbitmq kafka"
INFRA_SERVICES="$CORE_INFRA_SERVICES postgres-chatbot postgres-ekyc postgres-polyglot cockroachdb mongodb-aml mariadb-lifestyle minio"

run_mvn() {
    if command -v mvn >/dev/null 2>&1; then
        mvn -f "$ROOT_DIR/pom.xml" "$@"
    else
        echo -e "  ${YELLOW}ℹ️ Không tìm thấy mvn cục bộ, dùng Maven container...${NC}"
        "$DOCKER_BIN" run --rm -v "$HOME/.m2:/root/.m2" -v "$ROOT_DIR:/app" -w /app maven:3.9.11-eclipse-temurin-25 mvn -f /app/pom.xml "$@"
    fi
}

# In Banner thương hiệu
print_banner() {
    clear 2>/dev/null || true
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

# 1. Khởi động Hạ tầng Docker
start_infra() {
    local mode="${1:-all}"
    local infra_targets="$INFRA_SERVICES"
    if [ "$mode" == "--core" ]; then
        infra_targets="$CORE_INFRA_SERVICES"
    elif [ "$mode" == "--no-ai" ]; then
        infra_targets="postgres-identity postgres-wallet postgres-payment postgres-ledger postgres-notification postgres-ekyc postgres-polyglot cockroachdb mongodb-aml mariadb-lifestyle redis rabbitmq kafka minio"
    fi
    echo -e "\n${BLUE}🐳 [1/4] KHỞI ĐỘNG CỤM HẠ TẦNG DOCKER (${mode})...${NC}"
    dc up -d $infra_targets
    echo -e "  ${GREEN}✓ Đang chờ PostgreSQL, Redis, RabbitMQ và Kafka sẵn sàng...${NC}"

    local max_wait=30
    local count=0
    until "$DOCKER_BIN" exec ewallet-postgres-identity pg_isready -U identity_db_user -d ewallet_identity_db >/dev/null 2>&1 || [ $count -ge $max_wait ]; do
        sleep 1
        count=$((count + 1))
        echo -ne "  • Chờ PostgreSQL cụm Identity... ($count/${max_wait}s)\r"
    done
    echo ""

    # Kiểm tra nhanh các DB còn lại
    local dbs=(
        "wallet:wallet_db_user:ewallet_wallet_db"
        "payment:payment_db_user:ewallet_payment_db"
        "ledger:ledger_app_user:ewallet_ledger_db"
        "notification:notification_db_user:ewallet_notification_db"
        "chatbot:chatbot_db_user:ewallet_chatbot_db"
        "ekyc:ekyc_db_user:ewallet_ekyc_db"
        "polyglot:postgres:postgres"
    )
    for db_info in "${dbs[@]}"; do
        IFS=":" read -r svc user db <<< "$db_info"
        if "$DOCKER_BIN" exec "ewallet-postgres-$svc" pg_isready -U "$user" -d "$db" >/dev/null 2>&1; then
            echo -e "  ${GREEN}✓ PostgreSQL $svc ($db): Sẵn sàng!${NC}"
        else
            echo -e "  ${YELLOW}⚠️  PostgreSQL $svc đang khởi động...${NC}"
        fi
    done

    if [ -f "$ROOT_DIR/scripts/init-polyglot-next-databases.sql" ]; then
        "$DOCKER_BIN" exec -i ewallet-postgres-polyglot psql -U postgres -d postgres < "$ROOT_DIR/scripts/init-polyglot-next-databases.sql" >/dev/null 2>&1 || true
    fi

    echo -e "  ${GREEN}✓ Cụm 8 Postgres DBs, MinIO (9000/9001), Kafka (29092), Redis (6379), RabbitMQ (5672) ĐÃ SẴN SÀNG!${NC}"
}

# 2. Khởi động Backend Microservices & AI Services
start_be() {
    local mode="${1:-all}"
    start_infra "$mode"

    local target_java="$JAVA_BE_SERVICES"
    local target_all="$ALL_BE_SERVICES"
    local extra_flags=()

    if [ "$mode" == "--core" ]; then
        target_java="$CORE_JAVA_SERVICES"
        target_all="$CORE_JAVA_SERVICES"
        extra_flags=(--no-deps)
        echo -e "\n${BLUE}⚙️ [2/4] KHỞI ĐỘNG CỤM CORE BACKEND (--core: 6 services lõi tiết kiệm RAM)...${NC}"
    elif [ "$mode" == "--no-ai" ]; then
        target_all="${ALL_BE_SERVICES//ai-inference-service /}"
        target_all="${target_all//chatbot-service /}"
        extra_flags=(--no-deps)
        echo -e "\n${BLUE}⚙️ [2/4] KHỞI ĐỘNG BACKEND (--no-ai: tắt Chatbot & AI Inference)...${NC}"
    else
        echo -e "\n${BLUE}⚙️ [2/4] KHỞI ĐỘNG CỤM BACKEND MICROSERVICES & AI SERVICES (14+ DỊCH VỤ)...${NC}"
    fi

    # Kiểm tra file JAR của các dịch vụ Java mục tiêu
    local -a missing_java_modules=()
    local svc
    for svc in $target_java; do
        if ! ls "$ROOT_DIR/backend/services/$svc"/target/*.jar >/dev/null 2>&1; then
            missing_java_modules+=("backend/services/$svc")
        fi
    done
    if [ ${#missing_java_modules[@]} -gt 0 ]; then
        local module_list
        module_list=$(IFS=,; echo "${missing_java_modules[*]}")
        echo -e "  ${YELLOW}⚠️ Thiếu file .jar cho: ${missing_java_modules[*]}. Đang tự động build Maven...${NC}"
        run_mvn -DskipTests -pl "$module_list" -am package
    fi

    echo -e "  • Khởi chạy Microservices Containers:"
    dc up -d "${extra_flags[@]}" $target_all

    if [ -n "${CODESPACE_NAME:-}" ] && command -v gh &>/dev/null; then
        gh codespace ports visibility 8080:public 5173:public 8091:public -c "$CODESPACE_NAME" 2>/dev/null || true
    fi

    echo -e "  • Đang thẩm tra tính sẵn sàng của API Gateway (8080)..."
    local be_wait=0
    until curl -s http://localhost:8080/actuator/health >/dev/null 2>&1 || [ $be_wait -ge 30 ]; do
        sleep 1
        be_wait=$((be_wait + 1))
        echo -ne "  • Chờ API Gateway phản hồi... ($be_wait/30s)\r"
    done
    echo ""

    echo -e "  ${GREEN}✓ Toàn bộ 14 Backend Microservices & AI Services đã được kích hoạt!${NC}"
    echo -e "    - API Gateway Routing:     ${CYAN}http://localhost:8080${NC}"
    echo -e "    - Identity / Wallet / Pay: ${CYAN}:8081 / :8082 (gRPC :9090) / :8083${NC}"
    echo -e "    - Ledger / Notification:   ${CYAN}:8084 / :8085${NC}"
    echo -e "    - Risk / Card / Switch:    ${CYAN}:8086 / :8087 / :8093${NC}"
    echo -e "    - Recon / Lending (.NET):  ${CYAN}:8088 / :8089${NC}"
    echo -e "    - eKYC Orchestrator:       ${CYAN}http://localhost:8091${NC} (+ ai-inference nội bộ gRPC :50051)"
    echo -e "    - Chatbot GenAI Service:   ${CYAN}http://localhost:8000${NC} (RAG Financial Advisor)"
    echo -e "    - MinIO Console / Kafka UI:${CYAN}http://localhost:9001 / http://localhost:8090${NC}"
    echo -e "    - RabbitMQ UI:             ${CYAN}http://localhost:15672${NC} (wallet / wallet123)"
}

# 3. Khởi động Frontend React Portal
start_fe() {
    echo -e "\n${BLUE}🌐 [3/4] KHỞI ĐỘNG FRONTEND REACT TELLER PORTAL...${NC}"
    if [ -f "$FE_PID_FILE" ] && kill -0 "$(cat "$FE_PID_FILE")" 2>/dev/null && curl -s http://localhost:5173 >/dev/null 2>&1; then
        echo -e "  ${YELLOW}⚠️ Frontend đang chạy tại PID: $(cat "$FE_PID_FILE") (${CYAN}http://localhost:5173${NC})${NC}"
        return 0
    fi

    # Dọn tiến trình cũ bị treo hoặc chiếm cổng 5173
    if [ -f "$FE_PID_FILE" ]; then
        kill -9 "$(cat "$FE_PID_FILE")" 2>/dev/null || true
        rm -f "$FE_PID_FILE"
    fi
    pkill -9 -f "vite.*5173" 2>/dev/null || true
    fuser -k 5173/tcp 2>/dev/null || true

    cd "$FE_DIR"
    if [ ! -x "node_modules/.bin/vite" ]; then
        echo -e "  • Đang cài đặt dependencies cho Frontend (npm install)..."
        npm install < /dev/null
    fi
    echo -e "  • Đang khởi động Vite Dev Server..."
    setsid ./node_modules/.bin/vite --host 0.0.0.0 --port 5173 < /dev/null > "$FE_LOG_FILE" 2>&1 &
    local fe_pid=$!
    echo "$fe_pid" > "$FE_PID_FILE"
    cd "$ROOT_DIR"

    local wait_fe=0
    until curl -s http://localhost:5173 >/dev/null 2>&1 || [ $wait_fe -ge 12 ]; do
        sleep 1
        wait_fe=$((wait_fe + 1))
        echo -ne "  • Chờ Vite React khởi động... ($wait_fe/12s)\r"
    done
    echo ""

    if curl -s http://localhost:5173 >/dev/null 2>&1; then
        echo -e "  ${GREEN}✓ Cổng Quản lý Nạp tiền Quầy (React Vite) đã chạy thành công!${NC}"
        echo -e "  👉 TRUY CẬP NGAY: ${BOLD}${CYAN}http://localhost:5173${NC}"
    else
        echo -e "  ${RED}❌ Khởi động Frontend thất bại. Vui lòng kiểm tra log: $FE_LOG_FILE${NC}"
        tail -n 15 "$FE_LOG_FILE" 2>/dev/null || true
        return 1
    fi
}

# 4. Quản trị Mobile App (Flutter)
run_mobile() {
    local subcmd="${1:-menu}"
    shift 2>/dev/null || true

    print_banner
    echo -e "${BLUE}${BOLD}[MOBILE] Sen Hồng Bank Flutter E-Wallet Client${NC}"
    echo -e "Thư mục: ${CYAN}$ROOT_DIR/mobile${NC}\n"

    if ! command -v flutter &>/dev/null; then
        echo -e "  ${YELLOW}⚠️  Flutter SDK chưa được cài đặt trong PATH hệ thống.${NC}"
        echo -e "  👉 Hướng dẫn khởi chạy cục bộ:"
        echo -e "     1. Cài đặt Flutter: https://docs.flutter.dev/get-started/install"
        echo -e "     2. cd $ROOT_DIR/mobile"
        echo -e "     3. flutter pub get"
        echo -e "     4. flutter run"
        return 0
    fi

    echo -e "  ${GREEN}✓ Tìm thấy Flutter SDK: $(flutter --version | head -n 1)${NC}"

    case "$subcmd" in
        run)
            cd "$ROOT_DIR/mobile"
            flutter pub get
            flutter run "$@"
            cd "$ROOT_DIR"
            ;;
        test)
            echo -e "  ${PURPLE}🧪 Đang chạy toàn bộ Widget & Logic Tests trên Mobile...${NC}"
            cd "$ROOT_DIR/mobile"
            flutter test "$@"
            cd "$ROOT_DIR"
            ;;
        build|build-apk)
            echo -e "  ${BLUE}📦 Đang đóng gói Release APK (Arm64/V7a)...${NC}"
            cd "$ROOT_DIR/mobile"
            flutter build apk --release "$@"
            echo -e "  ${GREEN}✓ File APK thành phẩm nằm tại: mobile/build/app/outputs/flutter-apk/app-release.apk${NC}"
            cd "$ROOT_DIR"
            ;;
        clean)
            echo -e "  🧹 Đang dọn dẹp cache build của Flutter Mobile..."
            cd "$ROOT_DIR/mobile"
            flutter clean
            flutter pub get
            cd "$ROOT_DIR"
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
                1) cd "$ROOT_DIR/mobile" && flutter pub get && flutter run ;;
                2) cd "$ROOT_DIR/mobile" && flutter test ;;
                3) cd "$ROOT_DIR/mobile" && flutter build apk --release ;;
                4) flutter devices ;;
                5) cd "$ROOT_DIR/mobile" && flutter clean && flutter pub get ;;
                0) return 0 ;;
                *) echo -e "${RED}Lựa chọn không hợp lệ!${NC}" ;;
            esac
            cd "$ROOT_DIR"
            ;;
    esac
}

# 5. Tự động đồng bộ Endpoint của GitHub Codespaces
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

    if command -v gh &>/dev/null; then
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
    echo -e "  • Link eKYC AI Server (8900):     ${BOLD}${CYAN}${ekyc_url}${NC}"
}

# 6. Quản trị Ngrok Public Tunnel (Mobile Real Device & Public Gateway)
is_ngrok_active() {
    if systemctl --user is-active ngrok >/dev/null 2>&1; then
        return 0
    fi
    if curl -s http://127.0.0.1:4040/api/tunnels >/dev/null 2>&1; then
        return 0
    fi
    if pgrep -x ngrok >/dev/null 2>&1; then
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
        echo -e "  ${YELLOW}⚠️ Không tìm thấy binary ngrok tại: $NGROK_BIN${NC}"
        echo -e "  👉 Đang bỏ qua khởi động Ngrok. Cài đặt ngrok hoặc tải về ~/.local/bin/ngrok để kích hoạt."
        return 0
    fi

    echo -e "  • Đang khởi chạy Ngrok Tunnel (chuyển tiếp tới http://localhost:8080)..."
    if command -v systemd-run >/dev/null 2>&1; then
        systemd-run --user --unit=ngrok "$NGROK_BIN" start --all >/dev/null 2>&1 || \
            nohup "$NGROK_BIN" start --all > "$NGROK_LOG_FILE" 2>&1 &
    else
        nohup "$NGROK_BIN" start --all > "$NGROK_LOG_FILE" 2>&1 &
    fi

    local wait_n=0
    until curl -s http://127.0.0.1:4040/api/tunnels >/dev/null 2>&1 || [ $wait_n -ge 8 ]; do
        sleep 1
        wait_n=$((wait_n + 1))
        echo -ne "  • Chờ Ngrok Tunnel sẵn sàng... ($wait_n/8s)\r"
    done
    echo ""

    if curl -s http://127.0.0.1:4040/api/tunnels >/dev/null 2>&1; then
        echo -e "  ${GREEN}✓ Ngrok Public Tunnel đã sẵn sàng 100%!${NC}"
        echo -e "  🌐 Gateway Public:    ${BOLD}${CYAN}https://${NGROK_DOMAIN}${NC}"
        echo -e "  📡 WebSocket Public:  ${BOLD}${CYAN}wss://${NGROK_DOMAIN}/ws-native${NC}"
        echo -e "  📊 Local Dashboard:   ${CYAN}http://127.0.0.1:4040${NC}"
    else
        echo -e "  ${YELLOW}⚠️ Ngrok đang khởi động ngầm. Kiểm tra log với: journalctl --user -u ngrok -f${NC}"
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
        local res
        res=$(curl -s -o /dev/null -w "%{http_code} %{time_total}" -m 6 -H "ngrok-skip-browser-warning: true" "https://$NGROK_DOMAIN/actuator/health" 2>/dev/null) || res="000 0.0"
        local code
        local lat
        code=$(echo "$res" | LC_ALL=C awk '{print $1}')
        lat=$(echo "$res" | LC_ALL=C awk '{printf "%.1f ms", $2 * 1000}')
        if [[ "$code" =~ ^(200|204|302|401)$ ]]; then
            echo -e "${GREEN}🟢 SẴN SÀNG (${lat}, HTTP ${code})${NC}"
        else
            echo -e "${RED}🔴 KHÔNG PHẢN HỒI (HTTP ${code})${NC} (Lưu ý: API Gateway cần chạy trên port 8080)"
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
        start)
            start_ngrok
            ;;
        stop)
            stop_ngrok
            ;;
        status)
            status_ngrok
            ;;
        restart)
            restart_ngrok
            ;;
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

# 7. Khởi động Tất cả (All-in-one)
start_all() {
    print_banner
    echo -e "${GREEN}${BOLD}🚀 ĐANG KHỞI ĐỘNG TOÀN BỘ HỆ THỐNG CORE BANKING (INFRA + BE + AI + FE + NGROK)...${NC}\n"
    start_infra
    start_be
    start_fe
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
        echo -e "   • eKYC Service (Java :8091):  ${BOLD}${CYAN}http://localhost:8091${NC}"
        echo -e "   • Lending / Recon (.NET 9):   ${BOLD}${CYAN}http://localhost:8089 / :8088${NC}"
        echo -e "   • Risk / Card / Switch:       ${BOLD}${CYAN}http://localhost:8086 / :8087 / :8093${NC}"
        echo -e "   • Chatbot AI Assistant:       ${BOLD}${CYAN}http://localhost:8000${NC}"
        echo -e "   • MinIO / Kafka UI:           ${BOLD}${CYAN}http://localhost:9001 / :8090${NC}"
        echo -e "   • RabbitMQ Admin UI:          ${BOLD}${CYAN}http://localhost:15672${NC}"
        echo -e "   • Ngrok Web Inspector:        ${BOLD}${CYAN}http://127.0.0.1:4040${NC}"
    fi
    echo -e "${GREEN}${BOLD}================================================================================${NC}"
}

# 8. Dừng hệ thống an toàn
stop_all() {
    echo -e "\n${YELLOW}🛑 ĐANG DỪNG CÁC TIẾN TRÌNH HỆ THỐNG...${NC}"

    # Dừng Ngrok Tunnel nếu có
    if is_ngrok_active; then
        echo -e "  • Đang dừng Ngrok Public Tunnel..."
        stop_ngrok >/dev/null 2>&1 || true
        echo -e "  ${GREEN}✓ Đã dừng Ngrok Tunnel.${NC}"
    fi

    # Dừng Frontend
    if [ -f "$FE_PID_FILE" ]; then
        local pid
        pid=$(cat "$FE_PID_FILE")
        if kill -0 "$pid" 2>/dev/null; then
            echo -e "  • Đang dừng Frontend React (PID: $pid)..."
            kill "$pid" 2>/dev/null || true
        fi
        rm -f "$FE_PID_FILE"
    fi
    pkill -9 -f "vite.*5173" 2>/dev/null || true
    fuser -k 5173/tcp 2>/dev/null || true
    echo -e "  ${GREEN}✓ Đã dừng Frontend React.${NC}"

    # Dừng Docker containers
    echo -e "  • Đang dừng toàn bộ Backend Microservices & Cụm Hạ Tầng Docker..."
    dc down --remove-orphans 2>/dev/null || true
    echo -e "  ${GREEN}✓ Đã dừng toàn bộ Backend & Cụm Hạ Tầng Docker an toàn.${NC}"
}

# 9. Kiểm tra Sức khỏe và Độ trễ toàn hệ thống
check_status() {
    echo -e "\n${BOLD}${CYAN}================================================================================${NC}"
    echo -e "${BOLD}${CYAN}🔍 BẢNG TRẠNG THÁI SỨC KHỎE TOÀN BỘ HỆ THỐNG (HEALTH & LATENCY AUDIT)${NC}"
    echo -e "${BOLD}${CYAN}================================================================================${NC}"

    printf "%-32s %-16s %-12s %s\n" "THÀNH PHẦN HỆ THỐNG" "CỔNG / GIAO THỨC" "TRẠNG THÁI" "ĐỘ TRỄ (PING)"
    echo "--------------------------------------------------------------------------------"

    # Helper đo HTTP
    check_http() {
        local name="$1"
        local url="$2"
        local port_desc="$3"
        local res
        res=$(curl -s -o /dev/null -w "%{http_code} %{time_total}" -m 5 "$url" 2>/dev/null) || res="000 0.0"
        local code
        local latency
        code=$(echo "$res" | LC_ALL=C awk '{print $1}')
        latency=$(echo "$res" | LC_ALL=C awk '{printf "%.1f ms", $2 * 1000}')

        if [[ "$code" =~ ^(200|204|302|401)$ ]]; then
            printf "%-32s %-16s ${GREEN}%-12s${NC} %s\n" "$name" "$port_desc" "🟢 ONLINE" "$latency"
        else
            printf "%-32s %-16s ${RED}%-12s${NC} %s\n" "$name" "$port_desc" "🔴 OFFLINE" "-"
        fi
    }

    # Microservices HTTP (14 Backend & AI Services + Portal + Hạ tầng Web)
    check_http "Frontend React Portal" "http://localhost:5173" "HTTP :5173"
    check_http "API Gateway (Route & Auth)" "http://localhost:8080/actuator/health" "HTTP :8080"
    check_http "Identity Service (KYC/Auth)" "http://localhost:8081/actuator/health" "HTTP :8081"
    check_http "Wallet Service (Core/gRPC)" "http://localhost:8082/actuator/health" "HTTP :8082/9090"
    check_http "Payment Service (Saga P2P)" "http://localhost:8083/actuator/health" "HTTP :8083"
    check_http "Ledger Service (Double-Entry)" "http://localhost:8084/actuator/health" "HTTP :8084"
    check_http "Notification (STOMP/Push)" "http://localhost:8085/actuator/health" "HTTP :8085"
    check_http "Risk & Limit Service (Go)" "http://localhost:8086/healthz" "HTTP :8086/9191"
    check_http "Card Service (Go/gRPC)" "http://localhost:8087/healthz" "HTTP :8087/9292"
    check_http "Reconciliation Service (C#)" "http://localhost:8088/healthz" "HTTP :8088"
    check_http "Lending Service (C#)" "http://localhost:8089/healthz" "HTTP :8089"
    check_http "eKYC Service (Java Orch)" "http://localhost:8091/actuator/health" "HTTP :8091"
    check_http "Card Auth Switch (Rust)" "http://localhost:8093/healthz" "HTTP :8093/9393"
    check_http "FX Remittance (TS/CRDB)" "http://localhost:8094/healthz" "HTTP :8094"
    check_http "AML Compliance (Ruby/Mongo)" "http://localhost:8095/healthz" "HTTP :8095"
    check_http "Lifestyle VAS (PHP/MariaDB)" "http://localhost:8096/healthz" "HTTP :8096"
    check_http "Realtime Chat (Elixir)" "http://localhost:8097/healthz" "HTTP :8097 (WS)"
    check_http "Crypto OTP/PKI (Rust/gRPC)" "http://localhost:8098/healthz" "HTTP :8098/9494"
    check_http "Savings Wealth (Kotlin)" "http://localhost:8099/healthz" "HTTP :8099"
    check_http "Chatbot AI Service (RAG)" "http://localhost:8000/health" "HTTP :8000"
    local ai_state
    ai_state=$("$DOCKER_BIN" inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' ewallet-ai-inference-service 2>/dev/null) || ai_state="offline"
    ai_state="${ai_state//$'\n'/}"
    [ -z "$ai_state" ] && ai_state="offline"
    if [ "$ai_state" = "healthy" ] || [ "$ai_state" = "running" ]; then
        printf "%-32s %-16s ${GREEN}%-12s${NC} %s\n" "AI Inference (ONNX Internal)" "gRPC :50051" "🟢 ONLINE" "$ai_state"
    else
        printf "%-32s %-16s ${RED}%-12s${NC} %s\n" "AI Inference (ONNX Internal)" "gRPC :50051" "🔴 OFFLINE" "$ai_state"
    fi
    check_http "MinIO Object Storage" "http://localhost:9000/minio/health/live" "HTTP :9000/9001"
    check_http "Kafka UI Management" "http://localhost:8090" "HTTP :8090"
    check_http "RabbitMQ Management UI" "http://localhost:15672" "HTTP :15672"

    # Ngrok Public & Local Tunnel
    check_http "Ngrok Local Inspector UI" "http://127.0.0.1:4040/api/tunnels" "HTTP :4040"
    if [ -n "$NGROK_DOMAIN" ]; then
        local ngrok_res
        ngrok_res=$(curl -s -o /dev/null -w "%{http_code} %{time_total}" -m 6 -H "ngrok-skip-browser-warning: true" "https://$NGROK_DOMAIN/actuator/health" 2>/dev/null) || ngrok_res="000 0.0"
        local ngrok_code
        local ngrok_latency
        ngrok_code=$(echo "$ngrok_res" | LC_ALL=C awk '{print $1}')
        ngrok_latency=$(echo "$ngrok_res" | LC_ALL=C awk '{printf "%.1f ms", $2 * 1000}')
        if [[ "$ngrok_code" =~ ^(200|204|302|401)$ ]]; then
            printf "%-32s %-16s ${GREEN}%-12s${NC} %s\n" "Ngrok Public Gateway (Mobile)" "HTTPS :443" "🟢 ONLINE" "$ngrok_latency"
        else
            printf "%-32s %-16s ${RED}%-12s${NC} %s\n" "Ngrok Public Gateway (Mobile)" "HTTPS :443" "🔴 OFFLINE" "-"
        fi
    fi

    # Kiểm tra CSDL Postgres (8 databases)
    echo "--------------------------------------------------------------------------------"
    local dbs=(
        "Postgres Identity DB:ewallet-postgres-identity:identity_db_user:ewallet_identity_db:5433"
        "Postgres Wallet DB:ewallet-postgres-wallet:wallet_db_user:ewallet_wallet_db:5434"
        "Postgres Payment DB:ewallet-postgres-payment:payment_db_user:ewallet_payment_db:5435"
        "Postgres Ledger DB:ewallet-postgres-ledger:ledger_app_user:ewallet_ledger_db:5436"
        "Postgres Notification DB:ewallet-postgres-notification:notification_db_user:ewallet_notification_db:5437"
        "Postgres Chatbot Vector DB:ewallet-postgres-chatbot:chatbot_db_user:ewallet_chatbot_db:5438"
        "Postgres Polyglot DB (4 DBs):ewallet-postgres-polyglot:postgres:postgres:5439"
        "Postgres eKYC DB:ewallet-postgres-ekyc:ekyc_db_user:ewallet_ekyc_db:5440"
    )
    for db_entry in "${dbs[@]}"; do
        IFS=":" read -r name container user db port <<< "$db_entry"
        if "$DOCKER_BIN" exec "$container" pg_isready -U "$user" -d "$db" >/dev/null 2>&1; then
            printf "%-32s %-16s ${GREEN}%-12s${NC} %s\n" "$name" "TCP :$port" "🟢 ONLINE" "pg_isready"
        else
            printf "%-32s %-16s ${RED}%-12s${NC} %s\n" "$name" "TCP :$port" "🔴 OFFLINE" "-"
        fi
    done

    # Redis & Kafka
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

# 9. Chạy Bộ Kiểm Thử E2E Đa Kịch Bản
run_test() {
    local scenario="${1:-menu}"
    shift 2>/dev/null || true

    case "$scenario" in
        08|multi|8)
            echo -e "\n${PURPLE}🧪 [KIỂM THỬ 8 KỊCH BẢN] DỮ LIỆU THẬT MULTI-SCENARIO...${NC}"
            "$ROOT_DIR/scripts/e2e/08-multi-scenario-real-test.sh"
            ;;
        ekyc|nfc)
            echo -e "\n${PURPLE}🧪 [KIỂM THỬ eKYC & NFC CHIP] TOÀN TRÌNH HYBRID CRYPTO & AI PIPELINE...${NC}"
            python3 "$ROOT_DIR/scripts/e2e/24-ekyc-ai-full-pipeline-test.py"
            ;;
        ekyc-deep|exceptions)
            echo -e "\n${PURPLE}🧪 [KIỂM THỬ NGOẠI LỆ eKYC] TOÀN DIỆN THẺ CCCD & CHIP NFC...${NC}"
            python3 "$ROOT_DIR/scripts/e2e/25-ekyc-comprehensive-real-data-exceptions-e2e.py"
            ;;
        chatbot|rag)
            echo -e "\n${PURPLE}🧪 [KIỂM THỬ CHATBOT RAG] TRỢ LÝ TÀI CHÍNH THÔNG MINH...${NC}"
            python3 "$ROOT_DIR/scripts/e2e/23-chatbot-deep-e2e-audit.py"
            ;;
        master|all)
            echo -e "\n${PURPLE}🧪 [MASTER SUITE] SIÊU KIỂM THỬ TOÀN DIỆN TOÀN BỘ HỆ SINH THÁI...${NC}"
            "$ROOT_DIR/scripts/e2e/19-master-full-ecosystem-test.sh"
            ;;
        suite|business)
            echo -e "\n${PURPLE}🧪 [NGHIỆP VỤ] BỘ KIỂM THỬ NGHIỆP VỤ TOÀN DIỆN...${NC}"
            "$ROOT_DIR/scripts/e2e/14-comprehensive-business-suite.sh"
            ;;
        risk)
            echo -e "\n${PURPLE}🧪 [RISK & LIMIT] KIỂM THỬ RISK ENGINE (GO)...${NC}"
            "$ROOT_DIR/scripts/e2e/27-risk-limit.sh"
            ;;
        card)
            echo -e "\n${PURPLE}🧪 [CARD SERVICE] KIỂM THỬ PHÁT HÀNH & SWITCH THẺ (GO + RUST)...${NC}"
            "$ROOT_DIR/scripts/e2e/28-card-service.sh"
            ;;
        recon)
            echo -e "\n${PURPLE}🧪 [RECONCILIATION] KIỂM THỬ ĐỐI SOÁT EOD (.NET)...${NC}"
            "$ROOT_DIR/scripts/e2e/29-reconciliation-eod.sh"
            ;;
        lending|loan)
            echo -e "\n${PURPLE}🧪 [LENDING SERVICE] KIỂM THỬ VÒNG ĐỜI KHOẢN VAY (.NET)...${NC}"
            "$ROOT_DIR/scripts/e2e/30-lending-lifecycle.sh"
            ;;
        polyglot)
            echo -e "\n${PURPLE}🧪 [POLYGLOT E2E] CHẠY ĐẦY ĐỦ BỘ KIỂM THỬ POLYGLOT (27..35)...${NC}"
            "$ROOT_DIR/scripts/e2e/27-risk-limit.sh"
            "$ROOT_DIR/scripts/e2e/28-card-service.sh"
            "$ROOT_DIR/scripts/e2e/29-reconciliation-eod.sh"
            "$ROOT_DIR/scripts/e2e/30-lending-lifecycle.sh"
            "$ROOT_DIR/scripts/e2e/32-polyglot-3-services.sh"
            "$ROOT_DIR/scripts/e2e/33-realtime-elixir-chat.sh"
            "$ROOT_DIR/scripts/e2e/34-crypto-rust-otp-signing.sh"
            "$ROOT_DIR/scripts/e2e/35-savings-kotlin-lifecycle.sh"
            ;;
        menu|*)
            echo -e "\n${PURPLE}${BOLD}🧪 CHỌN KỊCH BẢN KIỂM THỬ TỰ ĐỘNG (E2E TEST SUITES):${NC}"
            echo -e "  ${GREEN}1.${NC} 🎯 8 Kịch Bản Giao Dịch Dữ Liệu Thật Lõi (scripts/e2e/08-...)"
            echo -e "  ${GREEN}2.${NC} 🪪 eKYC AI & NFC Chip CCCD Toàn Trình (scripts/e2e/24-...)"
            echo -e "  ${GREEN}3.${NC} 🛡️  Kiểm Thử Ngoại Lệ eKYC, Bẻ Khóa Giả Mạo (scripts/e2e/25-...)"
            echo -e "  ${GREEN}4.${NC} 🤖 Chatbot GenAI RAG Cố Vấn Tài Chính (scripts/e2e/23-...)"
            echo -e "  ${GREEN}5.${NC} 👑 Master Ecosystem Full Test Suite (scripts/e2e/19-...)"
            echo -e "  ${GREEN}6.${NC} 💼 Bộ Nghiệp Vụ Toàn Diện (scripts/e2e/14-...)"
            echo -e "  ${GREEN}7.${NC} 🧩 Polyglot E2E: Risk / Card / Reconciliation / Lending (27..30)"
            echo -e "  ${YELLOW}0.${NC} ↩️  Quay lại menu chính"
            read -rp "👉 Chọn kịch bản kiểm thử [0-7]: " t_choice
            case "$t_choice" in
                1) "$ROOT_DIR/scripts/e2e/08-multi-scenario-real-test.sh" ;;
                2) python3 "$ROOT_DIR/scripts/e2e/24-ekyc-ai-full-pipeline-test.py" ;;
                3) python3 "$ROOT_DIR/scripts/e2e/25-ekyc-comprehensive-real-data-exceptions-e2e.py" ;;
                4) python3 "$ROOT_DIR/scripts/e2e/23-chatbot-deep-e2e-audit.py" ;;
                5) "$ROOT_DIR/scripts/e2e/19-master-full-ecosystem-test.sh" ;;
                6) "$ROOT_DIR/scripts/e2e/14-comprehensive-business-suite.sh" ;;
                7)
                    "$ROOT_DIR/scripts/e2e/27-risk-limit.sh"
                    "$ROOT_DIR/scripts/e2e/28-card-service.sh"
                    "$ROOT_DIR/scripts/e2e/29-reconciliation-eod.sh"
                    "$ROOT_DIR/scripts/e2e/30-lending-lifecycle.sh"
                    ;;
                0) return 0 ;;
                *) echo -e "${RED}Lựa chọn không hợp lệ!${NC}" ;;
            esac
            ;;
    esac
}

# 10. Tra cứu Bảng Đối Soát Sổ Cái Kép Trực Tiếp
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

# 11. Tra cứu Két Quỹ Chi Nhánh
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

# 12. Cấp mới Staff JWT Tokens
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
    fi
}

# 13. Biên dịch & Đóng gói hệ thống
build_all() {
    local target="${1:-all}"
    echo -e "\n${BLUE}📦 [BIÊN DỊCH & ĐÓNG GÓI] TARGET: $target...${NC}"
    case "$target" in
        be|backend|maven)
            echo -e "  • Đang chạy Maven Clean Install (toàn bộ microservices Java)..."
            run_mvn clean install -DskipTests
            echo -e "  ${GREEN}✓ Đã biên dịch xong toàn bộ Backend Java!${NC}"
            ;;
        docker)
            echo -e "  • Đang build lại Docker images..."
            dc build
            echo -e "  ${GREEN}✓ Đã build xong toàn bộ Docker images!${NC}"
            ;;
        all|*)
            echo -e "  • Bước 1: Build Maven..."
            run_mvn clean install -DskipTests
            echo -e "  • Bước 2: Build Docker images..."
            dc build
            echo -e "  ${GREEN}✓ Toàn bộ hệ thống Backend & Docker đã được đóng gói sẵn sàng!${NC}"
            ;;
    esac
}

# 14. Compile Java + build lại Docker image + tái tạo container (Rebuild & Redeploy)
# Lưu ý: Dockerfile các service Java chỉ COPY target/*.jar (không biên dịch), nên bắt buộc
# chạy Maven package trước, nếu không container chỉ đóng gói lại jar cũ.
declare -A REBUILD_PORT=(
    [api-gateway]=8080 [identity-service]=8081 [wallet-service]=8082
    [payment-service]=8083 [ledger-service]=8084 [notification-service]=8085
    [risk-limit-service]=8086 [card-service]=8087 [reconciliation-service]=8088
    [lending-service]=8089 [ekyc-service]=8091 [card-auth-switch]=8093
    [fx-remittance-service]=8094 [aml-compliance-service]=8095 [lifestyle-vas-service]=8096
    [realtime-chat-presence-service]=8097 [crypto-signing-otp-service]=8098 [savings-wealth-service]=8099
    [chatbot-service]=8000 [ai-inference-service]=internal
)
declare -A REBUILD_HEALTH=(
    [api-gateway]=/actuator/health [identity-service]=/actuator/health
    [wallet-service]=/actuator/health [payment-service]=/actuator/health
    [ledger-service]=/actuator/health [notification-service]=/actuator/health
    [ekyc-service]=/actuator/health
    [risk-limit-service]=/healthz [card-service]=/healthz
    [reconciliation-service]=/healthz [lending-service]=/healthz
    [card-auth-switch]=/healthz [fx-remittance-service]=/healthz
    [aml-compliance-service]=/healthz [lifestyle-vas-service]=/healthz
    [realtime-chat-presence-service]=/healthz [crypto-signing-otp-service]=/healthz
    [savings-wealth-service]=/healthz
    [chatbot-service]=/health [ai-inference-service]=internal
)

is_java_service() {
    [[ " $JAVA_BE_SERVICES " == *" $1 "* ]]
}

# Đối chiếu sha256 jar trên host với jar đang chạy trong container.
# Health check chỉ chứng minh service đã lên, không chứng minh container chạy code mới.
verify_deployed_jar() {
    local svc="$1"
    local jar_label="$2"
    local jar
    jar=$(ls "$ROOT_DIR/backend/services/$svc"/target/*.jar 2>/dev/null | head -n 1)
    if [ -z "$jar" ]; then
        echo -e "  ${YELLOW}⚠️  $svc: không tìm thấy jar trong target/ để đối chiếu${NC}"
        return 0
    fi
    local host_sha container_sha
    host_sha=$(sha256sum "$jar" | awk '{print $1}')
    container_sha=$("$DOCKER_BIN" exec "ewallet-$svc" sha256sum /app/app.jar 2>/dev/null | awk '{print $1}')
    if [ -n "$container_sha" ] && [ "$host_sha" == "$container_sha" ]; then
        echo -e "  ${GREEN}✓ $svc: container đang chạy đúng ${jar_label}${NC} ${GRAY}($(basename "$jar"), sha ${host_sha:0:12})${NC}"
    else
        echo -e "  ${RED}❌ $svc: container KHÔNG chạy đúng ${jar_label} (host=${host_sha:0:12} container=${container_sha:0:12})${NC}"
        return 1
    fi
    # Cảnh báo khi source mới hơn jar (thường do bỏ qua Maven) — container khi đó chạy code cũ.
    local newer_src
    newer_src=$(find "$ROOT_DIR/backend/services/$svc/src" -type f -newer "$jar" 2>/dev/null | head -n 1)
    if [ -n "$newer_src" ]; then
        echo -e "  ${YELLOW}⚠️  $svc: có source mới hơn jar (${newer_src##*/}) — jar có thể cũ, chạy lại không kèm --skip-maven${NC}"
        return 1
    fi
    return 0
}

rebuild_containers() {
    local max_wait=60
    local skip_maven=0
    local -a requested=()
    local arg
    for arg in "$@"; do
        case "$arg" in
            --skip-maven) skip_maven=1 ;;
            *) requested+=("$arg") ;;
        esac
    done
    local target="${requested[0]:-menu}"

    if [ -z "$target" ] || [ "$target" == "menu" ]; then
        print_banner
        echo -e "\n${BOLD}${CYAN}🔄 REBUILD & REDEPLOY CONTAINER VỚI CODE MỚI NHẤT (MAVEN PACKAGE + DOCKER UP --BUILD)${NC}"
        echo -e "  ${GRAY}Dùng khi vừa sửa code backend và cần container chạy bản mới.${NC}\n"
        local -a all_svcs=($ALL_BE_SERVICES)
        local i=1
        for svc in "${all_svcs[@]}"; do
            echo -e "  ${GREEN}${i}.${NC} $svc ${GRAY}(:${REBUILD_PORT[$svc]})${NC}"
            i=$((i + 1))
        done
        local all_idx=$i
        echo -e "  ${GREEN}${all_idx}.${NC} 📦 TẤT CẢ ${#all_svcs[@]} Backend & AI Services"
        echo -e "  ${GRAY}0.${NC} ↩️  Quay lại menu chính"
        read -rp "👉 Chọn service cần rebuild [0-${all_idx}]: " r_choice
        if [ "$r_choice" == "0" ]; then
            return 0
        elif [ "$r_choice" == "$all_idx" ]; then
            target="all"
        elif [[ "$r_choice" =~ ^[0-9]+$ ]] && [ "$r_choice" -ge 1 ] && [ "$r_choice" -le "${#all_svcs[@]}" ]; then
            target="${all_svcs[$((r_choice - 1))]}"
            requested=("$target")
        else
            echo -e "${RED}Lựa chọn không hợp lệ!${NC}"; return 1
        fi
    fi

    if [ "$target" == "all" ]; then
        requested=($ALL_BE_SERVICES)
    fi

    # Kiểm tra tên service hợp lệ trước khi build
    for svc in "${requested[@]}"; do
        if [ -z "${REBUILD_PORT[$svc]:-}" ]; then
            echo -e "${RED}❌ Service không hợp lệ: $svc${NC}"
            echo -e "${GRAY}Danh sách hợp lệ: $ALL_BE_SERVICES (hoặc 'all')${NC}"
            return 1
        fi
    done

    # [1/3] Biên dịch Java: Dockerfile chỉ COPY target/*.jar nên phải tạo jar mới trước.
    local -a java_targets=()
    local svc
    for svc in "${requested[@]}"; do
        if is_java_service "$svc"; then
            java_targets+=("$svc")
        fi
    done
    local jar_label="jar vừa build"
    if [ ${#java_targets[@]} -gt 0 ]; then
        if [ $skip_maven -eq 1 ]; then
            jar_label="jar có sẵn trong target/"
            echo -e "\n${YELLOW}⚙️  [1/3] --skip-maven: bỏ qua biên dịch, dùng ${jar_label}${NC}"
        else
            local -a modules=()
            for svc in "${java_targets[@]}"; do
                modules+=("backend/services/$svc")
            done
            local module_list
            module_list=$(IFS=,; echo "${modules[*]}")
            echo -e "\n${BLUE}⚙️  [1/3] MAVEN PACKAGE: ${java_targets[*]} (-am kéo theo common-library)${NC}"
            echo -e "  ${GRAY}(Maven chạy im lặng, chỉ in khi có lỗi — có thể mất vài phút)${NC}"
            if ! run_mvn -q -DskipTests -pl "$module_list" -am package; then
                echo -e "  ${RED}❌ Biên dịch Java thất bại! Sửa lỗi build rồi chạy lại.${NC}"
                return 1
            fi
            echo -e "  ${GREEN}✓ Đã biên dịch xong: ${java_targets[*]}${NC}"
        fi
    fi

    echo -e "\n${BLUE}🐳 [2/3] BUILD IMAGE & TÁI TẠO CONTAINER: ${requested[*]} ...${NC}"
    echo -e "  ${GRAY}(Build có thể mất vài phút lần đầu hoặc khi dependency thay đổi)${NC}"
    if ! dc up -d --build "${requested[@]}"; then
        echo -e "  ${RED}❌ Rebuild thất bại! Kiểm tra lỗi build phía trên.${NC}"
        return 1
    fi
    echo -e "  ${GREEN}✓ Đã build image và tái tạo container: ${requested[*]}${NC}"
    echo -e "\n${BLUE}🩺 [3/3] KIỂM TRA SỨC KHỎE & ĐỐI CHIẾU JAR:${NC}"

    # Chờ từng service trả lời health endpoint sau khi tái tạo
    local failed=0
    local svc
    for svc in "${requested[@]}"; do
        local port="${REBUILD_PORT[$svc]}"
        local path="${REBUILD_HEALTH[$svc]}"
        local svc_ok=0
        local wait_s=0
        if [ "$port" = "internal" ]; then
            local c_status="starting"
            until [ "$c_status" = "healthy" ] || [ $wait_s -ge $max_wait ]; do
                c_status=$("$DOCKER_BIN" inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' "ewallet-$svc" 2>/dev/null) || c_status="starting"
                c_status="${c_status//$'\n'/}"
                [ -z "$c_status" ] && c_status="starting"
                [ "$c_status" = "healthy" ] && break
                sleep 1
                wait_s=$((wait_s + 1))
                echo -ne "  • Chờ $svc healthy (nội bộ)... ($wait_s/${max_wait}s)\r"
            done
            echo ""
            if [ "$c_status" = "healthy" ] || [ "$c_status" = "running" ]; then
                echo -e "  ${GREEN}✓ $svc ONLINE ($c_status)${NC}"
                svc_ok=1
            else
                echo -e "  ${RED}❌ $svc chưa sẵn sàng sau ${max_wait}s ($c_status) — kiểm tra: ./run.sh logs $svc${NC}"
                failed=1
            fi
        else
            until curl -s -m 3 "http://localhost:$port$path" >/dev/null 2>&1 || [ $wait_s -ge $max_wait ]; do
                sleep 1
                wait_s=$((wait_s + 1))
                echo -ne "  • Chờ $svc sẵn sàng (:${port}${path})... ($wait_s/${max_wait}s)\r"
            done
            echo ""
            if curl -s -m 3 "http://localhost:$port$path" >/dev/null 2>&1; then
                echo -e "  ${GREEN}✓ $svc ONLINE tại http://localhost:$port${NC}"
                svc_ok=1
            else
                echo -e "  ${RED}❌ $svc chưa phản hồi sau ${max_wait}s — kiểm tra: ./run.sh logs $svc${NC}"
                failed=1
            fi
        fi
        if is_java_service "$svc" && [ $svc_ok -eq 1 ]; then
            verify_deployed_jar "$svc" "$jar_label" || failed=1
        fi
    done

    if [ $failed -eq 0 ]; then
        echo -e "\n${GREEN}${BOLD}🎉 REBUILD HOÀN TẤT! Toàn bộ container chọn đã lên và chạy đúng bản vừa build.${NC}"
    else
        echo -e "\n${YELLOW}⚠️ Rebuild xong nhưng có service chưa sẵn sàng hoặc chưa chạy đúng jar, xem log phía trên.${NC}"
    fi
    return $failed
}

# 15. Xem Logs Dịch Vụ
view_logs() {
    local target="${1:-fe}"
    if [ "$target" == "fe" ] || [ "$target" == "frontend" ]; then
        echo -e "\n${CYAN}📄 Đang mở logs Frontend React ($FE_LOG_FILE)... (Bấm Ctrl+C để thoát)${NC}"
        tail -f "$FE_LOG_FILE"
    elif [ "$target" == "ngrok" ] || [ "$target" == "tunnel" ]; then
        echo -e "\n${CYAN}📄 Đang mở logs Ngrok Tunnel... (Bấm Ctrl+C để thoát)${NC}"
        if journalctl --user -u ngrok -n 20 >/dev/null 2>&1; then
            journalctl --user -u ngrok -f
        elif [ -f "$NGROK_LOG_FILE" ]; then
            tail -f "$NGROK_LOG_FILE"
        else
            echo -e "${YELLOW}Chưa có log file cho Ngrok. Kiểm tra trạng thái bằng: ./run.sh ngrok status${NC}"
        fi
    else
        echo -e "\n${CYAN}📄 Đang mở logs Docker service: $target... (Bấm Ctrl+C để thoát)${NC}"
        dc logs -f "$target"
    fi
}

# 16. Menu CLI Tương Tác (Đã dọn dẹp và chuẩn hóa)
interactive_menu() {
    while true; do
        print_banner
        echo -e "  ${BOLD}VUI LÒNG CHỌN MỘT THAO TÁC:${NC}"
        echo -e "  ${GREEN}1.${NC} 🚀 ${BOLD}Khởi Động Toàn Bộ Hệ Thống${NC} (Infra + BE + AI + FE + Ngrok)"
        echo -e "  ${GREEN}2.${NC} ⚙️  ${BOLD}Khởi Động Backend Microservices & AI${NC} (14 Dịch vụ + Gateway)"
        echo -e "  ${GREEN}3.${NC} 🌐 ${BOLD}Khởi Động Frontend React Portal${NC} (Vite: http://localhost:5173)"
        echo -e "  ${GREEN}4.${NC} 🐳 ${BOLD}Khởi Động Cụm Hạ Tầng Docker${NC} (8 DBs, MinIO, Kafka, Redis, RabbitMQ)"
        echo -e "  ${GREEN}5.${NC} 📱 ${BOLD}Quản Trị Mobile App E-Wallet${NC} (Flutter: Run / Test / APK)"
        echo -e "  ${GREEN}6.${NC} 🌐 ${BOLD}Quản Trị Ngrok Public Tunnel${NC} (Mobile Real Device / Gateway)"
        echo -e "  ${GREEN}7.${NC} 🔍 ${BOLD}Kiểm Tra Sức Khỏe & Độ Trễ Toàn Diện${NC} (Ports & Health Audit)"
        echo -e "  ${GREEN}8.${NC} 🧪 ${BOLD}Chạy Bộ Kiểm Thử Tự Động E2E${NC} (8 Kịch bản, eKYC AI, Chatbot)"
        echo -e "  ${GREEN}9.${NC} 📊 ${BOLD}Xem Bảng Đối Soát Sổ Cái Kép Trực Tiếp${NC} (Delta = 0.00 VND)"
        echo -e "  ${GREEN}10.${NC} 💰 ${BOLD}Xem Tồn Quỹ Két Quầy Chi Nhánh & Hạn Mức 500M${NC}"
        echo -e "  ${GREEN}11.${NC} 🔑 ${BOLD}Cấp Mới JWT Tokens Cán Bộ Quầy${NC} (Teller 1, Teller 2, Manager 1)"
        echo -e "  ${GREEN}12.${NC} 📦 ${BOLD}Biên Dịch & Đóng Gói Hệ Thống${NC} (Maven / Docker Build)"
        echo -e "  ${BLUE}13.${NC} 📄 ${BOLD}Xem Logs Dịch Vụ${NC} (Frontend React / Docker / Ngrok)"
        echo -e "  ${YELLOW}14.${NC} 🔄 ${BOLD}Khởi Động Lại Hệ Thống${NC} (Restart Toàn Diện)"
        echo -e "  ${RED}15.${NC} 🛑 ${BOLD}Dừng Toàn Bộ Hệ Thống${NC} (Tắt FE, BE, Ngrok & Cleanup)"
        echo -e "  ${CYAN}16.${NC} 🩹 ${BOLD}Rebuild Container Với Code Mới${NC} (Compile Java + build image + tái tạo container)"
        echo -e "  ${GRAY}0.${NC}  🚪 ${BOLD}Thoát Menu${NC}"
        echo -e " ----------------------------------------------------------------------------------------"
        read -rp "👉 Nhập lựa chọn của bạn [0-16]: " choice

        case "$choice" in
            1) start_all; read -rp "Ấn Enter để tiếp tục..." ;;
            2) start_be; read -rp "Ấn Enter để tiếp tục..." ;;
            3) start_fe; read -rp "Ấn Enter để tiếp tục..." ;;
            4) start_infra; read -rp "Ấn Enter để tiếp tục..." ;;
            5) run_mobile; read -rp "Ấn Enter để tiếp tục..." ;;
            6) manage_ngrok; read -rp "Ấn Enter để tiếp tục..." ;;
            7) check_status; read -rp "Ấn Enter để tiếp tục..." ;;
            8) run_test; read -rp "Ấn Enter để tiếp tục..." ;;
            9) check_ledger; read -rp "Ấn Enter để tiếp tục..." ;;
            10) check_vault; read -rp "Ấn Enter để tiếp tục..." ;;
            11) generate_tokens; read -rp "Ấn Enter để tiếp tục..." ;;
            12) build_all; read -rp "Ấn Enter để tiếp tục..." ;;
            13)
                echo -e "Chọn logs: 1) Frontend  2) Gateway  3) eKYC-Service  4) AI-Inference  5) Chatbot  6) Payment  7) Wallet  8) Lending  9) Card  10) Risk  11) Recon  12) Ngrok"
                read -rp "Nhập [1-12] hoặc tên container: " log_choice
                case "$log_choice" in
                    1) view_logs fe ;;
                    2) view_logs api-gateway ;;
                    3) view_logs ekyc-service ;;
                    4) view_logs ai-inference-service ;;
                    5) view_logs chatbot-service ;;
                    6) view_logs payment-service ;;
                    7) view_logs wallet-service ;;
                    8) view_logs lending-service ;;
                    9) view_logs card-service ;;
                    10) view_logs risk-limit-service ;;
                    11) view_logs reconciliation-service ;;
                    12) view_logs ngrok ;;
                    *) view_logs "$log_choice" ;;
                esac
                ;;
            14)
                stop_all
                start_all
                read -rp "Ấn Enter để tiếp tục..."
                ;;
            15) stop_all; read -rp "Ấn Enter để tiếp tục..." ;;
            16) rebuild_containers; read -rp "Ấn Enter để tiếp tục..." ;;
            0) echo -e "\n${GREEN}Tạm biệt! Chúc bạn làm việc hiệu quả.${NC}\n"; exit 0 ;;
            *) echo -e "${RED}Lựa chọn không hợp lệ! Vui lòng chọn từ 0 đến 16.${NC}"; sleep 1 ;;
        esac
    done
}

# Xử lý các CLI Subcommands
COMMAND="${1:-menu}"
case "$COMMAND" in
    start|all)
        start_all
        ;;
    sync-cloud|cloud)
        sync_codespace_endpoint
        ;;
    ngrok|tunnel)
        shift
        manage_ngrok "$@"
        ;;
    fe|frontend)
        start_fe
        ;;
    be|backend)
        shift
        start_be "${1:-all}"
        ;;
    monitoring|kafka-ui)
        echo -e "\n${BLUE}📊 Khởi động Kafka UI (profile monitoring) trên :8090...${NC}"
        dc --profile monitoring up -d kafka-ui
        echo -e "  ${GREEN}✓ Kafka UI sẵn sàng tại http://localhost:8090${NC}"
        ;;
    mobile)
        shift
        run_mobile "$@"
        ;;
    infra)
        shift
        start_infra "${1:-all}"
        ;;
    stop|down)
        stop_all
        ;;
    restart)
        stop_all
        start_all
        ;;
    test)
        shift
        run_test "$@"
        ;;
    ledger)
        check_ledger
        ;;
    vault)
        check_vault
        ;;
    tokens)
        generate_tokens
        ;;
    build|compile)
        shift
        build_all "$@"
        ;;
    rebuild|redeploy)
        shift
        rebuild_containers "$@"
        ;;
    status|health)
        check_status
        ;;
    logs)
        shift
        view_logs "${1:-fe}"
        ;;
    clean)
        echo -e "${YELLOW}🧹 Đang dọn dẹp log, pid và các file rác...${NC}"
        rm -f "$FE_PID_FILE" "$FE_LOG_FILE" "$NGROK_LOG_FILE"
        pkill -9 -f "vite.*5173" 2>/dev/null || true
        fuser -k 5173/tcp 2>/dev/null || true
        stop_ngrok >/dev/null 2>&1 || true
        echo -e "${GREEN}✓ Đã dọn sạch các file tạm thời!${NC}"
        ;;
    menu)
        interactive_menu
        ;;
    help|-h|--help)
        echo -e "${BOLD}CÁCH SỬ DỤNG BỘ ĐIỀU KHIỂN RUN.SH:${NC}"
        echo "  ./run.sh                  Mở Menu tương tác đồ họa CLI"
        echo "  ./run.sh all              Khởi động toàn bộ (Infra + BE + AI + FE + Ngrok)"
        echo "  ./run.sh fe               Khởi động Frontend React Portal (Port 5173)"
        echo "  ./run.sh be [--no-ai|--core] Khởi động Backend (tùy chọn --no-ai hoặc --core siêu nhẹ)"
        echo "  ./run.sh monitoring       Bật Kafka UI (:8090) khi cần giám sát"
        echo "  ./run.sh mobile [cmd]     Quản trị Mobile Flutter (run, test, build-apk, clean)"
        echo "  ./run.sh ngrok [cmd]      Quản trị Ngrok Tunnel (start, stop, status, restart)"
        echo "  ./run.sh infra            Khởi động cụm Docker (8 DBs, MinIO, Kafka, Redis, RabbitMQ)"
        echo "  ./run.sh test [scenario]  Chạy kiểm thử E2E (08, ekyc, chatbot, risk, card, recon, lending, polyglot, master)"
        echo "  ./run.sh status           Kiểm tra sức khỏe, độ trễ và trạng thái ports"
        echo "  ./run.sh build [target]   Biên dịch và đóng gói (maven, docker, all)"
        echo "  ./run.sh rebuild [svc...]  Compile Java + build image + tái tạo container với code mới"
        echo "                            (svc: api-gateway, lending-service, ekyc-service, ... 'all'; --skip-maven để bỏ qua Maven)"
        echo "  ./run.sh ledger           Xem bảng đối soát Sổ cái kép trực tiếp (Delta=0)"
        echo "  ./run.sh vault            Xem số dư tồn két quầy chi nhánh"
        echo "  ./run.sh tokens           Cấp mới JWT tokens cho Teller & Manager"
        echo "  ./run.sh logs [svc]       Xem logs (fe, ngrok, api-gateway, ekyc-service, lending-service, v.v.)"
        echo "  ./run.sh clean            Dọn dẹp pid, port và file log tạm thời"
        echo "  ./run.sh restart          Khởi động lại toàn bộ hệ thống"
        echo "  ./run.sh stop             Dừng toàn bộ hệ thống an toàn"
        ;;
    *)
        echo -e "${RED}Lệnh không hợp lệ: $COMMAND${NC}"
        echo "Gõ './run.sh help' để xem danh sách lệnh hỗ trợ."
        exit 1
        ;;
esac
