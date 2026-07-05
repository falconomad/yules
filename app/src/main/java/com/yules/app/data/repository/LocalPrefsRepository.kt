package com.yules.app.data.repository

import android.content.Context
import android.content.SharedPreferences
import com.yules.app.data.model.UserModel
import dagger.hilt.android.qualifiers.ApplicationContext
import org.json.JSONArray
import org.json.JSONObject
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class LocalPrefsRepository @Inject constructor(
    @ApplicationContext private val context: Context
) {
    private val prefs: SharedPreferences = context.getSharedPreferences("couple_cycle_prefs", Context.MODE_PRIVATE)

    companion object {
        private const val KEY_USER_PROFILE = "user_profile"
        private const val KEY_PARTNER_PROFILE = "partner_profile"
        private const val KEY_GOOGLE_ACCOUNT_EMAIL = "google_account_email"
        private const val KEY_GOOGLE_ACCOUNT_NAME = "google_account_name"
        private const val KEY_DRIVE_FILE_ID = "drive_file_id"
        private const val KEY_PARTNER_DRIVE_FILE_ID = "partner_drive_file_id"
    }

    fun saveUserProfile(user: UserModel?) {
        if (user == null) {
            prefs.edit().remove(KEY_USER_PROFILE).apply()
            return
        }
        val json = userModelToJson(user)
        prefs.edit().putString(KEY_USER_PROFILE, json.toString()).apply()
    }

    fun getUserProfile(): UserModel? {
        val jsonStr = prefs.getString(KEY_USER_PROFILE, null) ?: return null
        return try {
            jsonToUserModel(JSONObject(jsonStr))
        } catch (e: Exception) {
            null
        }
    }

    fun savePartnerProfile(partner: UserModel?) {
        if (partner == null) {
            prefs.edit().remove(KEY_PARTNER_PROFILE).apply()
            return
        }
        val json = userModelToJson(partner)
        prefs.edit().putString(KEY_PARTNER_PROFILE, json.toString()).apply()
    }

    fun getPartnerProfile(): UserModel? {
        val jsonStr = prefs.getString(KEY_PARTNER_PROFILE, null) ?: return null
        return try {
            jsonToUserModel(JSONObject(jsonStr))
        } catch (e: Exception) {
            null
        }
    }

    fun saveGoogleAccountInfo(email: String?, name: String?) {
        prefs.edit()
            .putString(KEY_GOOGLE_ACCOUNT_EMAIL, email)
            .putString(KEY_GOOGLE_ACCOUNT_NAME, name)
            .apply()
    }

    fun getGoogleAccountEmail(): String? = prefs.getString(KEY_GOOGLE_ACCOUNT_EMAIL, null)
    fun getGoogleAccountName(): String? = prefs.getString(KEY_GOOGLE_ACCOUNT_NAME, null)

    fun saveDriveFileId(fileId: String?) {
        prefs.edit().putString(KEY_DRIVE_FILE_ID, fileId).apply()
    }

    fun getDriveFileId(): String? = prefs.getString(KEY_DRIVE_FILE_ID, null)

    fun savePartnerDriveFileId(fileId: String?) {
        prefs.edit().putString(KEY_PARTNER_DRIVE_FILE_ID, fileId).apply()
    }

    fun getPartnerDriveFileId(): String? = prefs.getString(KEY_PARTNER_DRIVE_FILE_ID, null)

    fun clearAll() {
        prefs.edit().clear().apply()
    }

    // JSON mapping helpers
    private fun userModelToJson(user: UserModel): JSONObject {
        val json = JSONObject()
        json.put("uid", user.uid)
        json.put("email", user.email)
        json.put("displayName", user.displayName)
        json.put("role", user.role)
        json.put("partnerUid", user.partnerUid ?: "")
        json.put("linkCode", user.linkCode)
        json.put("lastPeriodDateStr", user.lastPeriodDateStr)
        json.put("cycleLength", user.cycleLength)
        json.put("periodLength", user.periodLength)
        json.put("currentMood", user.currentMood)
        
        val symptomsArray = JSONArray()
        user.symptoms.forEach { symptomsArray.put(it) }
        json.put("symptoms", symptomsArray)
        json.put("lastUpdated", user.lastUpdated)
        return json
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
