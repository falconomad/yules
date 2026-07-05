package com.yules.app.data.worker

import android.content.Context
import androidx.work.CoroutineWorker
import androidx.work.WorkerParameters
import com.yules.app.data.model.UserModel
import com.yules.app.data.network.GoogleDriveHelper
import com.yules.app.data.notification.NotificationHelper
import com.yules.app.data.repository.LocalPrefsRepository
import dagger.hilt.EntryPoint
import dagger.hilt.InstallIn
import dagger.hilt.android.EntryPointAccessors
import dagger.hilt.components.SingletonComponent
import org.json.JSONObject

class DailyReminderWorker(
    context: Context,
    params: WorkerParameters
) : CoroutineWorker(context, params) {

    @EntryPoint
    @InstallIn(SingletonComponent::class)
    interface WorkerDependencyEntryPoint {
        fun localPrefs(): LocalPrefsRepository
        fun googleDriveHelper(): GoogleDriveHelper
    }

    override suspend fun doWork(): Result {
        val entryPoint = EntryPointAccessors.fromApplication(
            applicationContext,
            WorkerDependencyEntryPoint::class.java
        )
        val localPrefs = entryPoint.localPrefs()
        val googleDriveHelper = entryPoint.googleDriveHelper()

        val currentUser = localPrefs.getUserProfile() ?: return Result.failure()

        // 1. Verify role is PARTNER and has a linked partner
        if (currentUser.role != "PARTNER" || currentUser.partnerUid.isNullOrEmpty()) {
            return Result.success()
        }

        try {
            val partnerEmail = currentUser.partnerUid
            var partnerFileId = localPrefs.getPartnerDriveFileId()
            
            // 2. Fetch tracker file from Google Drive
            if (partnerFileId == null) {
                partnerFileId = googleDriveHelper.findFile("couplecycle_data_$partnerEmail.json")
            }

            if (partnerFileId == null) {
                return Result.success()
            }
            localPrefs.savePartnerDriveFileId(partnerFileId)

            val partnerContent = googleDriveHelper.downloadFile(partnerFileId) ?: return Result.success()
            val partnerJson = JSONObject(partnerContent)
            val partner = jsonToUserModel(partnerJson)

            // 3. Save to local preferences
            localPrefs.savePartnerProfile(partner)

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

    private fun jsonToUserModel(json: JSONObject): UserModel {
        val symptomsList = mutableListOf<String>()
        val symptomsArray = json.optJSONArray("symptoms")
        if (symptomsArray != null) {
            for (i in 0 until symptomsArray.length()) {
                symptomsList.add(symptomsArray.getString(i))
            }
        }
        val partnerUidStr = json.optString("partnerUid", "")
        val partnerUid = if (partnerUidStr.isEmpty()) null else partnerUidStr
        return UserModel(
            uid = json.optString("uid", ""),
            email = json.optString("email", ""),
            displayName = json.optString("displayName", ""),
            role = json.optString("role", ""),
            partnerUid = partnerUid,
            linkCode = json.optString("linkCode", ""),
            lastPeriodDateStr = json.optString("lastPeriodDateStr", ""),
            cycleLength = json.optInt("cycleLength", 28),
            periodLength = json.optInt("periodLength", 5),
            currentMood = json.optString("currentMood", ""),
            symptoms = symptomsList,
            lastUpdated = json.optLong("lastUpdated", 0L)
        )
    }
}
