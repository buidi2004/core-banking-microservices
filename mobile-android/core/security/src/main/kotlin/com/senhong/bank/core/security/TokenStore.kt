package com.senhong.bank.core.security

import android.content.Context
import android.util.Base64
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import com.google.crypto.tink.Aead
import com.google.crypto.tink.RegistryConfiguration
import com.google.crypto.tink.aead.AeadConfig
import com.google.crypto.tink.aead.AesGcmKeyManager
import com.google.crypto.tink.integration.android.AndroidKeysetManager
import kotlinx.coroutines.flow.first
import java.util.concurrent.ConcurrentHashMap

/**
 * Abstraction cho lưu trữ token & dữ liệu nhạy cảm.
 * Cho phép unit test ở :core:network / :core:realtime chạy thuần JVM không cần Android Keystore.
 */
interface TokenStore {
    suspend fun getAccessToken(): String?
    suspend fun getRefreshToken(): String?
    suspend fun saveTokens(accessToken: String, refreshToken: String?)
    suspend fun getValue(key: String): String?
    suspend fun putValue(key: String, value: String)
    suspend fun removeValue(key: String)
    suspend fun clearUserSession()
}

/**
 * Implementation thuần in-memory phục vụ Unit Test & Preview.
 */
class InMemoryTokenStore(
    initialAccessToken: String? = null,
    initialRefreshToken: String? = null,
) : TokenStore {
    private val map = ConcurrentHashMap<String, String>().apply {
        initialAccessToken?.let { put(SessionKeys.ACCESS_TOKEN, it) }
        initialRefreshToken?.let { put(SessionKeys.REFRESH_TOKEN, it) }
    }

    override suspend fun getAccessToken(): String? = map[SessionKeys.ACCESS_TOKEN]

    override suspend fun getRefreshToken(): String? = map[SessionKeys.REFRESH_TOKEN]

    override suspend fun saveTokens(accessToken: String, refreshToken: String?) {
        map[SessionKeys.ACCESS_TOKEN] = accessToken
        if (!refreshToken.isNullOrBlank()) {
            map[SessionKeys.REFRESH_TOKEN] = refreshToken
        }
    }

    override suspend fun getValue(key: String): String? = map[key]

    override suspend fun putValue(key: String, value: String) {
        map[key] = value
    }

    override suspend fun removeValue(key: String) {
        map.remove(key)
    }

    override suspend fun clearUserSession() {
        SessionKeys.userScopedSessionKeys.forEach { map.remove(it) }
    }
}

private val Context.secureSessionDataStore: DataStore<Preferences> by preferencesDataStore(
    name = "senhong_secure_session_v1",
)

/**
 * Lưu trữ mã hóa chuẩn Banking: Jetpack DataStore + Google Tink AES-256-GCM AEAD
 * được bọc bằng Master Key trong Android Keystore (Hardware-backed TEE/StrongBox).
 * Kèm L1 memory cache giúp interceptor đọc token tức thì không block I/O.
 */
class EncryptedTokenStore(
    context: Context,
) : TokenStore {
    private val appContext = context.applicationContext
    private val dataStore = appContext.secureSessionDataStore
    private val l1Cache = ConcurrentHashMap<String, String>()

    private val aead: Aead by lazy {
        AeadConfig.register()
        val keysetHandle = AndroidKeysetManager.Builder()
            .withSharedPref(appContext, KEYSET_NAME, PREF_FILE_NAME)
            .withKeyTemplate(AesGcmKeyManager.aes256GcmTemplate())
            .withMasterKeyUri(MASTER_KEY_URI)
            .build()
            .keysetHandle
        keysetHandle.getPrimitive(RegistryConfiguration.get(), Aead::class.java)
    }

    override suspend fun getAccessToken(): String? = getValue(SessionKeys.ACCESS_TOKEN)

    override suspend fun getRefreshToken(): String? = getValue(SessionKeys.REFRESH_TOKEN)

    override suspend fun saveTokens(accessToken: String, refreshToken: String?) {
        putValue(SessionKeys.ACCESS_TOKEN, accessToken)
        if (!refreshToken.isNullOrBlank()) {
            putValue(SessionKeys.REFRESH_TOKEN, refreshToken)
        }
    }

    override suspend fun getValue(key: String): String? {
        l1Cache[key]?.let { return it }
        val prefs = dataStore.data.first()
        val encoded = prefs[stringPreferencesKey(key)] ?: return null
        return runCatching {
            val cipherBytes = Base64.decode(encoded, Base64.NO_WRAP)
            val plainBytes = aead.decrypt(cipherBytes, key.toByteArray(Charsets.UTF_8))
            String(plainBytes, Charsets.UTF_8).also { l1Cache[key] = it }
        }.getOrNull()
    }

    override suspend fun putValue(key: String, value: String) {
        val cipherBytes = aead.encrypt(
            value.toByteArray(Charsets.UTF_8),
            key.toByteArray(Charsets.UTF_8),
        )
        val encoded = Base64.encodeToString(cipherBytes, Base64.NO_WRAP)
        dataStore.edit { prefs ->
            prefs[stringPreferencesKey(key)] = encoded
        }
        l1Cache[key] = value
    }

    override suspend fun removeValue(key: String) {
        l1Cache.remove(key)
        dataStore.edit { prefs ->
            prefs.remove(stringPreferencesKey(key))
        }
    }

    override suspend fun clearUserSession() {
        SessionKeys.userScopedSessionKeys.forEach { l1Cache.remove(it) }
        dataStore.edit { prefs ->
            SessionKeys.userScopedSessionKeys.forEach { key ->
                prefs.remove(stringPreferencesKey(key))
            }
        }
    }

    companion object {
        private const val KEYSET_NAME = "senhong_tink_keyset_v1"
        private const val PREF_FILE_NAME = "senhong_tink_keyset_prefs"
        private const val MASTER_KEY_URI = "android-keystore://senhong_bank_master_key_v1"
    }
}
