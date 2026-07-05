package com.couplecycle.app.data.repository

import com.couplecycle.app.data.model.UserModel
import com.google.firebase.firestore.FirebaseFirestore
import com.google.firebase.firestore.ListenerRegistration
import kotlinx.coroutines.channels.awaitClose
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.callbackFlow
import kotlinx.coroutines.tasks.await
import java.time.LocalDate
import javax.inject.Inject
import javax.inject.Singleton
import kotlin.random.Random

@Singleton
class SyncRepository @Inject constructor() {
    private val firestore = FirebaseFirestore.getInstance()
    private val usersCollection = firestore.collection("users")

    /**
     * Listens to real-time updates for a specific user's document in Firestore.
     */
    fun observeUser(uid: String): Flow<UserModel?> = callbackFlow {
        val listenerRegistration: ListenerRegistration = usersCollection.document(uid)
            .addSnapshotListener { snapshot, error ->
                if (error != null) {
                    close(error)
                    return@addSnapshotListener
                }
                val user = snapshot?.toObject(UserModel::class.java)
                trySend(user)
            }
        awaitClose { listenerRegistration.remove() }
    }

    /**
     * Initializes a user profile in Firestore if it doesn't exist, generating a unique link code.
     */
    suspend fun initializeUserProfile(uid: String, email: String, displayName: String): UserModel {
        val documentRef = usersCollection.document(uid)
        val snapshot = documentRef.get().await()
        
        if (snapshot.exists()) {
            return snapshot.toObject(UserModel::class.java)!!
        }

        // Generate a random 6-character alphanumeric link code
        val allowedChars = ('A'..'Z') + ('0'..'9')
        var code = ""
        var isUnique = false
        while (!isUnique) {
            code = (1..6)
                .map { allowedChars.random() }
                .joinToString("")
            // Verify link code is unique in Firestore
            val existingCodes = usersCollection.whereEqualTo("linkCode", code).get().await()
            if (existingCodes.isEmpty) {
                isUnique = true
            }
        }

        val newUser = UserModel(
            uid = uid,
            email = email,
            displayName = displayName,
            linkCode = code
        )
        
        documentRef.set(newUser).await()
        return newUser
    }

    /**
     * Set the user's role ("TRACKER" or "PARTNER")
     */
    suspend fun setUserRole(uid: String, role: String) {
        usersCollection.document(uid).update("role", role).await()
    }

    /**
     * Logs cycle dates and details (for TRACKER role)
     */
    suspend fun updateCycleMetrics(
        uid: String,
        lastPeriodDate: LocalDate,
        cycleLength: Int,
        periodLength: Int
    ) {
        usersCollection.document(uid).update(
            mapOf(
                "lastPeriodDateStr" to lastPeriodDate.toString(),
                "cycleLength" to cycleLength,
                "periodLength" to periodLength,
                "lastUpdated" to System.currentTimeMillis()
            )
        ).await()
    }

    /**
     * Log current mood and symptoms
     */
    suspend fun logMoodAndSymptoms(
        uid: String,
        mood: String,
        symptoms: List<String>
    ) {
        usersCollection.document(uid).update(
            mapOf(
                "currentMood" to mood,
                "symptoms" to symptoms,
                "lastUpdated" to System.currentTimeMillis()
            )
        ).await()
    }

    /**
     * Connects two partners using the tracker's or partner's link code.
     * Searches for the user owning the linkCode and links both documents.
     */
    suspend fun linkPartners(currentUid: String, enteredCode: String): Boolean {
        val querySnapshot = usersCollection.whereEqualTo("linkCode", enteredCode.uppercase()).get().await()
        if (querySnapshot.isEmpty) {
            return false // Code not found
        }

        val targetUserDoc = querySnapshot.documents.first()
        val targetUid = targetUserDoc.id
        
        if (targetUid == currentUid) {
            return false // Can't link to yourself
        }

        // Setup bi-directional link
        firestore.runTransaction { transaction ->
            val currentUserRef = usersCollection.document(currentUid)
            val targetUserRef = usersCollection.document(targetUid)

            transaction.update(currentUserRef, "partnerUid", targetUid)
            transaction.update(targetUserRef, "partnerUid", currentUid)
        }.await()

        return true
    }

    /**
     * Disconnects from current partner
     */
    suspend fun unlinkPartners(currentUid: String, partnerUid: String) {
        firestore.runTransaction { transaction ->
            val currentUserRef = usersCollection.document(currentUid)
            val partnerUserRef = usersCollection.document(partnerUid)

            transaction.update(currentUserRef, "partnerUid", null)
            transaction.update(partnerUserRef, "partnerUid", null)
        }.await()
    }
}
