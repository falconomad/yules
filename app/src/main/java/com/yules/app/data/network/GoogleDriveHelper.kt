package com.yules.app.data.network

import android.accounts.Account
import android.content.Context
import android.util.Log
import com.yules.app.data.repository.LocalPrefsRepository
import com.google.android.gms.auth.GoogleAuthUtil
import com.google.android.gms.auth.api.signin.GoogleSignIn
import dagger.hilt.android.qualifiers.ApplicationContext
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONObject
import java.io.IOException
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class GoogleDriveHelper @Inject constructor(
    @ApplicationContext private val context: Context,
    private val localPrefs: LocalPrefsRepository
) {
    private val client = OkHttpClient()
    private val jsonMediaType = "application/json; charset=utf-8".toMediaType()

    companion object {
        private const val TAG = "GoogleDriveHelper"
        private const val SCOPE = "oauth2:https://www.googleapis.com/auth/drive.file"
        private const val DRIVE_API_URL = "https://www.googleapis.com/drive/v3"
        private const val UPLOAD_API_URL = "https://www.googleapis.com/upload/drive/v3"
    }

    /**
     * Gets the current user's Google Sign-In account.
     */
    private fun getSignedInAccount() = GoogleSignIn.getLastSignedInAccount(context)

    /**
     * Retrieves the OAuth2 token synchronously on a background thread.
     */
    fun getAccessToken(): String? {
        val account = getSignedInAccount() ?: return null
        val googleAccount = account.account ?: Account(account.email ?: return null, "com.google")
        return try {
            GoogleAuthUtil.getToken(context, googleAccount, SCOPE)
        } catch (e: Exception) {
            Log.e(TAG, "Error getting access token", e)
            null
        }
    }

    /**
     * Finds a file by name on Google Drive and returns its ID.
     * Looks for files shared with me as well if supportsAllDrives is true.
     */
    fun findFile(fileName: String): String? {
        val token = getAccessToken() ?: return null
        val query = "name = '$fileName' and trashed = false"
        val url = "$DRIVE_API_URL/files?q=${java.net.URLEncoder.encode(query, "UTF-8")}&spaces=drive&supportsAllDrives=true&includeItemsFromAllDrives=true"

        val request = Request.Builder()
            .url(url)
            .header("Authorization", "Bearer $token")
            .get()
            .build()

        return try {
            client.newCall(request).execute().use { response ->
                if (!response.isSuccessful) {
                    Log.e(TAG, "findFile failure: ${response.code} ${response.message}")
                    return null
                }
                val body = response.body?.string() ?: return null
                val json = JSONObject(body)
                val files = json.optJSONArray("files")
                if (files != null && files.length() > 0) {
                    files.getJSONObject(0).getString("id")
                } else {
                    null
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Exception during findFile", e)
            null
        }
    }

    /**
     * Creates a new JSON file on Google Drive and returns its ID.
     */
    fun createFile(fileName: String, content: String): String? {
        val token = getAccessToken() ?: return null

        // 1. Create file metadata
        val metadataUrl = "$DRIVE_API_URL/files"
        val metadataJson = JSONObject().apply {
            put("name", fileName)
            put("mimeType", "application/json")
        }
        val metadataRequestBody = metadataJson.toString().toRequestBody(jsonMediaType)
        
        val metadataRequest = Request.Builder()
            .url(metadataUrl)
            .header("Authorization", "Bearer $token")
            .post(metadataRequestBody)
            .build()

        val fileId = try {
            client.newCall(metadataRequest).execute().use { response ->
                if (!response.isSuccessful) {
                    Log.e(TAG, "createFile metadata failure: ${response.code} ${response.message}")
                    return null
                }
                val body = response.body?.string() ?: return null
                JSONObject(body).getString("id")
            }
        } catch (e: Exception) {
            Log.e(TAG, "Exception creating metadata", e)
            return null
        }

        // 2. Upload file content to the created file ID
        if (fileId != null) {
            updateFile(fileId, content)
        }
        return fileId
    }

    /**
     * Updates an existing file's media content.
     */
    fun updateFile(fileId: String, content: String): Boolean {
        val token = getAccessToken() ?: return false
        val uploadUrl = "$UPLOAD_API_URL/files/$fileId?uploadType=media"
        val requestBody = content.toRequestBody(jsonMediaType)

        val request = Request.Builder()
            .url(uploadUrl)
            .header("Authorization", "Bearer $token")
            .patch(requestBody)
            .build()

        return try {
            client.newCall(request).execute().use { response ->
                if (!response.isSuccessful) {
                    Log.e(TAG, "updateFile failure: ${response.code} ${response.message}")
                }
                response.isSuccessful
            }
        } catch (e: Exception) {
            Log.e(TAG, "Exception updating file", e)
            false
        }
    }

    /**
     * Shares a Google Drive file with another user's email address as a Reader.
     */
    fun shareFile(fileId: String, partnerEmail: String): Boolean {
        val token = getAccessToken() ?: return false
        val url = "$DRIVE_API_URL/files/$fileId/permissions"
        val permissionJson = JSONObject().apply {
            put("role", "reader")
            put("type", "user")
            put("emailAddress", partnerEmail)
        }
        val requestBody = permissionJson.toString().toRequestBody(jsonMediaType)

        val request = Request.Builder()
            .url(url)
            .header("Authorization", "Bearer $token")
            .post(requestBody)
            .build()

        return try {
            client.newCall(request).execute().use { response ->
                if (!response.isSuccessful) {
                    val errorBody = response.body?.string()
                    Log.e(TAG, "shareFile failure: ${response.code} ${response.message} - $errorBody")
                }
                response.isSuccessful
            }
        } catch (e: Exception) {
            Log.e(TAG, "Exception sharing file", e)
            false
        }
    }

    /**
     * Downloads file content as String.
     */
    fun downloadFile(fileId: String): String? {
        val token = getAccessToken() ?: return null
        val url = "$DRIVE_API_URL/files/$fileId?alt=media"

        val request = Request.Builder()
            .url(url)
            .header("Authorization", "Bearer $token")
            .get()
            .build()

        return try {
            client.newCall(request).execute().use { response ->
                if (!response.isSuccessful) {
                    Log.e(TAG, "downloadFile failure: ${response.code} ${response.message}")
                    return null
                }
                response.body?.string()
            }
        } catch (e: Exception) {
            Log.e(TAG, "Exception downloading file", e)
            null
        }
    }
}
