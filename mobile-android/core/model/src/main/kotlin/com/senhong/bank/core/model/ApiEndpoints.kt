package com.senhong.bank.core.model

/**
 * Danh mục toàn bộ REST endpoints và STOMP topics của Sen Hồng Bank.
 * Đồng bộ trực tiếp với mobile/lib/core/constants/api_constants.dart.
 */
object ApiEndpoints {
    // WebSocket STOMP Topics
    const val WS_TOPIC_PREFIX = "/topic/wallets"
    fun walletNotificationTopic(walletId: String): String = "/topic/wallets/$walletId/notifications"
    fun userNotificationTopic(userId: String): String = "/topic/users/$userId/notifications"
    fun supportTicketTopic(ticketId: String): String = "/topic/support/tickets/$ticketId"

    // Auth & Security
    const val LOGIN = "/auth/login"
    const val REFRESH = "/auth/refresh"
    const val REGISTER = "/auth/register"
    const val OTP_SEND = "/auth/otp/send"
    const val OTP_VERIFY = "/auth/otp/verify"
    const val FORGOT_PASSWORD = "/auth/forgot-password"
    const val RESET_PASSWORD = "/auth/reset-password"
    const val SET_PIN = "/users/pin/set"
    const val VERIFY_PIN = "/users/pin/verify"
    const val CHANGE_PASSWORD = "/auth/change-password"
    const val CHANGE_PASSWORD_OTP = "/auth/change-password/otp"
    const val CHANGE_PIN_OTP = "/auth/change-pin/otp"
    const val LOAN_OTP = "/auth/loan/otp"
    const val LOAN_OTP_VERIFY = "/auth/loan/otp/verify"
    const val LOGOUT = "/auth/logout"
    const val BIOMETRIC_VERIFY = "/security/biometric/verify"
    const val BIOMETRIC_SETTINGS = "/security/biometric/settings"
    const val EMERGENCY_LOCK = "/security/emergency-lock"

    // Wallet & Transfer
    const val WALLET_ME = "/wallets/me"
    const val WALLET_MY_LIMITS = "/wallets/me/limits"
    fun walletDetail(walletId: String): String = "/wallets/$walletId"
    const val RECIPIENT_INFO = "/wallets/recipient-info"
    const val ESTIMATE_FEE = "/wallets/fees/estimate"
    const val PAYMENT_TRANSFER = "/payments/transfer"
    const val TRANSFER_INIT = "/wallets/transfer/init"
    fun transferConfirm(id: String): String = "/wallets/transfer/$id/confirm"
    const val WALLET_DEPOSIT = "/wallets/deposit"
    const val WALLET_WITHDRAW = "/wallets/withdraw"
    const val PAYMENT_DEPOSIT = "/payments/deposit"
    const val PAYMENT_WITHDRAW = "/payments/withdraw"
    const val PAYMENT_SCHEDULED_TRANSFERS = "/payments/scheduled-transfers"
    const val PAYMENT_MONEY_REQUESTS = "/payments/money-requests"
    const val PAYMENT_QR_SCAN = "/payments/qr/scan"
    const val PAYMENT_VIETQR_GENERATE = "/payments/vietqr/generate"
    const val PAYMENT_VIETQR_DECODE = "/payments/vietqr/decode"
    const val LEGAL_TERMS = "/legal/terms"
    const val LEGAL_CONSENT = "/legal/consent"
    const val REFERRALS_APPLY = "/referrals/apply"
    const val FUNDING_SOURCES = "/funding-sources"
    const val FUNDING_SOURCES_LINK = "/funding-sources/link"

    // Transactions & Disputes
    const val TRANSACTIONS = "/transactions"
    fun transactionDetail(id: String): String = "/transactions/$id"
    fun receiptPdf(id: String): String = "/transactions/$id/receipt.pdf"
    fun transactionsExport(format: String): String = "/transactions/export/$format"
    const val DISPUTES = "/payments/disputes"

