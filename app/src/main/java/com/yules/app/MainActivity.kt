package com.yules.app

import android.annotation.SuppressLint
import android.app.Activity
import android.app.KeyguardManager
import android.content.ComponentName
import android.content.pm.PackageManager
import android.window.OnBackInvokedDispatcher
import android.content.res.Configuration
import android.content.Intent
import android.graphics.Insets
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.view.HapticFeedbackConstants
import android.view.Gravity
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.view.WindowManager
import android.webkit.JavascriptInterface
import android.webkit.RenderProcessGoneDetail
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Button
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import org.json.JSONObject
import org.json.JSONTokener
import java.io.IOException
import java.util.concurrent.Executors
import kotlin.concurrent.thread

/** The page with Pip and Bo fills the screen. It is part of the app and is never loaded from the internet. */
open class MainActivity : Activity() {
    private lateinit var root: FrameLayout
    private var web: WebView? = null
    private var excuse: View? = null

    // How much the status bar, the navigation bar and the camera cover, in the page's own units.
    @Volatile private var top = 0
    @Volatile private var bottom = 0
    @Volatile private var before = 0
    @Volatile private var after = 0

    // The privacy lock
    private var door: View? = null
    private var isOpen = false
    private var isAsking = false
    private var left = 0L

    // True once the page has caught up after opening. What he already sees on opening needs no message.
    @Volatile private var isWarm = false

    // How often the page has crashed since Yules was opened
    private var crashes = 0

