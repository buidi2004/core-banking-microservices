"""Quản lý phiên eKYC trên Redis — TTL ngắn, chống Replay Attack.

Mỗi lượt eKYC:
  1. POST /session  → sinh session_id (uuid4) + nonce dùng-một, TTL 15 phút
  2. POST /verify   → payload phải mang session_id + nonce khớp, nonce bị
                      tiêu ngay sau khi dùng (GETDEL) → không phát lại được
"""
from __future__ import annotations

import logging
import secrets
import threading
import time
import uuid
from dataclasses import dataclass

import redis

from ..config import ALLOW_INMEMORY_FALLBACK, REDIS_URL, SESSION_TTL_SECONDS

logger = logging.getLogger("ekyc.session")


class SessionError(Exception):
    """Phiên không hợp lệ / hết hạn / nonce sai."""


class SessionRateLimitError(SessionError):
    """Yêu cầu chờ ngắn giữa các lần thử; không khóa cứng tài khoản."""

    def __init__(self, retry_after: int) -> None:
        self.retry_after = max(1, int(retry_after))
        super().__init__(f"Thử lại sau {self.retry_after} giây")


@dataclass(frozen=True)
class EkycSession:
    session_id: str
    nonce: str
    user_id: str


class SessionStore:
    def __init__(self, redis_url: str = REDIS_URL, allow_inmemory_fallback: bool = ALLOW_INMEMORY_FALLBACK) -> None:
        self._allow_inmemory = allow_inmemory_fallback
        self._mem_lock = threading.Lock()
        self._mem_sessions: dict[str, dict] = {}
        self._mem_fails: dict[str, tuple[int, float]] = {}
        self._mem_backoff_until: dict[str, float] = {}
        try:
            self._r: redis.Redis | None = redis.Redis.from_url(
                redis_url, decode_responses=True, socket_connect_timeout=3, socket_timeout=3
            )
            self._r.ping()
        except redis.RedisError as exc:
            self._r = None
            if self._allow_inmemory:
                logger.warning("Redis không khả dụng (%s) — dùng in-memory fallback (CHỈ DÙNG DEV/TEST)", exc)
            else:
                logger.error("Redis không khả dụng (%s) — fail-closed cho mọi phiên eKYC", exc)

    @property
    def redis_backed(self) -> bool:
        return self._r is not None

    def _require_store(self) -> None:
        if self._r is None and not self._allow_inmemory:
            raise SessionError("Dịch vụ lưu phiên bảo mật (Redis) hiện không khả dụng")

    def _cleanup_mem_locked(self, now: float) -> None:
        expired_sessions = [k for k, v in self._mem_sessions.items() if v["expiresAt"] <= now]
        for k in expired_sessions:
            del self._mem_sessions[k]
        expired_fails = [k for k, (_, exp) in self._mem_fails.items() if exp <= now]
        for k in expired_fails:
            del self._mem_fails[k]
        expired_backoffs = [k for k, until in self._mem_backoff_until.items() if until <= now]
        for k in expired_backoffs:
            del self._mem_backoff_until[k]

    # ------------------------------------------------------------------
    def create(self, user_id: str) -> EkycSession:
        self._require_store()
        session_id = str(uuid.uuid4())
        nonce = secrets.token_urlsafe(16)
        if self._r is not None:
            key = self._key(session_id)
            self._r.hset(key, mapping={"userId": user_id, "nonce": nonce, "used": "0", "challenges": ""})
            self._r.expire(key, SESSION_TTL_SECONDS)
        else:
            now = time.time()
            with self._mem_lock:
                self._cleanup_mem_locked(now)
                self._mem_sessions[session_id] = {
                    "userId": user_id,
                    "nonce": nonce,
                    "used": False,
                    "challenges": "",
                    "expiresAt": now + SESSION_TTL_SECONDS,
                }
        return EkycSession(session_id=session_id, nonce=nonce, user_id=user_id)

    def validate_and_consume(self, session_id: str, nonce: str, expected_user_id: str | None = None) -> str:
        """Trả về userId nếu phiên hợp lệ; tiêu nonce nguyên tử (chống replay)."""
        user_id, _ = self.validate_and_consume_with_challenges(
            session_id, nonce, expected_user_id=expected_user_id
        )
        return user_id

    def validate_and_consume_with_challenges(
        self, session_id: str, nonce: str, expected_user_id: str | None = None
    ) -> tuple[str, list[str]]:
        """Trả về (userId, issued_challenges) nguyên tử; tiêu nonce chống replay."""
        self._require_store()
        if self._r is None:
            now = time.time()
            with self._mem_lock:
                self._cleanup_mem_locked(now)
                sess = self._mem_sessions.get(session_id)
                if not sess:
                    raise SessionError("Phiên hết hạn hoặc không tồn tại")
                if sess["used"]:
                    raise SessionError("Phiên đã sử dụng — từ chối phát lại (replay)")
                if sess["nonce"] != nonce:
                    raise SessionError("Nonce không khớp phiên")
                if expected_user_id and sess["userId"] != expected_user_id:
                    raise SessionError("Phiên eKYC không thuộc người dùng hiện tại")
                sess["used"] = True
                raw_ch = sess.get("challenges", "") or ""
                return sess["userId"], [c.strip() for c in raw_ch.split(",") if c.strip()]

        key = self._key(session_id)
        # Lua nguyên tố: kiểm tra tồn tại + used + nonce + userId binding, đọc challenges rồi đánh dấu used='1'
        script = """
        local used = redis.call('HGET', KEYS[1], 'used')
        if not used then return redis.error_reply('NOT_FOUND') end
        if used == '1' then return redis.error_reply('REPLAY') end
        local stored = redis.call('HGET', KEYS[1], 'nonce')
        if not stored or stored ~= ARGV[1] then return redis.error_reply('NONCE_MISMATCH') end
        local uid = redis.call('HGET', KEYS[1], 'userId') or ''
        if ARGV[2] ~= '' and uid ~= ARGV[2] then return redis.error_reply('USER_MISMATCH') end
        local ch = redis.call('HGET', KEYS[1], 'challenges') or ''
        redis.call('HSET', KEYS[1], 'used', '1')
        return {uid, ch}
        """
        try:
            res = self._r.eval(script, 1, key, nonce, expected_user_id or "")
        except redis.ResponseError as exc:
            msg = str(exc)
            if "REPLAY" in msg:
                raise SessionError("Phiên đã sử dụng — từ chối phát lại (replay)") from exc
            if "NONCE_MISMATCH" in msg:
                raise SessionError("Nonce không khớp phiên") from exc
            if "USER_MISMATCH" in msg:
                raise SessionError("Phiên eKYC không thuộc người dùng hiện tại") from exc
            raise SessionError("Phiên hết hạn hoặc không tồn tại") from exc
        uid = res[0] if isinstance(res, (list, tuple)) and len(res) > 0 else str(res or "")
        raw_ch = res[1] if isinstance(res, (list, tuple)) and len(res) > 1 else ""
        return str(uid), [c.strip() for c in str(raw_ch).split(",") if c.strip()]

    def issue_challenge(self, session_id: str, challenges: str) -> None:
        """Lưu chuỗi thử thách liveness (VD: 'blink,turn_right,smile') vào phiên."""
        self._require_store()
        if self._r is None:
            with self._mem_lock:
                sess = self._mem_sessions.get(session_id)
                if sess is not None:
                    sess["challenges"] = challenges
            return
        key = self._key(session_id)
        self._r.hset(key, mapping={"challenges": challenges})
        self._r.expire(key, SESSION_TTL_SECONDS)

    def get_challenges(self, session_id: str) -> list[str]:
        """Đọc danh sách thử thách đã phát hành cho phiên (nếu có)."""
        if self._r is None:
            with self._mem_lock:
                sess = self._mem_sessions.get(session_id)
                raw = (sess or {}).get("challenges", "")
        else:
            raw = self._r.hget(self._key(session_id), "challenges") or ""
        return [c.strip() for c in raw.split(",") if c.strip()]

    def check_rate_limit(self, user_id: str) -> None:
        """Áp dụng cooldown tăng dần, tránh khóa cứng tài khoản do lỗi lặp lại."""
        if not user_id:
            return
        if self._r is None:
            if not self._allow_inmemory:
                return
            now = time.time()
            with self._mem_lock:
                self._cleanup_mem_locked(now)
                remaining = self._mem_backoff_until.get(user_id, 0.0) - now
                if remaining > 0:
                    raise SessionRateLimitError(int(remaining + 0.999))
            return
        ttl = self._r.ttl(f"ekyc:backoff:{user_id}")
        if ttl and ttl > 0:
            raise SessionRateLimitError(ttl)

    def record_failure(self, user_id: str) -> None:
        """Ghi nhận thất bại; cooldown từ 1 đến 30 giây tăng theo số lần sai."""
        if not user_id:
            return
        if self._r is None:
            if not self._allow_inmemory:
                return
            now = time.time()
            with self._mem_lock:
                self._cleanup_mem_locked(now)
                fails, _ = self._mem_fails.get(user_id, (0, 0.0))
                fails += 1
                self._mem_fails[user_id] = (fails, now + 24 * 60 * 60)
                if fails >= 2:
                    delay = min(2 ** min(fails - 2, 5), 30)
                    self._mem_backoff_until[user_id] = now + delay
            return
        key = f"ekyc:fail_count:{user_id}"
        script = """
        local failures = redis.call('INCR', KEYS[1])
        if failures == 1 then redis.call('EXPIRE', KEYS[1], 86400) end
        if failures >= 2 then
          local exponent = math.min(failures - 2, 5)
          local delay = math.min(2 ^ exponent, 30)
          redis.call('SET', KEYS[2], '1', 'EX', delay)
          return {failures, delay}
        end
        return {failures, 0}
        """
        self._r.eval(script, 2, key, f"ekyc:backoff:{user_id}")

    def reset_failure(self, user_id: str) -> None:
        """Xóa bộ đếm thất bại khi xác thực thành công hoặc chuyển hậu kiểm."""
        if not user_id:
            return
        if self._r is None:
            if self._allow_inmemory:
                with self._mem_lock:
                    self._mem_fails.pop(user_id, None)
                    self._mem_backoff_until.pop(user_id, None)
            return
        key = f"ekyc:fail_count:{user_id}"
        self._r.delete(key, f"ekyc:backoff:{user_id}")

    @staticmethod
    def _key(session_id: str) -> str:
        return f"ekyc:session:{session_id}"
