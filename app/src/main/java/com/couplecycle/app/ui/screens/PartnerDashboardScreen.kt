package com.couplecycle.app.ui.screens

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.couplecycle.app.data.model.UserModel
import com.couplecycle.app.domain.CycleStatus
import com.couplecycle.app.ui.theme.LightSecondary

@Composable
fun PartnerDashboardScreen(
    userProfile: UserModel,
    partnerProfile: UserModel?,
    onUnlinkClicked: () -> Unit,
    onSignOutClicked: () -> Unit
) {
    val scrollState = rememberScrollState()
    val partnerStatus = partnerProfile?.toCycleStatus()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(scrollState)
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        // App Header
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column {
                Text(
                    text = "Hello, ${userProfile.displayName}",
                    style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold)
                )
                Text(
                    text = "Role: Support Partner 🛡️",
                    style = MaterialTheme.typography.bodyMedium.copy(color = MaterialTheme.colorScheme.secondary)
                )
            }
            TextButton(onClick = onSignOutClicked) {
                Text("Sign Out")
            }
        }

        if (partnerProfile == null) {
            // Not connected yet
            Card(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(vertical = 32.dp),
                shape = RoundedCornerShape(24.dp)
            ) {
                Column(
                    modifier = Modifier.padding(24.dp),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Text(text = "🔗", fontSize = 48.sp)
                    Spacer(modifier = Modifier.height(16.dp))
                    Text(
                        text = "Waiting for Connection",
                        style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold)
                    )
                    Spacer(modifier = Modifier.height(8.dp))
                    Text(
                        text = "Ask your partner for their cycle tracking code and enter it under your settings profile to start syncing details.",
                        textAlign = TextAlign.Center,
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    Spacer(modifier = Modifier.height(16.dp))
                    Text(
                        text = "Your connection code: ${userProfile.linkCode}",
                        fontWeight = FontWeight.Bold,
                        color = MaterialTheme.colorScheme.secondary
                    )
                }
            }
        } else {
            // 1. Mood Radar Card (Syncs with Partner's stats)
            Card(
                modifier = Modifier.fillMaxWidth(),
                shape = RoundedCornerShape(28.dp),
                colors = CardDefaults.cardColors(
                    containerColor = getPhaseColor(partnerStatus?.phase).copy(alpha = 0.15f)
                )
            ) {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(24.dp),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Text(
                        text = "${partnerProfile.displayName}'s Status",
                        style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.6f)
                    )
                    Spacer(modifier = Modifier.height(4.dp))
                    Text(
                        text = partnerStatus?.phase?.displayName ?: "No Data Sync Yet",
                        style = MaterialTheme.typography.headlineMedium.copy(
                            color = getPhaseColor(partnerStatus?.phase),
                            fontWeight = FontWeight.ExtraBold
                        )
                    )
                    Spacer(modifier = Modifier.height(8.dp))
                    if (partnerStatus != null) {
                        Text(
                            text = "Cycle Day ${partnerStatus.dayOfCycle} • ${partnerStatus.daysUntilNextPeriod} days until period",
                            style = MaterialTheme.typography.bodyLarge.copy(fontWeight = FontWeight.SemiBold)
                        )
                    }
                }
            }

            // 2. Funny Alert Banner
            if (partnerStatus != null) {
                Card(
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(20.dp),
                    colors = CardDefaults.cardColors(
                        containerColor = getPhaseColor(partnerStatus.phase).copy(alpha = 0.25f)
                    )
                ) {
                    Column(modifier = Modifier.padding(16.dp)) {
                        Text(
                            text = partnerStatus.funnyAlert,
                            style = MaterialTheme.typography.titleMedium.copy(
                                fontWeight = FontWeight.Bold,
                                color = getPhaseColor(partnerStatus.phase)
                            )
                        )
                        Spacer(modifier = Modifier.height(8.dp))
                        Text(
                            text = "Reported Mood today: ${
                                if (partnerProfile.currentMood.isNotEmpty()) "${partnerProfile.currentMood} ${getMoodEmoji(partnerProfile.currentMood)}" 
                                else "Not logged yet"
                            }",
                            style = MaterialTheme.typography.bodyMedium
                        )
                        if (partnerProfile.symptoms.isNotEmpty()) {
                            Text(
                                text = "Symptom check: ${partnerProfile.symptoms.joinToString(", ")}",
                                style = MaterialTheme.typography.bodyMedium,
                                modifier = Modifier.padding(top = 4.dp)
                            )
                        }
                    }
                }
            }

            // 3. Daily Survival Tips
            if (partnerStatus != null) {
                Card(
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(20.dp)
                ) {
                    Column(
                        modifier = Modifier.padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(text = "💡", fontSize = 24.sp)
                            Spacer(modifier = Modifier.width(8.dp))
                            Text(
                                text = "Survival Tip",
                                style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold)
                            )
                        }
                        Text(
                            text = partnerStatus.survivalTip,
                            style = MaterialTheme.typography.bodyLarge,
                            color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.8f)
                        )
                    }
                }
            }

            // 4. Partner Quests (Gamified Actions)
            Card(
                modifier = Modifier.fillMaxWidth(),
                shape = RoundedCornerShape(20.dp)
            ) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    Text(
                        text = "Active Quests ⚔️",
                        style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold)
                    )
                    Text(
                        text = "Perform these tasks to support your partner and earn appreciation points.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )

                    var quest1 by remember { mutableStateOf(false) }
                    var quest2 by remember { mutableStateOf(false) }
                    var quest3 by remember { mutableStateOf(false) }

                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Checkbox(checked = quest1, onCheckedChange = { quest1 = it })
                        Text(
                            text = "☕ Serve a hot beverage / morning tea (+20 XP)",
                            style = MaterialTheme.typography.bodyMedium
                        )
                    }

                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Checkbox(checked = quest2, onCheckedChange = { quest2 = it })
                        Text(
                            text = "🍫 Deliver emergency chocolates/snacks (+50 XP)",
                            style = MaterialTheme.typography.bodyMedium
                        )
                    }

                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Checkbox(checked = quest3, onCheckedChange = { quest3 = it })
                        Text(
                            text = "🧹 Take over kitchen cleanup/chores (+100 XP)",
                            style = MaterialTheme.typography.bodyMedium
                        )
                    }

                    val score = (if (quest1) 20 else 0) + (if (quest2) 50 else 0) + (if (quest3) 100 else 0)
                    AnimatedVisibility(visible = score > 0) {
                        Text(
                            text = "Current Appreciation: $score XP 🔥 You are an amazing partner!",
                            style = MaterialTheme.typography.bodyMedium.copy(
                                fontWeight = FontWeight.Bold,
                                color = MaterialTheme.colorScheme.secondary
                            ),
                            modifier = Modifier.padding(top = 8.dp)
                        )
                    }
                }
            }

            // 5. Connection Settings Card
            Card(
                modifier = Modifier.fillMaxWidth(),
                shape = RoundedCornerShape(20.dp),
                colors = CardDefaults.cardColors(
                    containerColor = MaterialTheme.colorScheme.surfaceVariant
                )
            ) {
                Column(modifier = Modifier.padding(16.dp)) {
                    Text(
                        text = "Connection Status",
                        style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold)
                    )
                    Spacer(modifier = Modifier.height(4.dp))
                    Text(
                        text = "Connected to: ${partnerProfile.displayName} (${partnerProfile.email})",
                        style = MaterialTheme.typography.bodyMedium
                    )
                    Spacer(modifier = Modifier.height(12.dp))
                    Button(
                        onClick = onUnlinkClicked,
                        colors = ButtonDefaults.buttonColors(
                            containerColor = MaterialTheme.colorScheme.error
                        ),
                        shape = RoundedCornerShape(12.dp)
                    ) {
                        Text("Disconnect Partner")
                    }
                }
            }
        }
    }
}

fun getMoodEmoji(mood: String): String {
    return when (mood) {
        "Happy" -> "🌸"
        "Energetic" -> "🔥"
        "Sensitive" -> "☁️"
        "Irritated" -> "⚡"
        "Tired" -> "💤"
        else -> ""
    }
}