    // Her data, waiting until she has chosen where to save it
    private var export: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= 24) deleteSharedPreferences("couple_cycle_prefs") // left over from the first version
        root = FrameLayout(this)
        dressBars()
        if (Build.VERSION.SDK_INT >= 33) onBackInvokedDispatcher.registerOnBackInvokedCallback(OnBackInvokedDispatcher.PRIORITY_DEFAULT) { back() }
        root.setOnApplyWindowInsetsListener { _, insets ->
            @Suppress("DEPRECATION") val under = insets.systemWindowInsetBottom
            @Suppress("DEPRECATION") val over = insets.systemWindowInsetTop
            val one = resources.displayMetrics.density
            val hasKeyboard = under > 120 * one
            // The keyboard makes the page shorter. The bars only lie on top of it.
            root.setPadding(0, 0, 0, if (hasKeyboard) under else 0)
            top = (over / one).toInt()
            bottom = if (hasKeyboard) 0 else (under / one).toInt()
            // On its side, the phone may have its buttons on the left or right, and the camera too.
            val hole = if (Build.VERSION.SDK_INT >= 28) insets.displayCutout else null
            @Suppress("DEPRECATION")
            before = (maxOf(insets.systemWindowInsetLeft, if (Build.VERSION.SDK_INT >= 28) hole?.safeInsetLeft ?: 0 else 0) / one).toInt()
            @Suppress("DEPRECATION")
            after = (maxOf(insets.systemWindowInsetRight, if (Build.VERSION.SDK_INT >= 28) hole?.safeInsetRight ?: 0 else 0) / one).toInt()
            web?.evaluateJavascript("window.inset&&inset($top,$bottom,$before,$after)", null)
            // Newer versions of the page's engine make room for the keyboard themselves. It has been dealt with here, so they must not do it once more.
            if (Build.VERSION.SDK_INT >= 30) WindowInsets.Builder(insets).setInsets(WindowInsets.Type.ime(), Insets.NONE).build() else insets
        }
        setContentView(root)
        open()
    }

    private val isNight get() = resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES

    /** The page lies under both bars. Their signs are dark by day and bright in the evening. */
    private fun dressBars() {
        root.setBackgroundColor(getColor(R.color.sky))
        val bright = if (isNight) 0 else View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR or View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR
        @Suppress("DEPRECATION")
        root.systemUiVisibility = View.SYSTEM_UI_FLAG_LAYOUT_STABLE or View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION or bright
        // Newer versions of Android have their own way to say it, and it wins.
        if (Build.VERSION.SDK_INT >= 30) {
            val signs = WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS or WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS
            window.decorView.windowInsetsController?.setSystemBarsAppearance(if (isNight) 0 else signs, signs)
        }
    }

    private fun looks() = JSONObject().put("letters", resources.configuration.fontScale.toDouble()).put("night", isNight)

    /** Evening has come, or she has chosen larger letters. The page changes without starting again, so nothing half written is lost. */
    override fun onConfigurationChanged(new: Configuration) {
        super.onConfigurationChanged(new)
        dressBars()
        web?.setBackgroundColor(getColor(R.color.sky))
        web?.evaluateJavascript("window.looks&&looks(${looks()})", null)
        if (door != null) {
            root.removeView(door)
            door = null
            showDoor()
        }
    }

    @SuppressLint("SetJavaScriptEnabled")
    private fun open() {
        // Android's part that shows pages can be missing for a moment while it is being updated.
        val view = try { WebView(this) } catch (e: RuntimeException) { return sorry() }
        view.setBackgroundColor(getColor(R.color.sky)) // solid: a see-through page can go wrong together with 3D
        view.overScrollMode = View.OVER_SCROLL_NEVER
        view.isVerticalScrollBarEnabled = false
        view.isHapticFeedbackEnabled = true
        view.settings.apply {
            javaScriptEnabled = true
            allowFileAccess = false
            allowContentAccess = false
            textZoom = 100 // the page follows the text size of the phone by itself, see "looks"
            builtInZoomControls = true // two fingers
            displayZoomControls = false
        }
        view.webViewClient = Pages()
        view.addJavascriptInterface(Bridge(), "YulesNative")
        if (BuildConfig.DEBUG) WebView.setWebContentsDebuggingEnabled(true)
        root.addView(view, 0, FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT))
        web = view
        if (door != null) view.visibility = View.INVISIBLE
        // If drawing in 3D has taken the page down twice, it goes on without 3D.
        view.loadUrl(if (crashes < 2) START else "$START#plain")
    }

    /** The page can't be shown on this phone right now. A sentence is better than a crash or an empty screen. */
    private fun sorry() {
        web?.let { root.removeView(it); it.destroy() }
        web = null
        val gap = (32 * resources.displayMetrics.density).toInt()
        val text = TextView(this).apply { text = getString(R.string.too_old); textSize = 18f; setTextColor(getColor(R.color.letters)); gravity = Gravity.CENTER; setPadding(gap, gap, gap, gap) }
        excuse = text
        root.addView(text, 0, FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT))
    }

    // MARK: The privacy lock. Android itself asks for fingerprint, face, pattern or PIN. Yules never sees any of them.

    private val isLocking get() = Store.read(this, "lock") == "true"

    override fun onStart() {
        super.onStart()
        // She may come back from the update she was asked for.
        excuse?.let { root.removeView(it); excuse = null; open() }
        if (!isLocking) return hideDoor()
        // Nothing of the page in the list of recent apps either.
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        if (isOpen && SystemClock.elapsedRealtime() - left > 15_000) isOpen = false
        if (isOpen) return
        showDoor()
        if (!isAsking) unlock()
    }

    override fun onStop() {
        super.onStop()
        left = SystemClock.elapsedRealtime()
        isWarm = false
        wearIcon()
    }

    /** Pip for her, Bo for him. Done while leaving, because some home screens close the app when its icon changes. */
    private fun wearIcon() {
        val isHis = Store.plan(this)?.isHis == true
        val pip = ComponentName(packageName, "com.yules.app.MainActivity")
        val bo = ComponentName(packageName, "com.yules.app.BoIcon")
        val on = PackageManager.COMPONENT_ENABLED_STATE_ENABLED
        val off = PackageManager.COMPONENT_ENABLED_STATE_DISABLED
        if ((packageManager.getComponentEnabledSetting(bo) == on) == isHis) return
        // First the new one, so that there is always an icon.
        packageManager.setComponentEnabledSetting(if (isHis) bo else pip, on, PackageManager.DONT_KILL_APP)
        packageManager.setComponentEnabledSetting(if (isHis) pip else bo, off, PackageManager.DONT_KILL_APP)
    }

    private fun unlock() {
        @Suppress("DEPRECATION")
        val ask = getSystemService(KeyguardManager::class.java).createConfirmDeviceCredentialIntent("Yules", "Unlock to open your diary")
        if (ask == null) { // the phone no longer has a lock of its own
            isOpen = true
            return hideDoor()
        }
        isAsking = true
        @Suppress("DEPRECATION")
        startActivityForResult(ask, UNLOCK)
    }

    private fun showDoor() {
        if (door != null) return
        val one = resources.displayMetrics.density
        val ink = getColor(R.color.letters)
        door = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(getColor(R.color.paper))
            isClickable = true
            addView(ImageView(context).apply { setImageResource(R.drawable.pip_tired) }, LinearLayout.LayoutParams((200 * one).toInt(), (200 * one).toInt()))
            addView(TextView(context).apply { text = "Yules is locked"; textSize = 22f; setTextColor(ink); gravity = Gravity.CENTER; setPadding(0, 0, 0, (20 * one).toInt()) })
            addView(Button(context).apply { text = "Unlock"; isAllCaps = false; textSize = 17f; setOnClickListener { unlock() } }, LinearLayout.LayoutParams((200 * one).toInt(), (56 * one).toInt()))
        }
        web?.visibility = View.INVISIBLE
        root.addView(door)
    }

    private fun hideDoor() {
        if (!isLocking) window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        door?.let { root.removeView(it) }
        door = null
        web?.visibility = View.VISIBLE
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(request: Int, result: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(request, result, data)
        if (request == UNLOCK) {
            isAsking = false
            if (result == RESULT_OK) {
                isOpen = true
                hideDoor()
            }
        }
        if (request == EXPORT) {
            val text = export
            export = null
            val place = data?.data
            if (result == RESULT_OK && place != null) {
                val isSaved = text != null && runCatching { contentResolver.openOutputStream(place)!!.use { it.write(text.toByteArray()) } }.isSuccess
                Toast.makeText(this, if (isSaved) "Your data is saved" else "That didn’t work. Please try again.", Toast.LENGTH_LONG).show()
            }
        }
    }

    override fun onResume() {
        super.onResume()
        web?.onResume()
    }

    override fun onPause() {
        web?.onPause()
        super.onPause()
    }

    override fun onDestroy() {
        root.removeAllViews()
        web?.destroy()
        web = null
        super.onDestroy()
    }

    /** Back closes whatever is open in the page. Only then does it leave the app. */
    private fun back() {
        val view = web ?: return finish()
        if (door != null) { moveTaskToBack(true); return } // nothing behind the lock may be tapped
        view.evaluateJavascript("!!window.back&&back()") { if (it != "true") moveTaskToBack(true) }
    }

    /** Up to Android 12. */
    @Deprecated("Deprecated in Java")
    override fun onBackPressed() = back()

    /** Hands the files in the "web" folder to the page. Nothing else may be opened in here. */
    private inner class Pages : WebViewClient() {
        override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest) = request.url.host != HOST

        override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse? {
            if (request.url.host != HOST) return null
            val name = request.url.lastPathSegment ?: "index.html"
            val type = when (name.substringAfterLast('.')) {
                "html" -> "text/html"
                "css" -> "text/css"
                "js" -> "text/javascript"
                "woff2" -> "font/woff2"
                "webp" -> "image/webp"
                else -> "application/octet-stream"
            }
            return try {
                WebResourceResponse(type, if (type.startsWith("text")) "utf-8" else null, assets.open(name))
            } catch (e: IOException) {
                WebResourceResponse("text/plain", "utf-8", 404, "Not found", emptyMap(), "".byteInputStream())
            }
        }

        /** An engine that hasn't been updated for years can't read the page at all. */
        override fun onPageFinished(view: WebView, url: String) {
            view.evaluateJavascript("!window.back||!('inert' in document.body)") { if (it == "true" && view === web) sorry() }
        }

        /** Android may end the page to save memory. Then it is opened again. */
        override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
            root.removeView(view)
            view.destroy()
            if (view !== web) return true // another one, or a sentence, has already taken its place
            web = null
            if (detail.didCrash()) crashes++
            if (!isFinishing && !isDestroyed) open()
            return true
        }
    }

    /** Everything the page may ask of the phone. `api.js` is the other end. These calls do not arrive on the main thread. */
    private inner class Bridge {
        @JavascriptInterface
        fun call(what: String, json: String): String {
            val value = JSONTokener(json).nextValue()
            when (what) {
                "load" -> return Store.read(this@MainActivity, value.toString()) ?: "null"
                "save" -> (value as? JSONObject)?.let { Store.write(this@MainActivity, it.getString("key"), if (it.isNull("data")) null else rawValue(json)) }
                "queue" -> {
                    val box = (value as? JSONObject)?.let { Sync.outbox(this@MainActivity).queue(it) } ?: return "null"
                    if (Sync.outbox(this@MainActivity).isWaiting()) Sync.later(this@MainActivity)
                    return box.toString()
                }
                "askNotifications" -> runOnUiThread {
                    if (Build.VERSION.SDK_INT >= 33) requestPermissions(arrayOf("android.permission.POST_NOTIFICATIONS"), 1)
                }
                "haptic" -> runOnUiThread {
                    web?.performHapticFeedback(if (value == "tick") HapticFeedbackConstants.CLOCK_TICK else if (value == "success") HapticFeedbackConstants.LONG_PRESS else HapticFeedbackConstants.VIRTUAL_KEY)
                }
                "share" -> runOnUiThread {
                    startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, value.toString()), null))
                }
                "canLock" -> return getSystemService(KeyguardManager::class.java).isDeviceSecure.toString()
                "lock" -> runOnUiThread {
                    isOpen = true // she is already inside
                    if (value == true) window.addFlags(WindowManager.LayoutParams.FLAG_SECURE) else window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                }
                "export" -> (value as? JSONObject)?.let {
                    runOnUiThread {
                        export = it.getString("text")
                        try {
                            @Suppress("DEPRECATION")
                            startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("text/csv").putExtra(Intent.EXTRA_TITLE, it.getString("name")), EXPORT)
                        } catch (e: android.content.ActivityNotFoundException) {
                            export = null
                        }
                    }
                }
                "looks" -> return looks().toString()
                "insets" -> return JSONObject().put("top", top).put("bottom", bottom).put("left", before).put("right", after).toString()
            }
            return "null"
        }

        /** Sets alarms, notifications and widgets. That takes a moment, so the page doesn't wait for it and keeps moving. */
        private fun plan(value: JSONObject?) {
            var before: Plan? = null
            val new = Store.change(this@MainActivity) { now ->
                before = now
                value?.apply { if (now?.canUndo == true) put("held", now.held) }
            }
            val old = if (isWarm) before else null
            isWarm = value != null
            Courier.arrange(this@MainActivity)
            // She has said something new while he has Yules open.
            if (old != null && new != null && old.isHis && new.isHis && new.isFromHer && (new.sign != old.sign || old.days.firstOrNull()?.day != Plan.key())) Courier.tellHim(this@MainActivity)
            else if (old == null) Courier.hasSeen(this@MainActivity)
            thread { Postman.register(applicationContext) }
        }

        /** For slow things. The page gets the answer through its function `answer`, unless it is gone by then. */
        @JavascriptInterface
        fun start(what: String, json: String, id: Int) {
            val page = web
            // One plan after the other, so that the newest is the last.
            if (what == "plan") return desk.execute {
                quietly { plan(JSONTokener(json).nextValue() as? JSONObject) }
                runOnUiThread { if (web === page) page?.evaluateJavascript("answer($id,null)", null) }
            }
            thread {
                val outbox = Sync.outbox(this@MainActivity)
                val result = runCatching { if (what == "sync") outbox.sync() else outbox.token(JSONTokener(json).nextValue() as? String) }.getOrElse { JSONObject().put("state", "offline").put("box", outbox.box()) }
                runOnUiThread { if (web === page) page?.evaluateJavascript("answer($id,$result)", null) }
            }
        }

        /** The text of "data" exactly as the page sent it, whatever kind of value it is. */
        private fun rawValue(json: String): String = when (val data = JSONObject(json).get("data")) {
            is String -> JSONObject.quote(data)
            else -> data.toString()
        }
    }

    private companion object {
        val desk = Executors.newSingleThreadExecutor()
        const val UNLOCK = 2
        const val EXPORT = 3
        const val HOST = "app.yules.invalid"
        const val START = "https://$HOST/index.html"
    }
}

/** The page itself. The icons in the manifest point here. */
class Page : MainActivity()
