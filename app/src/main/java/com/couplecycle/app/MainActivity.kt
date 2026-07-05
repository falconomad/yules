package com.couplecycle.app

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.viewModels
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import com.couplecycle.app.ui.screens.CycleTrackerScreen
import com.couplecycle.app.ui.screens.OnboardingScreen
import com.couplecycle.app.ui.screens.PartnerDashboardScreen
import com.couplecycle.app.ui.theme.CoupleCycleTheme
import com.couplecycle.app.ui.viewmodel.MainViewModel
import dagger.hilt.android.AndroidEntryPoint

@AndroidEntryPoint
class MainActivity : ComponentActivity() {

    private val viewModel: MainViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        
        setContent {
            CoupleCycleTheme {
                Surface(
                    modifier = Modifier.fillMaxSize(),
                    color = MaterialTheme.colorScheme.background
                ) {
                    val firebaseUser by viewModel.currentUser.collectAsState()
                    val userProfile by viewModel.userProfile.collectAsState()
                    val partnerProfile by viewModel.partnerProfile.collectAsState()
                    val loading by viewModel.loading.collectAsState()
                    val linkError by viewModel.linkError.collectAsState()

                    when {
                        firebaseUser == null -> {
                            // Render Onboarding (Sign-In phase)
                            OnboardingScreen(
                                userProfile = null,
                                loading = loading,
                                linkError = null,
                                onGoogleSignInClicked = {
                                    // Bypass/Mock trigger for testing
                                    viewModel.handleGoogleSignInSuccess(
                                        uid = "mock_tracker_id_101",
                                        email = "test.tracker@example.com",
                                        displayName = "Alice"
                                    )
                                },
                                onRoleSelected = {},
                                onLinkCodeSubmitted = {},
                                onSignOutClicked = {}
                            )
                        }
                        userProfile == null -> {
                            // Loading profile
                            Box(
                                modifier = Modifier.fillMaxSize(),
                                contentAlignment = Alignment.Center
                            ) {
                                CircularProgressIndicator()
                            }
                        }
                        userProfile?.role.isNullOrEmpty() || userProfile?.partnerUid.isNullOrEmpty() -> {
                            // Onboarding (Role selection & Linking phase)
                            OnboardingScreen(
                                userProfile = userProfile,
                                loading = loading,
                                linkError = linkError,
                                onGoogleSignInClicked = {},
                                onRoleSelected = { role ->
                                    viewModel.selectRole(role)
                                    // Set default values for cycle metrics when selecting Tracker role
                                    if (role == "TRACKER") {
                                        viewModel.saveCycleMetrics(
                                            lastPeriodDate = java.time.LocalDate.now().minusDays(10),
                                            cycleLength = 28,
                                            periodLength = 5
                                        )
                                    }
                                },
                                onLinkCodeSubmitted = { code ->
                                    viewModel.linkPartner(code)
                                },
                                onSignOutClicked = {
                                    viewModel.signOut()
                                }
                            )
                        }
                        userProfile?.role == "TRACKER" -> {
                            // Cycle Tracker Screen
                            CycleTrackerScreen(
                                userProfile = userProfile!!,
                                partnerProfile = partnerProfile,
                                onSaveCycleSettings = { date, cycleLen, periodLen ->
                                    viewModel.saveCycleMetrics(date, cycleLen, periodLen)
                                },
                                onSaveDailyLog = { mood, symptoms ->
                                    viewModel.logMood(mood, symptoms)
                                },
                                onUnlinkClicked = {
                                    viewModel.unlinkPartner()
                                },
                                onSignOutClicked = {
                                    viewModel.signOut()
                                }
                            )
                        }
                        userProfile?.role == "PARTNER" -> {
                            // Partner Dashboard Screen
                            PartnerDashboardScreen(
                                userProfile = userProfile!!,
                                partnerProfile = partnerProfile,
                                onUnlinkClicked = {
                                    viewModel.unlinkPartner()
                                },
                                onSignOutClicked = {
                                    viewModel.signOut()
                                }
                            )
                        }
                    }
                }
            }
        }
    }
}
