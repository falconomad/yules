package com.yules.app

import android.content.Context
import android.util.Log
import com.google.android.gms.tasks.Tasks
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import org.json.JSONObject
import java.security.MessageDigest
import java.util.concurrent.TimeUnit

/** His phone's address for instant news. Her phone never gets one. Without google-services.json in the build, nothing here happens. */
object Postman {
    /** Tells the server the address when it is new, and gives it up when he has left. Never call this on the main thread. */
    @Synchronized
    fun register(context: Context) {
        if (FirebaseApp.getApps(context).isEmpty()) return
        try {
            val plan = Store.plan(context)
            val token = Server.token(context)
            if (plan?.isHis != true || token == null) {
                if (Store.read(context, "pushed") == null) return
                Tasks.await(FirebaseMessaging.getInstance().deleteToken(), 20, TimeUnit.SECONDS)
                Store.write(context, "pushed", null)
                return
            }
            val push = Tasks.await(FirebaseMessaging.getInstance().token, 20, TimeUnit.SECONDS)
            // Remembers what was sent without keeping the keys themselves.
            // When his morning is, and where, so that the server can wake the app just before, and leaves him alone at night.
            val zone = java.util.TimeZone.getDefault().id
            val line = JSONObject.quote(hash("$token|$push|${plan.hidden}|$zone|${plan.bell}"))
            if (Store.read(context, "pushed") != line && Server.register(token, push, plan.hidden, zone, plan.bell)) Store.write(context, "pushed", line)
        } catch (e: Exception) { // no Google services on this phone, or no connection: he still hears by the regular look for news
            Log.w("Yules", "No instant news: ${e.javaClass.simpleName}")
        }
    }

    private fun hash(text: String) = MessageDigest.getInstance("SHA-256").digest(text.toByteArray()).joinToString("") { "%02x".format(it) }
}

/** Google hands the instant news over here, also while Yules is closed. */
class PostOffice : FirebaseMessagingService() {
    /** The message only says that there is news, or that it is nearly morning. What he sees is asked for here, so that it is always the newest. */
    override fun onMessageReceived(message: RemoteMessage) {
        quietly {
            Server.renew(this)
            Courier.tellHim(this)
            Courier.arrange(this)
        }
        Postman.register(this) // gives the address up if she has removed him
    }

    override fun onNewToken(token: String) = Postman.register(this)
}
