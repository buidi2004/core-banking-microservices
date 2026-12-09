package com.senhong.bank.core.network

data class NetworkConfig(
    val baseUrl: String,
    val wsUrl: String,
    val isDebugLoggingEnabled: Boolean = false,
    val deviceId: String = "",
    val connectTimeoutSeconds: Long = 15L,
    val readTimeoutSeconds: Long = 30L,
    val writeTimeoutSeconds: Long = 30L,
)
