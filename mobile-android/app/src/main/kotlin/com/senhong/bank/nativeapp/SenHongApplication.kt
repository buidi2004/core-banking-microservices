package com.senhong.bank.nativeapp

import android.app.Application
import android.provider.Settings
import android.util.Log
import androidx.camera.camera2.Camera2Config
import androidx.camera.core.CameraXConfig
import coil.ImageLoader
import coil.ImageLoaderFactory
import coil.disk.DiskCache
import coil.memory.MemoryCache
import com.senhong.bank.core.data.api.AuthApi
import com.senhong.bank.core.data.api.BillApi
import com.senhong.bank.core.data.api.CardApi
import com.senhong.bank.core.data.api.ChatApi
import com.senhong.bank.core.data.api.EkycAiApi
import com.senhong.bank.core.data.api.LifestyleAndFxApi
import com.senhong.bank.core.data.api.LoanApi
import com.senhong.bank.core.data.api.NotificationApi
import com.senhong.bank.core.data.api.ProfileSupportSecurityApi
import com.senhong.bank.core.data.api.PromotionApi
import com.senhong.bank.core.data.api.SavingsApi
import com.senhong.bank.core.data.api.TransferApi
import com.senhong.bank.core.data.api.WalletApi
import com.senhong.bank.core.data.repository.AuthRepository
import com.senhong.bank.core.data.repository.BillRepository
import com.senhong.bank.core.data.repository.CardRepository
import com.senhong.bank.core.data.repository.ChatRepository
import com.senhong.bank.core.data.repository.EkycAiRepository
import com.senhong.bank.core.data.repository.LifestyleRepository
import com.senhong.bank.core.data.repository.LoanRepository
import com.senhong.bank.core.data.repository.NotificationRepository
import com.senhong.bank.core.data.repository.ProfileSupportRepository
import com.senhong.bank.core.data.repository.PromotionRepository
import com.senhong.bank.core.data.repository.SavingsRepository
import com.senhong.bank.core.data.repository.TransferRepository
import com.senhong.bank.core.data.repository.WalletRepository
import java.util.concurrent.TimeUnit
import com.senhong.bank.core.network.NetworkClientFactory
import com.senhong.bank.core.network.NetworkConfig
import com.senhong.bank.core.network.NetworkStack
import com.senhong.bank.core.realtime.RealtimeNotificationClient
import com.senhong.bank.core.security.EncryptedTokenStore
import com.senhong.bank.core.security.TokenStore
import java.util.UUID

class SenHongApplication : Application(), CameraXConfig.Provider, ImageLoaderFactory {

    override fun getCameraXConfig(): CameraXConfig =
        CameraXConfig.Builder.fromConfig(Camera2Config.defaultConfig())
            .setMinimumLoggingLevel(Log.WARN)
            .build()

    override fun newImageLoader(): ImageLoader =
        ImageLoader.Builder(this)
            .okHttpClient { networkStack.okHttpClient }
            .memoryCache {
                MemoryCache.Builder(this)
                    .maxSizePercent(0.20)
                    .build()
            }
            .diskCache {
                DiskCache.Builder()
                    .directory(cacheDir.resolve("image_cache"))
                    .maxSizeBytes(64L * 1024L * 1024L)
                    .build()
            }
            .crossfade(false)
            .build()

    lateinit var tokenStore: TokenStore
        private set

    lateinit var networkStack: NetworkStack
        private set

    lateinit var realtimeClient: RealtimeNotificationClient
        private set

    lateinit var authRepository: AuthRepository
        private set

    lateinit var walletRepository: WalletRepository
        private set

    lateinit var transferRepository: TransferRepository
        private set

    val cardRepository: CardRepository by lazy {
        CardRepository(networkStack.retrofit.create(CardApi::class.java))
    }

    val billRepository: BillRepository by lazy {
        BillRepository(networkStack.retrofit.create(BillApi::class.java))
    }

    val savingsRepository: SavingsRepository by lazy {
        SavingsRepository(networkStack.retrofit.create(SavingsApi::class.java))
    }

    val loanRepository: LoanRepository by lazy {
        LoanRepository(networkStack.retrofit.create(LoanApi::class.java))
    }

