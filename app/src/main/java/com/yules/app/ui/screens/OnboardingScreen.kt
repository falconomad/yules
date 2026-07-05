package com.yules.app.ui.screens

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.*
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AccountCircle
import androidx.compose.material.icons.filled.Info
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.yules.app.data.model.UserModel

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun OnboardingScreen(
    userProfile: UserModel?,
    loading: Boolean,
    linkError: String?,
    onGoogleSignInClicked: () -> Unit,
    onRoleSelected: (String) -> Unit,
    onLinkCodeSubmitted: (String) -> Unit,
    onSignOutClicked: () -> Unit
) {
    // Playful bobbing animation for the logo
    val infiniteTransition = rememberInfiniteTransition(label = "bobbing")
    val translateY by infiniteTransition.animateFloat(
        initialValue = 0f,
        targetValue = -12f,
        animationSpec = infiniteRepeatable(
            animation = tween(1800, easing = EaseInOutSine),
            repeatMode = RepeatMode.Reverse
        ),
        label = "translateY"
    )
    val rotationY by infiniteTransition.animateFloat(
        initialValue = -1f,
        targetValue = 1.5f,
        animationSpec = infiniteRepeatable(
            animation = tween(1750, easing = EaseInOutSine),
            repeatMode = RepeatMode.Reverse
        ),
        label = "rotation"
    )

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color(0xFFFDF8F9)) // Soft surface background
    ) {
        // Decorative background elements (soft radial circles)
        Box(
            modifier = Modifier
                .align(Alignment.TopEnd)
                .offset(x = 50.dp, y = (-50).dp)
                .size(256.dp)
                .background(Color(0xFFB0004A).copy(alpha = 0.05f), RoundedCornerShape(128.dp))
        )
        Box(
            modifier = Modifier
                .align(Alignment.BottomStart)
                .offset(x = (-60).dp, y = 60.dp)
                .size(320.dp)
                .background(Color(0xFF9A25AE).copy(alpha = 0.05f), RoundedCornerShape(160.dp))
        )

        Column(
            modifier = Modifier
                .fillMaxWidth()
                .align(Alignment.Center)
                .padding(horizontal = 28.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center
        ) {
            if (userProfile == null) {
                // Logo Section - Animated with a playful bobbing effect
                Box(
                    modifier = Modifier
                        .padding(bottom = 32.dp)
                        .graphicsLayer {
                            translationY = translateY
                            rotationZ = rotationY
                        },
                    contentAlignment = Alignment.Center
                ) {
                    Image(
                        painter = painterResource(id = com.yules.app.R.drawable.yules_logo),
                        contentDescription = "yules playful cartoon logo",
                        modifier = Modifier.size(320.dp)
                    )
                }
                Text(
                    text = "Synchronize your lives,\none cute cycle at a time.",
                    style = MaterialTheme.typography.bodyLarge.copy(
                        color = Color(0xFF5A4044),
                        fontSize = 16.sp,
                        lineHeight = 24.sp
                    ),
                    textAlign = TextAlign.Center,
                    modifier = Modifier.padding(bottom = 32.dp)
                )

                // Actions Section - Bubbly Card
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(bottom = 10.dp) // Space for offset shadow
                        .background(Color(0xFFF8D0DC), RoundedCornerShape(40.dp)) // Flat shadow layer
                        .offset(y = (-10).dp) // Offset card upward
                        .background(Color.White, RoundedCornerShape(40.dp)) // Card background
                        .border(3.dp, Color(0xFFFCE4EC), RoundedCornerShape(40.dp)) // Card border
                        .padding(24.dp)
                ) {
                    // Google Sign-in Button - Bubbly & Modern
                    val buttonOffset = if (loading) 0.dp else (-4).dp
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(56.dp)
                            .background(Color(0x1A000000), RoundedCornerShape(16.dp)) // Button shadow layer
                            .offset(y = buttonOffset) // Offset button upward when not pressed
                            .background(Color(0xFFB0004A), RoundedCornerShape(16.dp)) // Button background
                            .clickable(enabled = !loading, onClick = onGoogleSignInClicked)
                            .padding(horizontal = 16.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        if (loading) {
                            CircularProgressIndicator(color = Color.White)
                        } else {
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.Center
                            ) {
                                Icon(
                                    imageVector = Icons.Default.AccountCircle,
                                    contentDescription = null,
                                    tint = Color.White,
                                    modifier = Modifier.size(24.dp)
                                )
                                Spacer(modifier = Modifier.width(16.dp))
                                Text(
                                    text = "Continue with Google",
                                    color = Color.White,
                                    fontSize = 14.sp,
                                    fontWeight = FontWeight.Bold
                                )
                            }
                        }
                    }
                }
            } else if (userProfile.role.isEmpty()) {
                // Phase 2: Role Selection
                Text(
                    text = "Choose your role",
                    style = MaterialTheme.typography.headlineMedium.copy(fontWeight = FontWeight.Bold),
                    modifier = Modifier.padding(bottom = 24.dp)
                )

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(16.dp)
                ) {
                    Card(
                        modifier = Modifier
                            .weight(1f)
                            .height(180.dp)
                            .clickable { onRoleSelected("TRACKER") },
                        shape = RoundedCornerShape(24.dp),
                        colors = CardDefaults.cardColors(
                            containerColor = MaterialTheme.colorScheme.primary.copy(alpha = 0.15f)
                        )
                    ) {
                        Column(
                            modifier = Modifier
                                .fillMaxSize()
                                .padding(16.dp),
                            verticalArrangement = Arrangement.Center,
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            Text(text = "🌸", fontSize = 40.sp)
                            Spacer(modifier = Modifier.height(12.dp))
                            Text(
                                text = "Track My Cycle",
                                fontWeight = FontWeight.Bold,
                                color = MaterialTheme.colorScheme.primary,
                                textAlign = TextAlign.Center
                            )
                        }
                    }

                    Card(
                        modifier = Modifier
                            .weight(1f)
                            .height(180.dp)
                            .clickable { onRoleSelected("PARTNER") },
                        shape = RoundedCornerShape(24.dp),
                        colors = CardDefaults.cardColors(
                            containerColor = MaterialTheme.colorScheme.secondary.copy(alpha = 0.15f)
                        )
                    ) {
                        Column(
                            modifier = Modifier
                                .fillMaxSize()
                                .padding(16.dp),
                            verticalArrangement = Arrangement.Center,
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            Text(text = "🛡️", fontSize = 40.sp)
                            Spacer(modifier = Modifier.height(12.dp))
                            Text(
                                text = "Support & Observe",
                                fontWeight = FontWeight.Bold,
                                color = MaterialTheme.colorScheme.secondary,
                                textAlign = TextAlign.Center
                            )
                        }
                    }
                }
                
                Spacer(modifier = Modifier.height(32.dp))
                
                TextButton(onClick = onSignOutClicked) {
                    Text(text = "Sign out", color = MaterialTheme.colorScheme.onBackground.copy(alpha = 0.5f))
                }

            } else {
                // Phase 3: Linking Partners
                Text(
                    text = "Connect with your partner",
                    style = MaterialTheme.typography.headlineMedium.copy(fontWeight = FontWeight.Bold),
                    modifier = Modifier.padding(bottom = 12.dp)
                )

                Text(
                    text = if (userProfile.role == "TRACKER") {
                        "Share your email with your partner, or enter theirs below."
                    } else {
                        "Enter your partner's tracker email to sync their cycle stats."
                    },
                    style = MaterialTheme.typography.bodyMedium,
                    textAlign = TextAlign.Center,
                    modifier = Modifier.padding(bottom = 24.dp)
                )

                // If Tracker, show their own email
                if (userProfile.role == "TRACKER") {
                    Card(
                        shape = RoundedCornerShape(16.dp),
                        colors = CardDefaults.cardColors(
                            containerColor = MaterialTheme.colorScheme.surfaceVariant
                        ),
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(bottom = 24.dp)
                    ) {
                        Column(
                            modifier = Modifier.padding(16.dp),
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            Text(
                                text = "YOUR SHARING EMAIL",
                                style = MaterialTheme.typography.labelMedium,
                                color = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.6f)
                            )
                            Spacer(modifier = Modifier.height(4.dp))
                            Text(
                                text = userProfile.email,
                                style = MaterialTheme.typography.titleLarge.copy(
                                    fontWeight = FontWeight.Bold,
                                    color = MaterialTheme.colorScheme.primary
                                )
                            )
                        }
                    }
                }

                var codeInput by remember { mutableStateOf("") }

                OutlinedTextField(
                    value = codeInput,
                    onValueChange = { codeInput = it.lowercase() },
                    label = { Text("Enter Partner's Email") },
                    placeholder = { Text("E.g. partner@gmail.com") },
                    shape = RoundedCornerShape(16.dp),
                    modifier = Modifier.fillMaxWidth(),
                    singleLine = true
                )

                AnimatedVisibility(visible = linkError != null) {
                    Text(
                        text = linkError ?: "",
                        color = MaterialTheme.colorScheme.error,
                        style = MaterialTheme.typography.bodyMedium,
                        modifier = Modifier.padding(top = 8.dp)
                    )
                }

                Spacer(modifier = Modifier.height(24.dp))

                Button(
                    onClick = { if (codeInput.isNotEmpty()) onLinkCodeSubmitted(codeInput) },
                    shape = RoundedCornerShape(16.dp),
                    enabled = codeInput.isNotEmpty() && !loading,
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(56.dp)
                ) {
                    if (loading) {
                        CircularProgressIndicator(color = MaterialTheme.colorScheme.onPrimary)
                    } else {
                        Text("Connect", style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold))
                    }
                }

                Spacer(modifier = Modifier.height(32.dp))

                TextButton(onClick = onSignOutClicked) {
                    Text(text = "Sign out", color = MaterialTheme.colorScheme.onBackground.copy(alpha = 0.5f))
                }
            }
        }
    }
}
