package com.yules.app

import android.graphics.Color

/** The same names and colours as in engine.js. */
object Cast {
    class Look(val name: String, val background: Int, ink: String) {
        val ink = Color.parseColor(ink)
    }

    fun picture(isHis: Boolean, mood: String?): Int = when (mood) {
        "happy" -> if (isHis) R.drawable.bo_happy else R.drawable.pip_happy
        "energetic" -> if (isHis) R.drawable.bo_energetic else R.drawable.pip_energetic
        "calm" -> if (isHis) R.drawable.bo_calm else R.drawable.pip_calm
        "sensitive" -> if (isHis) R.drawable.bo_sensitive else R.drawable.pip_sensitive
        "irritated" -> if (isHis) R.drawable.bo_irritated else R.drawable.pip_irritated
        "tired" -> if (isHis) R.drawable.bo_tired else R.drawable.pip_tired
        "flirty" -> if (isHis) R.drawable.bo_flirty else R.drawable.pip_flirty
        else -> if (isHis) R.drawable.bo_hello else R.drawable.pip_hello
    }

    /** The same picture, but it sways and blinks. */
    fun live(isHis: Boolean, mood: String?): Int = when (mood) {
        "happy" -> if (isHis) R.layout.live_bo_happy else R.layout.live_pip_happy
        "energetic" -> if (isHis) R.layout.live_bo_energetic else R.layout.live_pip_energetic
        "calm" -> if (isHis) R.layout.live_bo_calm else R.layout.live_pip_calm
        "sensitive" -> if (isHis) R.layout.live_bo_sensitive else R.layout.live_pip_sensitive
        "irritated" -> if (isHis) R.layout.live_bo_irritated else R.layout.live_pip_irritated
        "tired" -> if (isHis) R.layout.live_bo_tired else R.layout.live_pip_tired
        "flirty" -> if (isHis) R.layout.live_bo_flirty else R.layout.live_pip_flirty
        else -> if (isHis) R.layout.live_bo_hello else R.layout.live_pip_hello
    }

    fun look(isHis: Boolean, mood: String?): Look = when (mood) {
        "happy" -> if (isHis) Look("Happy", R.drawable.back_bo_happy, "#0F4A3C") else Look("Happy", R.drawable.back_pip_happy, "#8A0F45")
        "energetic" -> if (isHis) Look("Buzzing", R.drawable.back_bo_energetic, "#57380A") else Look("Buzzing", R.drawable.back_pip_energetic, "#7D0A40")
        "calm" -> if (isHis) Look("Mellow", R.drawable.back_bo_calm, "#2C4A1C") else Look("Mellow", R.drawable.back_pip_calm, "#743257")
        "sensitive" -> if (isHis) Look("Tender", R.drawable.back_bo_sensitive, "#1C3A6B") else Look("Tender", R.drawable.back_pip_sensitive, "#66286B")
        "irritated" -> if (isHis) Look("Grumpy", R.drawable.back_bo_irritated, "#5C2C08") else Look("Grumpy", R.drawable.back_pip_irritated, "#6D0522")
        "tired" -> if (isHis) Look("Tired", R.drawable.back_bo_tired, "#322E66") else Look("Tired", R.drawable.back_pip_tired, "#592450")
        "flirty" -> if (isHis) Look("Flirty", R.drawable.back_bo_flirty, "#6D0A35") else Look("Flirty", R.drawable.back_pip_flirty, "#7D0033")
        else -> if (isHis) Look("Hello", R.drawable.back_bo_hello, "#0F4A3C") else Look("Hello", R.drawable.back_pip_hello, "#8A0F45")
    }
}
