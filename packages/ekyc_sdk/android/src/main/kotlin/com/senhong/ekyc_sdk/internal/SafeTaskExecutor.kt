package com.senhong.ekyc_sdk.internal

import java.util.concurrent.Executor
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.atomic.AtomicInteger

/**
 * Shared non-throwing Executor helpers so asynchronous Play Services / CameraX
 * callbacks never trigger [RejectedExecutionException] on the Main Thread when a
 * camera session closes while an in-flight ML Kit Task is still finishing.
 */
internal object SafeTaskExecutor {
    private val threadCounter = AtomicInteger(0)

    fun newDaemonSingleThreadExecutor(prefix: String): ExecutorService {
        return Executors.newSingleThreadExecutor { runnable ->
            Thread(runnable, "$prefix-${threadCounter.incrementAndGet()}").apply {
                isDaemon = true
            }
        }
    }

    /**
     * Wraps an [ExecutorService] in an [Executor] that never throws [RejectedExecutionException].
     * If the executor has been shut down (e.g. engine detach), [onRejected] runs safely instead.
     */
    fun wrap(
        delegate: ExecutorService?,
        onRejected: (() -> Unit)? = null,
    ): Executor = Executor { command ->
        if (delegate == null || delegate.isShutdown || delegate.isTerminated) {
            onRejected?.invoke()
            return@Executor
        }
        try {
            delegate.execute(command)
        } catch (_: RejectedExecutionException) {
            onRejected?.invoke()
        }
    }
}