    // User Profile, KYC & eKYC AI
    const val USER_ME = "/users/me"
    const val USER_PROFILE = "/users/profile"
    const val USER_ALIAS = "/users/me/alias"
    const val USER_AVATAR = "/users/me/avatar"
    const val MY_QR_CODE = "/users/me/qrcode"
    const val KYC_SUBMIT = "/kyc/submit"
    const val KYC_STATUS = "/kyc/status"
    const val KYC_NFC_SYNC = "/kyc/nfc-sync"
    const val EKYC_AI_SESSION = "/ekyc/ai/session"
    const val EKYC_AI_VERIFY = "/ekyc/ai/verify"
    const val EKYC_AI_FACE_VERIFY = "/ekyc/ai/face-verify"
    const val EKYC_AI_HEALTH = "/ekyc/ai/health"

    // Notifications & Sessions
    const val SESSIONS = "/sessions"
    const val NOTIFICATIONS = "/notifications"
    const val PUBLIC_NOTIFICATIONS = "/notifications/public"
    const val NOTIFICATION_SETTINGS = "/notifications/settings"
    fun readNotification(id: String): String = "/notifications/$id/read"
    const val READ_ALL_NOTIFICATIONS = "/notifications/read-all"
    const val DEVICE_REGISTER = "/devices/register"
    const val DEVICE_UNREGISTER = "/devices/unregister"

    // Bills, Cards, Savings, Loans
    const val BILL_LOOKUP = "/bills/lookup"
    const val BILL_PAY = "/bills/pay"
    const val BILL_TOPUP = "/bills/topup"
    const val BILL_SUBSCRIPTIONS = "/bills/subscriptions"
    const val CARDS = "/cards"
    const val SAVINGS_PRODUCTS = "/savings/products"
    const val SAVINGS_ACCOUNTS = "/savings/accounts"
    const val LOAN_PRODUCTS = "/loans/products"
    const val LOAN_APPLY = "/loans/apply"
    const val LOANS = "/loans"
    const val LOTTERY_RESULTS = "/lottery/results"
    const val LOTTERY_MY_TICKETS = "/lottery/my-tickets"
    const val LOTTERY_BUY = "/lottery/buy"

    // AI Chatbot & Live Chat
    const val CHAT = "/chat"
    const val CHAT_STREAM = "/chat/stream"
    const val CHAT_SESSIONS = "/chat/sessions"
    const val LIVE_CHAT_HANDOVER = "/live-chat/handover"
    const val LIVE_CHAT_PRESENCE = "/live-chat/presence"

    // Crypto Smart OTP & PKI
    const val CRYPTO_SMART_OTP_STATUS = "/crypto/smart-otp/status"
    const val CRYPTO_SMART_OTP_ACTIVATE = "/crypto/smart-otp/activate"
    const val CRYPTO_SMART_OTP_GENERATE = "/crypto/smart-otp/generate"
    const val CRYPTO_SMART_OTP_VERIFY = "/crypto/smart-otp/verify"
    const val CRYPTO_PKI_SIGN = "/crypto/pki/sign"
    fun cryptoReceiptSign(id: String): String = "/crypto/receipts/$id/sign"
    fun cryptoReceiptSignedPdf(id: String): String = "/crypto/receipts/$id/signed.pdf"

    // FX & Lifestyle VAS
    const val FX_RATES = "/fx/rates"
    const val FX_QUOTES = "/fx/quotes"
    const val REMITTANCE_SWIFT = "/remittance/swift"
    const val LIFESTYLE_PROVIDERS = "/lifestyle/providers"
    const val LIFESTYLE_PRODUCTS = "/lifestyle/products"
    const val LIFESTYLE_TELCO_PACKAGES = "/lifestyle/telco/packages"
    const val LIFESTYLE_TELCO_ORDERS = "/lifestyle/telco/orders"
    const val LIFESTYLE_GAMECARDS_ORDERS = "/lifestyle/gamecards/orders"
    const val LIFESTYLE_FLIGHTS_DEALS = "/lifestyle/flights/deals"
    const val LIFESTYLE_FLIGHTS_BOOK = "/lifestyle/flights/book"
    const val LIFESTYLE_INSURANCE_QUOTE = "/lifestyle/insurance/quote"
    const val LIFESTYLE_INSURANCE_PAY = "/lifestyle/insurance/pay"
    const val LIFESTYLE_ORDERS = "/lifestyle/orders"
}
