package com.yules.app

import android.app.Application

/** Runs before everything else, also when only a widget or a notification is wanted. */
class Yules : Application() {
    override fun onCreate() {
        super.onCreate()
        val old = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, error -> old?.uncaughtException(thread, Bare.of(error)) }
    }
}

/**
 * Google Play collects crashes by itself. An error's own words can contain what somebody wrote down, for example when an entry can't be read.
 * So only the kind of error and the places in the code are passed on.
 */
class Bare private constructor(kind: String, cause: Throwable?) : RuntimeException(kind, cause) {
    companion object {
        fun of(error: Throwable, depth: Int = 0): Bare =
            Bare(error.javaClass.name, error.cause?.takeIf { it !== error && depth < 5 }?.let { of(it, depth + 1) }).apply { stackTrace = error.stackTrace }
    }
}
