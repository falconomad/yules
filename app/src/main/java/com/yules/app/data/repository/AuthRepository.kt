package com.yules.app.data.repository

import android.content.Context
import com.google.android.gms.auth.api.signin.GoogleSignIn
import com.google.android.gms.auth.api.signin.GoogleSignInAccount
import com.google.android.gms.auth.api.signin.GoogleSignInOptions
import com.google.android.gms.common.api.Scope
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class AuthRepository @Inject constructor(
    @ApplicationContext private val context: Context,
    private val localPrefs: LocalPrefsRepository
) {
    private val _currentUser = MutableStateFlow<GoogleSignInAccount?>(GoogleSignIn.getLastSignedInAccount(context))
    val currentUser: StateFlow<GoogleSignInAccount?> = _currentUser

    val isLoggedIn: Boolean
        get() = _currentUser.value != null

    val currentUid: String?
        get() = _currentUser.value?.id

    fun signOut() {
        val gso = GoogleSignInOptions.Builder(GoogleSignInOptions.DEFAULT_SIGN_IN)
            .requestEmail()
            .requestScopes(Scope("https://www.googleapis.com/auth/drive.file"))
            .build()
        GoogleSignIn.getClient(context, gso).signOut().addOnCompleteListener {
            _currentUser.value = null
            localPrefs.clearAll()
        }
    }

    fun handleSignInSuccess(account: GoogleSignInAccount) {
        _currentUser.value = account
        localPrefs.saveGoogleAccountInfo(account.email, account.displayName)
    }
}
