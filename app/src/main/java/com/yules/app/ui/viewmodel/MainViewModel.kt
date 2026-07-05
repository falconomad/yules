package com.yules.app.ui.viewmodel

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.yules.app.data.model.UserModel
import com.yules.app.data.repository.AuthRepository
import com.yules.app.data.repository.SyncRepository
import com.google.android.gms.auth.api.signin.GoogleSignInAccount
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import java.time.LocalDate
import javax.inject.Inject

@HiltViewModel
class MainViewModel @Inject constructor(
    private val authRepository: AuthRepository,
    private val syncRepository: SyncRepository
) : ViewModel() {

    val currentUser = authRepository.currentUser

    // Observe current user's profile dynamically when logged in
    @OptIn(ExperimentalCoroutinesApi::class)
    val userProfile: StateFlow<UserModel?> = currentUser
        .flatMapLatest { firebaseUser ->
            if (firebaseUser != null) {
                syncRepository.observeUser(firebaseUser.id ?: "")
            } else {
                flowOf(null)
            }
        }
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), null)

    // Observe partner's profile dynamically when partnerUid is available
    @OptIn(ExperimentalCoroutinesApi::class)
    val partnerProfile: StateFlow<UserModel?> = userProfile
        .flatMapLatest { profile ->
            val partnerUid = profile?.partnerUid
            if (partnerUid != null) {
                syncRepository.observeUser(partnerUid)
            } else {
                flowOf(null)
            }
        }
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), null)

    private val _loading = MutableStateFlow(false)
    val loading: StateFlow<Boolean> = _loading.asStateFlow()

    private val _linkError = MutableStateFlow<String?>(null)
    val linkError: StateFlow<String?> = _linkError.asStateFlow()

    fun handleGoogleSignInSuccess(account: GoogleSignInAccount) {
        viewModelScope.launch {
            _loading.value = true
            authRepository.handleSignInSuccess(account)
            syncRepository.initializeUserProfile(
                uid = account.id ?: "",
                email = account.email ?: "",
                displayName = account.displayName ?: ""
            )
            _loading.value = false
        }
    }

    fun selectRole(role: String) {
        val uid = authRepository.currentUid ?: return
        viewModelScope.launch {
            syncRepository.setUserRole(uid, role)
        }
    }

    fun linkPartner(code: String) {
        val uid = authRepository.currentUid ?: return
        viewModelScope.launch {
            _loading.value = true
            _linkError.value = null
            val success = syncRepository.linkPartners(uid, code)
            if (!success) {
                _linkError.value = "Invalid or expired link code. Please check and try again."
            }
            _loading.value = false
        }
    }

    fun unlinkPartner() {
        val uid = authRepository.currentUid ?: return
        val partnerUid = userProfile.value?.partnerUid ?: return
        viewModelScope.launch {
            syncRepository.unlinkPartners(uid, partnerUid)
        }
    }

    fun saveCycleMetrics(lastPeriodDate: LocalDate, cycleLength: Int, periodLength: Int) {
        val uid = authRepository.currentUid ?: return
        viewModelScope.launch {
            syncRepository.updateCycleMetrics(uid, lastPeriodDate, cycleLength, periodLength)
        }
    }

    fun logMood(mood: String, symptoms: List<String>) {
        val uid = authRepository.currentUid ?: return
        viewModelScope.launch {
            syncRepository.logMoodAndSymptoms(uid, mood, symptoms)
        }
    }

    fun signOut() {
        authRepository.signOut()
    }
}