    val promotionRepository: PromotionRepository by lazy {
        PromotionRepository(networkStack.retrofit.create(PromotionApi::class.java))
    }

    val chatRepository: ChatRepository by lazy {
        val chatClient = networkStack.okHttpClient.newBuilder()
            .readTimeout(60, TimeUnit.SECONDS)
            .writeTimeout(30, TimeUnit.SECONDS)
            .build()
        val chatRetrofit = networkStack.retrofit.newBuilder()
            .client(chatClient)
            .build()
        ChatRepository(
            chatApi = chatRetrofit.create(ChatApi::class.java),
            okHttpClient = chatClient,
            baseUrl = BuildConfig.API_BASE_URL,
            json = networkStack.json,
        )
    }

    lateinit var notificationRepository: NotificationRepository
        private set

    val lifestyleRepository: LifestyleRepository by lazy {
        LifestyleRepository(networkStack.retrofit.create(LifestyleAndFxApi::class.java))
    }

    val profileSupportRepository: ProfileSupportRepository by lazy {
        ProfileSupportRepository(networkStack.retrofit.create(ProfileSupportSecurityApi::class.java))
    }

    val ekycAiRepository: EkycAiRepository by lazy {
        val uploadClient = networkStack.okHttpClient.newBuilder()
            .readTimeout(65, TimeUnit.SECONDS)
            .writeTimeout(65, TimeUnit.SECONDS)
            .build()
        val uploadRetrofit = networkStack.retrofit.newBuilder()
            .client(uploadClient)
            .build()
        EkycAiRepository(
            api = uploadRetrofit.create(EkycAiApi::class.java),
            tokenStore = tokenStore,
            json = networkStack.json,
        )
    }

    lateinit var deviceId: String
        private set

    override fun onCreate() {
        super.onCreate()
        val previousUncaught = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, throwable ->
            // Thư viện vitro:0.1.0 ToneCapture trên Android 13 có thể ném IllegalStateException("buffer is inaccessible")
            // trên HandlerThread("VitroTone") khi chuyển route/FLAG_SECURE làm ImageReader đóng đồng thời.
            val isVitroToneBufferRace = thread.name == "VitroTone" &&
                throwable is IllegalStateException &&
                throwable.stackTrace.any { it.className.startsWith("io.github.itshedimisawi.vitro.") }
            if (isVitroToneBufferRace) {
                android.util.Log.w("SenHongVitro", "Ignored VitroTone transient buffer race", throwable)
            } else {
                previousUncaught?.uncaughtException(thread, throwable)
            }
        }
        deviceId = runCatching {
            Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID)
        }.getOrNull()?.takeIf { it.isNotBlank() } ?: "android-native-${UUID.randomUUID()}"

        tokenStore = EncryptedTokenStore(this)
        val config = NetworkConfig(
            baseUrl = BuildConfig.API_BASE_URL,
            wsUrl = BuildConfig.API_WS_URL,
            isDebugLoggingEnabled = BuildConfig.DEBUG,
            deviceId = deviceId,
        )
        networkStack = NetworkClientFactory.create(
            config = config,
            tokenStore = tokenStore,
        )
        realtimeClient = RealtimeNotificationClient(
            okHttpClient = networkStack.okHttpClient,
            wsUrl = config.wsUrl,
        )

        val retrofit = networkStack.retrofit
        val walletApi = retrofit.create(WalletApi::class.java)
        authRepository = AuthRepository(
            authApi = retrofit.create(AuthApi::class.java),
            tokenStore = tokenStore,
            realtimeClient = realtimeClient,
            walletApi = walletApi,
        )
        walletRepository = WalletRepository(
            walletApi = walletApi,
            tokenStore = tokenStore,
        )
        // Trì hoãn tạo các Retrofit service chưa dùng ngay lúc mở app (cards/bills/savings/loans/chat/lifestyle) để rút ngắn cold start.
        transferRepository = TransferRepository(
            transferApi = retrofit.create(TransferApi::class.java),
            tokenStore = tokenStore,
        )
        notificationRepository = NotificationRepository(
            api = retrofit.create(NotificationApi::class.java),
            tokenStore = tokenStore,
        )
    }
}
