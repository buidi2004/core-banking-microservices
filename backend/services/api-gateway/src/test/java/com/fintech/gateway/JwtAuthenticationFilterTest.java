package com.fintech.gateway;

import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.cloud.gateway.filter.GatewayFilterChain;
import org.springframework.data.redis.core.ReactiveStringRedisTemplate;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.mock.http.server.reactive.MockServerHttpRequest;
import org.springframework.mock.web.server.MockServerWebExchange;
import org.springframework.web.server.ServerWebExchange;
import reactor.core.publisher.Mono;
import reactor.test.StepVerifier;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Date;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class JwtAuthenticationFilterTest {

    private static final String SECRET = "SuperSecretKeyForFintechWalletAppShouldBeAtLeast32BytesLong!";
    private SecretKey secretKey;

    @Mock
    private ReactiveStringRedisTemplate redisTemplate;

    @Mock
    private GatewayFilterChain filterChain;

    private JwtAuthenticationFilter filter;

    @BeforeEach
    void setUp() {
        secretKey = Keys.hmacShaKeyFor(SECRET.getBytes(StandardCharsets.UTF_8));
        filter = new JwtAuthenticationFilter(SECRET, redisTemplate);
    }

    private String createToken(String userId, String phone, String role, String kycTier, String type, long expirySeconds) {
        Instant now = Instant.now();
        return Jwts.builder()
                .id(UUID.randomUUID().toString())
                .subject(userId)
                .claim("phone", phone)
                .claim("role", role)
                .claim("kycTier", kycTier)
                .claim("type", type)
                .issuedAt(Date.from(now))
                .expiration(Date.from(now.plusSeconds(expirySeconds)))
                .signWith(secretKey)
                .compact();
    }

    @Test
    @DisplayName("1. Token hợp lệ: trích xuất claims và inject header X-User-Id, X-User-Phone, X-User-Role, X-User-Kyc-Tier")
    void shouldExtractAndInjectHeadersWhenTokenIsValid() {
        String userId = "user-uuid-12345";
        String phone = "0987654321";
        String role = "ROLE_USER";
        String kycTier = "VERIFIED";
        String token = createToken(userId, phone, role, kycTier, "ACCESS", 3600);

        MockServerHttpRequest request = MockServerHttpRequest
                .get("/api/v1/users/me")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                .build();
        MockServerWebExchange exchange = MockServerWebExchange.from(request);

        when(redisTemplate.hasKey(anyString())).thenReturn(Mono.just(false));
        when(filterChain.filter(any(ServerWebExchange.class))).thenReturn(Mono.empty());

        StepVerifier.create(filter.filter(exchange, filterChain))
                .verifyComplete();

        ArgumentCaptor<ServerWebExchange> captor = ArgumentCaptor.forClass(ServerWebExchange.class);
        verify(filterChain).filter(captor.capture());

        ServerWebExchange downstreamExchange = captor.getValue();
        HttpHeaders downstreamHeaders = downstreamExchange.getRequest().getHeaders();

        assertEquals(userId, downstreamHeaders.getFirst("X-User-Id"));
        assertEquals(phone, downstreamHeaders.getFirst("X-User-Phone"));
        assertEquals(kycTier, downstreamHeaders.getFirst("X-User-Kyc-Tier"));
        assertEquals(role, downstreamHeaders.getFirst("X-User-Role"));
        assertEquals(role, downstreamHeaders.getFirst("X-User-Roles"));
    }

    @Test
    @DisplayName("2. Gỡ bỏ (strip) header X-User-* giả mạo từ client để chống Spoofing")
    void shouldStripSpoofedHeadersFromClient() {
        String realUserId = "real-user-001";
        String token = createToken(realUserId, "0911222333", "ROLE_USER", "VERIFIED", "ACCESS", 3600);

        MockServerHttpRequest request = MockServerHttpRequest
                .get("/api/v1/users/profile")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                .header("X-User-Id", "attacker-impersonated-id")
                .header("X-User-Role", "ROLE_ADMIN")
                .header("X-User-Roles", "ROLE_SUPERADMIN")
                .build();
        MockServerWebExchange exchange = MockServerWebExchange.from(request);

        when(redisTemplate.hasKey(anyString())).thenReturn(Mono.just(false));
        when(filterChain.filter(any(ServerWebExchange.class))).thenReturn(Mono.empty());

        StepVerifier.create(filter.filter(exchange, filterChain))
                .verifyComplete();

        ArgumentCaptor<ServerWebExchange> captor = ArgumentCaptor.forClass(ServerWebExchange.class);
        verify(filterChain).filter(captor.capture());

        HttpHeaders downstreamHeaders = captor.getValue().getRequest().getHeaders();
        assertEquals(realUserId, downstreamHeaders.getFirst("X-User-Id"), "Header X-User-Id phải là user thực trong token");
        assertEquals("ROLE_USER", downstreamHeaders.getFirst("X-User-Role"), "Header X-User-Role giả mạo phải bị gỡ bỏ");
        assertEquals("ROLE_USER", downstreamHeaders.getFirst("X-User-Roles"), "Header X-User-Roles giả mạo phải bị gỡ bỏ");
    }

    @Test
    @DisplayName("3. Từ chối 401 khi không có Authorization header trên protected route")
    void shouldReturn401WhenMissingAuthorizationHeader() {
        MockServerHttpRequest request = MockServerHttpRequest
                .get("/api/v1/users/me")
                .build();
        MockServerWebExchange exchange = MockServerWebExchange.from(request);

        StepVerifier.create(filter.filter(exchange, filterChain))
                .verifyComplete();

        assertEquals(HttpStatus.UNAUTHORIZED, exchange.getResponse().getStatusCode());
        verify(filterChain, never()).filter(any());
    }

    @Test
    @DisplayName("4. Cho phép bypass trên các public path (/api/v1/auth/**, /actuator/health)")
    void shouldBypassPublicPathsWithoutToken() {
        MockServerHttpRequest request = MockServerHttpRequest
                .post("/api/v1/auth/login")
                .header("X-User-Id", "spoofed-user") // Thử gửi spoof header
                .build();
        MockServerWebExchange exchange = MockServerWebExchange.from(request);

        when(filterChain.filter(any(ServerWebExchange.class))).thenReturn(Mono.empty());

        StepVerifier.create(filter.filter(exchange, filterChain))
                .verifyComplete();

        ArgumentCaptor<ServerWebExchange> captor = ArgumentCaptor.forClass(ServerWebExchange.class);
        verify(filterChain).filter(captor.capture());

        // Header giả mạo vẫn bị xóa
        assertNull(captor.getValue().getRequest().getHeaders().getFirst("X-User-Id"));
    }

    @Test
    @DisplayName("5. Từ chối 401 khi token bị blacklist trong Redis (đã logout)")
    void shouldReturn401WhenTokenIsBlacklisted() {
        String token = createToken("user-logged-out", "0900000000", "ROLE_USER", "VERIFIED", "ACCESS", 3600);

        MockServerHttpRequest request = MockServerHttpRequest
                .get("/api/v1/users/me")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                .build();
        MockServerWebExchange exchange = MockServerWebExchange.from(request);

        // Redis báo token đang nằm trong blacklist
        when(redisTemplate.hasKey(anyString())).thenReturn(Mono.just(true));

        StepVerifier.create(filter.filter(exchange, filterChain))
                .verifyComplete();

        assertEquals(HttpStatus.UNAUTHORIZED, exchange.getResponse().getStatusCode());
        verify(filterChain, never()).filter(any());
    }

    @Test
    @DisplayName("6. Từ chối 401 khi token sai chữ ký HMAC")
    void shouldReturn401WhenSignatureIsInvalid() {
        SecretKey otherKey = Keys.hmacShaKeyFor("AnotherDifferentSecretKeyThatDoesNotMatch32Bytes!".getBytes(StandardCharsets.UTF_8));
        String tamperedToken = Jwts.builder()
                .subject("tampered-user")
                .claim("type", "ACCESS")
                .expiration(new Date(System.currentTimeMillis() + 3600000))
                .signWith(otherKey)
                .compact();

        MockServerHttpRequest request = MockServerHttpRequest
                .get("/api/v1/users/me")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + tamperedToken)
                .build();
        MockServerWebExchange exchange = MockServerWebExchange.from(request);

        StepVerifier.create(filter.filter(exchange, filterChain))
                .verifyComplete();

        assertEquals(HttpStatus.UNAUTHORIZED, exchange.getResponse().getStatusCode());
        verify(filterChain, never()).filter(any());
    }

    @Test
    @DisplayName("7. Từ chối 401 khi type token là REFRESH thay vì ACCESS")
    void shouldReturn401WhenTokenTypeIsNotAccess() {
        String refreshToken = createToken("user-refresh", "0912345678", "ROLE_USER", "VERIFIED", "REFRESH", 86400);

        MockServerHttpRequest request = MockServerHttpRequest
                .get("/api/v1/users/me")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + refreshToken)
                .build();
        MockServerWebExchange exchange = MockServerWebExchange.from(request);

        StepVerifier.create(filter.filter(exchange, filterChain))
                .verifyComplete();

        assertEquals(HttpStatus.UNAUTHORIZED, exchange.getResponse().getStatusCode());
        verify(filterChain, never()).filter(any());
    }

    @Test
    @DisplayName("8. Ignore spoofed branch header and inject X-User-Roles")
    void shouldIgnoreSpoofedBranchIdAndInjectUserRoles() {
        String userId = "teller-001";
        String token = createToken(userId, "0911222333", "ROLE_TELLER", "VERIFIED", "ACCESS", 3600);

        MockServerHttpRequest request = MockServerHttpRequest
                .get("/api/v1/cash/deposit")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                .header("X-Branch-Id", "BRANCH_HN_01")
                .build();
        MockServerWebExchange exchange = MockServerWebExchange.from(request);

        when(redisTemplate.hasKey(anyString())).thenReturn(Mono.just(false));
        when(filterChain.filter(any(ServerWebExchange.class))).thenReturn(Mono.empty());

        StepVerifier.create(filter.filter(exchange, filterChain))
                .verifyComplete();

        ArgumentCaptor<ServerWebExchange> captor = ArgumentCaptor.forClass(ServerWebExchange.class);
        verify(filterChain).filter(captor.capture());

        HttpHeaders downstreamHeaders = captor.getValue().getRequest().getHeaders();
        assertEquals(userId, downstreamHeaders.getFirst("X-User-Id"));
        assertEquals("ROLE_TELLER", downstreamHeaders.getFirst("X-User-Roles"));
        assertNull(downstreamHeaders.getFirst("X-Branch-Id"), "Branch chỉ được lấy từ claim JWT, không tin header client");
    }

    @Test
    @DisplayName("9. Bảo vệ eKYC AI endpoints: /health public, còn /session, /verify, /face-verify bắt buộc JWT")
    void shouldProtectEkycAiEndpointsExceptHealth() {
        MockServerHttpRequest healthReq = MockServerHttpRequest
                .get("/api/v1/ekyc/ai/health")
                .build();
        MockServerWebExchange healthEx = MockServerWebExchange.from(healthReq);
        when(filterChain.filter(any(ServerWebExchange.class))).thenReturn(Mono.empty());

        StepVerifier.create(filter.filter(healthEx, filterChain))
                .verifyComplete();
        verify(filterChain, times(1)).filter(any());

        for (String protectedPath : new String[]{
                "/api/v1/ekyc/ai/session",
                "/api/v1/ekyc/ai/verify",
                "/api/v1/ekyc/ai/face-verify"
        }) {
            MockServerHttpRequest req = MockServerHttpRequest.post(protectedPath).build();
            MockServerWebExchange ex = MockServerWebExchange.from(req);
            StepVerifier.create(filter.filter(ex, filterChain))
                    .verifyComplete();
            assertEquals(HttpStatus.UNAUTHORIZED, ex.getResponse().getStatusCode(),
                    "Endpoint " + protectedPath + " bắt buộc JWT");
        }
    }

    @Test
    @DisplayName("10. Chặn 403 truy cập từ ngoài vào endpoint nội bộ /api/v1/kyc/internal/** và /internal/v1/**")
    void shouldBlockExternalAccessToInternalKycEndpoints() {
        String token = createToken("attacker-001", "0901111222", "ROLE_USER", "UNVERIFIED", "ACCESS", 3600);
        for (String path : new String[]{
                "/api/v1/kyc/internal/auto-approve",
                "/api/v1/ekyc/internal/sync",
                "/internal/v1/infer/liveness"
        }) {
            MockServerHttpRequest request = MockServerHttpRequest
                    .post(path)
                    .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                    .build();
            MockServerWebExchange exchange = MockServerWebExchange.from(request);

            StepVerifier.create(filter.filter(exchange, filterChain))
                    .verifyComplete();

            assertEquals(HttpStatus.FORBIDDEN, exchange.getResponse().getStatusCode());
        }
        verify(filterChain, never()).filter(any());
    }

    @Test
    @DisplayName("11. Cho phép truy cập công khai /api/v1/notifications/public không cần JWT, nhưng vẫn chặn /api/v1/notifications cá nhân")
    void shouldAllowPublicNotificationsWithoutJwtButProtectPersonalNotifications() {
        MockServerHttpRequest publicReq = MockServerHttpRequest
                .get("/api/v1/notifications/public")
                .build();
        MockServerWebExchange publicEx = MockServerWebExchange.from(publicReq);
        when(filterChain.filter(any(ServerWebExchange.class))).thenReturn(Mono.empty());

        StepVerifier.create(filter.filter(publicEx, filterChain))
                .verifyComplete();
        verify(filterChain, times(1)).filter(any());

        for (String protectedPath : new String[]{
                "/api/v1/notifications",
                "/api/v1/notifications/unread-count",
                "/api/v1/notifications/settings"
        }) {
            MockServerHttpRequest req = MockServerHttpRequest.get(protectedPath).build();
            MockServerWebExchange ex = MockServerWebExchange.from(req);
            StepVerifier.create(filter.filter(ex, filterChain))
                    .verifyComplete();
            assertEquals(HttpStatus.UNAUTHORIZED, ex.getResponse().getStatusCode(),
                    "Endpoint " + protectedPath + " bắt buộc JWT");
        }
    }

    @Test
    @DisplayName("12. Chỉ cho phép GET /api/v1/promotions/media/{id} không cần JWT; mọi thao tác admin/POST vẫn bắt buộc JWT")
    void shouldAllowGetBannerMediaWithoutJwtButProtectAdminAndPost() {
        MockServerHttpRequest mediaGet = MockServerHttpRequest
                .get("/api/v1/promotions/media/11111111-1111-1111-1111-111111111111")
                .build();
        MockServerWebExchange mediaEx = MockServerWebExchange.from(mediaGet);
        when(filterChain.filter(any(ServerWebExchange.class))).thenReturn(Mono.empty());

        StepVerifier.create(filter.filter(mediaEx, filterChain))
                .verifyComplete();
        verify(filterChain, times(1)).filter(any());

        MockServerHttpRequest adminReq = MockServerHttpRequest
                .post("/api/v1/promotions/admin/campaigns")
                .build();
        MockServerWebExchange adminEx = MockServerWebExchange.from(adminReq);
        StepVerifier.create(filter.filter(adminEx, filterChain))
                .verifyComplete();
        assertEquals(HttpStatus.UNAUTHORIZED, adminEx.getResponse().getStatusCode());

        MockServerHttpRequest mediaPost = MockServerHttpRequest
                .post("/api/v1/promotions/media/11111111-1111-1111-1111-111111111111")
                .build();
        MockServerWebExchange mediaPostEx = MockServerWebExchange.from(mediaPost);
        StepVerifier.create(filter.filter(mediaPostEx, filterChain))
                .verifyComplete();
        assertEquals(HttpStatus.UNAUTHORIZED, mediaPostEx.getResponse().getStatusCode());
    }

    @Test
    @DisplayName("13. Chatbot: /health và /api/v1/chat cho phép khách, nhưng /api/v1/chat/admin/ingest bắt buộc JWT MANAGER/ADMIN")
    void shouldProtectChatbotAdminIngestWithManagerOrAdminRole() {
        when(filterChain.filter(any(ServerWebExchange.class))).thenReturn(Mono.empty());

        MockServerHttpRequest healthReq = MockServerHttpRequest.get("/api/v1/chat/health").build();
        MockServerWebExchange healthEx = MockServerWebExchange.from(healthReq);
        StepVerifier.create(filter.filter(healthEx, filterChain)).verifyComplete();

        MockServerHttpRequest guestChatReq = MockServerHttpRequest.post("/api/v1/chat").build();
        MockServerWebExchange guestChatEx = MockServerWebExchange.from(guestChatReq);
        StepVerifier.create(filter.filter(guestChatEx, filterChain)).verifyComplete();
        verify(filterChain, times(2)).filter(any());

        MockServerHttpRequest anonIngestReq = MockServerHttpRequest.post("/api/v1/chat/admin/ingest").build();
        MockServerWebExchange anonIngestEx = MockServerWebExchange.from(anonIngestReq);
        StepVerifier.create(filter.filter(anonIngestEx, filterChain)).verifyComplete();
        assertEquals(HttpStatus.UNAUTHORIZED, anonIngestEx.getResponse().getStatusCode());

        String tellerToken = createToken("teller-001", "0901000111", "ROLE_TELLER", "VERIFIED", "ACCESS", 3600);
        when(redisTemplate.hasKey(anyString())).thenReturn(Mono.just(false));
        MockServerHttpRequest tellerIngestReq = MockServerHttpRequest
                .post("/api/v1/chat/admin/ingest")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + tellerToken)
                .build();
        MockServerWebExchange tellerIngestEx = MockServerWebExchange.from(tellerIngestReq);
        StepVerifier.create(filter.filter(tellerIngestEx, filterChain)).verifyComplete();
        assertEquals(HttpStatus.FORBIDDEN, tellerIngestEx.getResponse().getStatusCode());

        String managerToken = createToken("manager-001", "0902000222", "ROLE_MANAGER", "VERIFIED", "ACCESS", 3600);
        MockServerHttpRequest managerIngestReq = MockServerHttpRequest
                .post("/api/v1/chat/admin/ingest?force=true")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + managerToken)
                .build();
        MockServerWebExchange managerIngestEx = MockServerWebExchange.from(managerIngestReq);
        StepVerifier.create(filter.filter(managerIngestEx, filterChain)).verifyComplete();
        verify(filterChain, times(3)).filter(any());
    }
}
