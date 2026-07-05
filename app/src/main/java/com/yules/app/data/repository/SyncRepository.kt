package com.yules.app.data.repository

import android.content.Context
import android.util.Log
import com.yules.app.data.model.UserModel
import com.yules.app.data.network.GoogleDriveHelper
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.launch
import org.json.JSONObject
import java.time.LocalDate
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class SyncRepository @Inject constructor(
    @ApplicationContext private val context: Context,
    private val localPrefs: LocalPrefsRepository,
    private val googleDriveHelper: GoogleDriveHelper,
    private val authRepository: AuthRepository
) {
    private val scope = CoroutineScope(Dispatchers.IO + SupervisorJob())
    
    private val _userProfileFlow = MutableStateFlow<UserModel?>(localPrefs.getUserProfile())
    val userProfileFlow = _userProfileFlow.asStateFlow()

    private val _partnerProfileFlow = MutableStateFlow<UserModel?>(localPrefs.getPartnerProfile())
    val partnerProfileFlow = _partnerProfileFlow.asStateFlow()

    private var pollingJob: kotlinx.coroutines.Job? = null

    init {
        // Sync flows with local preferences on launch
        scope.launch {
            authRepository.currentUser.collect { account ->
                if (account == null) {
                    _userProfileFlow.value = null
                    _partnerProfileFlow.value = null
                    stopPolling()
                } else {
                    val profile = localPrefs.getUserProfile() ?: UserModel(
                        uid = account.id ?: "",
                        email = account.email ?: "",
                        displayName = account.displayName ?: "",
                        linkCode = account.email ?: "" // Using email as linkCode
                    )
                    localPrefs.saveUserProfile(profile)
                    _userProfileFlow.value = profile
                    
                    val partner = localPrefs.getPartnerProfile()
                    _partnerProfileFlow.value = partner
                    
                    if (profile.partnerUid != null) {
                        startPolling()
                    }
                }
            }
        }
    }

    fun observeUser(uid: String): Flow<UserModel?> {
        val currentUid = authRepository.currentUid
        val profile = _userProfileFlow.value
        return if (uid == currentUid) {
            _userProfileFlow
        } else if (profile != null && uid == profile.partnerUid) {
            startPolling()
            _partnerProfileFlow
        } else {
            flowOf(null)
        }
    }

    suspend fun initializeUserProfile(uid: String, email: String, displayName: String): UserModel {
        var profile = localPrefs.getUserProfile()
        if (profile == null || profile.uid != uid) {
            profile = UserModel(
                uid = uid,
                email = email,
                displayName = displayName,
                linkCode = email
            )
            localPrefs.saveUserProfile(profile)
            _userProfileFlow.value = profile
        }
        return profile
    }

    suspend fun setUserRole(uid: String, role: String) {
        val currentProfile = _userProfileFlow.value ?: return
        val updated = currentProfile.copy(role = role)
        saveAndUploadProfile(updated)
    }

    suspend fun updateCycleMetrics(
        uid: String,
        lastPeriodDate: LocalDate,
        cycleLength: Int,
        periodLength: Int
    ) {
        val currentProfile = _userProfileFlow.value ?: return
        val updated = currentProfile.copy(
            lastPeriodDateStr = lastPeriodDate.toString(),
            cycleLength = cycleLength,
            periodLength = periodLength,
            lastUpdated = System.currentTimeMillis()
        )
        saveAndUploadProfile(updated)
    }

    suspend fun logMoodAndSymptoms(
        uid: String,
        mood: String,
        symptoms: List<String>
    ) {
        val currentProfile = _userProfileFlow.value ?: return
        val updated = currentProfile.copy(
            currentMood = mood,
            symptoms = symptoms,
            lastUpdated = System.currentTimeMillis()
        )
        saveAndUploadProfile(updated)
    }

    suspend fun linkPartners(currentUid: String, enteredEmail: String): Boolean {
        val profile = _userProfileFlow.value ?: return false
        val cleanEmail = enteredEmail.trim().lowercase()
        
        if (cleanEmail == profile.email.lowercase()) {
            return false // Can't link to yourself
        }

        // If current role is Tracker, we share our file with the partner's email
        if (profile.role == "TRACKER") {
            val fileName = "couplecycle_data_${profile.email}.json"
            var fileId = localPrefs.getDriveFileId()
            
            if (fileId == null) {
                fileId = googleDriveHelper.findFile(fileName)
            }
            
            val content = userModelToJson(profile).toString()
            if (fileId == null) {
                fileId = googleDriveHelper.createFile(fileName, content)
            } else {
                googleDriveHelper.updateFile(fileId, content)
            }
            
            if (fileId == null) {
                Log.e("SyncRepository", "Failed to create tracker file on Google Drive for sharing")
                return false
            }
            localPrefs.saveDriveFileId(fileId)
            
            val shareSuccess = googleDriveHelper.shareFile(fileId, cleanEmail)
            if (!shareSuccess) {
                Log.e("SyncRepository", "Failed to share file with $cleanEmail")
                return false
            }

            val updated = profile.copy(partnerUid = cleanEmail)
            saveAndUploadProfile(updated)
            startPolling()
            return true
        } else if (profile.role == "PARTNER") {
            val targetFileName = "couplecycle_data_$cleanEmail.json"
            val partnerFileId = googleDriveHelper.findFile(targetFileName)
            
            if (partnerFileId == null) {
                Log.e("SyncRepository", "Tracker file $targetFileName not found on Google Drive")
                return false
            }
            localPrefs.savePartnerDriveFileId(partnerFileId)

            val partnerContent = googleDriveHelper.downloadFile(partnerFileId) ?: return false
            val partnerJson = JSONObject(partnerContent)
            val partnerProfile = jsonToUserModel(partnerJson)

            localPrefs.savePartnerProfile(partnerProfile)
            _partnerProfileFlow.value = partnerProfile

            val updated = profile.copy(partnerUid = cleanEmail)
            saveAndUploadProfile(updated)
            startPolling()
            return true
        }
        
        return false
    }

    suspend fun unlinkPartners(currentUid: String, partnerUid: String) {
        val profile = _userProfileFlow.value ?: return
        val updated = profile.copy(partnerUid = null)
        localPrefs.savePartnerProfile(null)
        localPrefs.savePartnerDriveFileId(null)
        _partnerProfileFlow.value = null
        saveAndUploadProfile(updated)
        stopPolling()
    }

    private suspend fun saveAndUploadProfile(user: UserModel) {
        localPrefs.saveUserProfile(user)
        _userProfileFlow.value = user

        if (user.role == "TRACKER") {
            scope.launch {
                val fileName = "couplecycle_data_${user.email}.json"
                var fileId = localPrefs.getDriveFileId()
                val content = userModelToJson(user).toString()

                if (fileId == null) {
                    fileId = googleDriveHelper.findFile(fileName)
                }

                if (fileId == null) {
                    fileId = googleDriveHelper.createFile(fileName, content)
                } else {
                    googleDriveHelper.updateFile(fileId, content)
                }
                
                if (fileId != null) {
                    localPrefs.saveDriveFileId(fileId)
                    if (!user.partnerUid.isNullOrEmpty()) {
                        googleDriveHelper.shareFile(fileId, user.partnerUid)
                    }
                }
            }
        }
    }

    private fun startPolling() {
        if (pollingJob != null && pollingJob?.isActive == true) return
        pollingJob = scope.launch {
            while (true) {
                try {
                    val profile = _userProfileFlow.value
                    if (profile?.partnerUid != null) {
                        if (profile.role == "PARTNER") {
                            var partnerFileId = localPrefs.getPartnerDriveFileId()
                            if (partnerFileId == null) {
                                val targetFileName = "couplecycle_data_${profile.partnerUid}.json"
                                partnerFileId = googleDriveHelper.findFile(targetFileName)
                            }
                            if (partnerFileId != null) {
                                localPrefs.savePartnerDriveFileId(partnerFileId)
                                val content = googleDriveHelper.downloadFile(partnerFileId)
                                if (content != null) {
                                    val partnerProfile = jsonToUserModel(JSONObject(content))
                                    localPrefs.savePartnerProfile(partnerProfile)
                                    _partnerProfileFlow.value = partnerProfile
                                }
                            }
                        }
                    }
                } catch (e: Exception) {
                    Log.e("SyncRepository", "Error in polling loop", e)
                }
                delay(15000)
            }
        }
    }

    private fun stopPolling() {
        pollingJob?.cancel()
        pollingJob = null
    }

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
        
        val symptomsArray = org.json.JSONArray()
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
