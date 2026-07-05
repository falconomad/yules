package com.couplecycle.app.data.network

import com.couplecycle.app.data.notification.NotificationHelper
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

class FCMService : FirebaseMessagingService() {

    override fun onMessageReceived(remoteMessage: RemoteMessage) {
        super.onMessageReceived(remoteMessage)

        // Handle incoming data payload
        val title = remoteMessage.data["title"] ?: remoteMessage.notification?.title ?: "CoupleCycle Alert"
        val message = remoteMessage.data["message"] ?: remoteMessage.notification?.body ?: "Your partner updated their log."

        NotificationHelper.showCustomNotification(
            context = applicationContext,
            title = title,
            message = message
        )
    }

    override fun onNewToken(token: String) {
        super.onNewToken(token)
        // Send token to Firestore if registering for device-to-device push alerts
    }
}
