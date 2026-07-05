package com.couplecycle.app.data.worker

import android.content.Context
import androidx.work.CoroutineWorker
import androidx.work.WorkerParameters
import com.couplecycle.app.data.model.UserModel
import com.couplecycle.app.data.notification.NotificationHelper
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.firestore.FirebaseFirestore
import kotlinx.coroutines.tasks.await

class DailyReminderWorker(
    context: Context,
    params: WorkerParameters
) : CoroutineWorker(context, params) {

    override suspend fun doWork(): Result {
        val currentUid = FirebaseAuth.getInstance().currentUser?.uid ?: return Result.failure()

        try {
            // 1. Fetch current user profile
            val userSnapshot = FirebaseFirestore.getInstance()
                .collection("users")
                .document(currentUid)
                .get()
                .await()

            val currentUser = userSnapshot.toObject(UserModel::class.java) ?: return Result.failure()

            // 2. Verify role is PARTNER and has a linked partner
            if (currentUser.role != "PARTNER" || currentUser.partnerUid.isNullOrEmpty()) {
                return Result.success()
            }

            // 3. Fetch linked partner (TRACKER) profile
            val partnerSnapshot = FirebaseFirestore.getInstance()
                .collection("users")
                .document(currentUser.partnerUid)
                .get()
                .await()

            val partner = partnerSnapshot.toObject(UserModel::class.java) ?: return Result.success()

            // 4. Calculate cycle status for the tracker partner
            val status = partner.toCycleStatus() ?: return Result.success()

            // 5. Fire funny update notification to the partner
            NotificationHelper.showCycleNotification(
                context = applicationContext,
                status = status,
                partnerName = partner.displayName
            )

            return Result.success()

        } catch (e: Exception) {
            e.printStackTrace()
            return Result.retry()
        }
    }
}
