package com.couplecycle.app.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.couplecycle.app.data.model.UserModel
import com.couplecycle.app.domain.CyclePhase
import com.couplecycle.app.domain.CycleStatus
import com.couplecycle.app.ui.theme.*
import java.time.LocalDate
import java.time.format.DateTimeFormatter

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun CycleTrackerScreen(
    userProfile: UserModel,
    partnerProfile: UserModel?,
    onSaveCycleSettings: (LocalDate, Int, Int) -> Unit,
    onSaveDailyLog: (String, List<String>) -> Unit,
    onUnlinkClicked: () -> Unit,
    onSignOutClicked: () -> Unit
) {
    val scrollState = rememberScrollState()
    val status = userProfile.toCycleStatus()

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
                    text = "Welcome, ${userProfile.displayName}",
                    style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold)
                )
                Text(
                    text = "Role: Cycle Tracker",
                    style = MaterialTheme.typography.bodyMedium.copy(color = MaterialTheme.colorScheme.primary)
                )
            }
            TextButton(onClick = onSignOutClicked) {
                Text("Sign Out")
            }
        }

        // 1. Cycle Status Ring / Card
        Card(
            modifier = Modifier.fillMaxWidth(),
            shape = RoundedCornerShape(28.dp),
            colors = CardDefaults.cardColors(
                containerColor = getPhaseColor(status?.phase).copy(alpha = 0.15f)
            )
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(24.dp),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                Text(
                    text = status?.phase?.displayName ?: "No Cycle Logged Yet",
                    style = MaterialTheme.typography.headlineMedium.copy(
                        color = getPhaseColor(status?.phase),
                        fontWeight = FontWeight.ExtraBold
                    )
                )
                Spacer(modifier = Modifier.height(8.dp))
                
                if (status != null) {
                    Text(
                        text = "Day ${status.dayOfCycle} of ${userProfile.cycleLength}",
                        style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold)
                    )
                    Spacer(modifier = Modifier.height(16.dp))
                    Text(
                        text = "${status.daysUntilNextPeriod} days until next period",
                        style = MaterialTheme.typography.bodyLarge.copy(
                            fontWeight = FontWeight.Medium,
                            color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f)
                        )
                    )
                } else {
                    Text(
                        text = "Set your last period date below to start tracking.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }
        }

        // 2. Log Period Parameters
        Card(
            modifier = Modifier.fillMaxWidth(),
            shape = RoundedCornerShape(20.dp)
        ) {
            Column(
                modifier = Modifier.padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Text(
                    text = "Cycle Settings",
                    style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold)
                )

                var selectedDate by remember {
                    mutableStateOf(
                        if (userProfile.lastPeriodDateStr.isNotEmpty()) {
                            LocalDate.parse(userProfile.lastPeriodDateStr)
                        } else LocalDate.now()
                    )
                }
                var cycleLengthInput by remember { mutableStateOf(userProfile.cycleLength.toString()) }
                var periodLengthInput by remember { mutableStateOf(userProfile.periodLength.toString()) }

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = "Last Period Start: ${selectedDate.format(DateTimeFormatter.ofPattern("MMM dd, yyyy"))}",
                        style = MaterialTheme.typography.bodyLarge
                    )
                    
                    // Simple Date Incrementer for testing/mocking
                    Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                        IconButton(onClick = { selectedDate = selectedDate.minusDays(1) }) {
                            Text("-", fontSize = 20.sp, fontWeight = FontWeight.Bold)
                        }
                        IconButton(onClick = { selectedDate = selectedDate.plusDays(1) }) {
                            Text("+", fontSize = 20.sp, fontWeight = FontWeight.Bold)
                        }
                    }
                }

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(16.dp)
                ) {
                    OutlinedTextField(
                        value = cycleLengthInput,
                        onValueChange = { cycleLengthInput = it },
                        label = { Text("Cycle Length (Days)") },
                        modifier = Modifier.weight(1f),
                        singleLine = true
                    )
                    OutlinedTextField(
                        value = periodLengthInput,
                        onValueChange = { periodLengthInput = it },
                        label = { Text("Period Length") },
                        modifier = Modifier.weight(1f),
                        singleLine = true
                    )
                }

                Button(
                    onClick = {
                        val cycleLen = cycleLengthInput.toIntOrNull() ?: 28
                        val periodLen = periodLengthInput.toIntOrNull() ?: 5
                        onSaveCycleSettings(selectedDate, cycleLen, periodLen)
                    },
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(12.dp)
                ) {
                    Text("Save Cycle Metrics")
                }
            }
        }

        // 3. Log Today's Mood & Symptoms
        Card(
            modifier = Modifier.fillMaxWidth(),
            shape = RoundedCornerShape(20.dp)
        ) {
            Column(
                modifier = Modifier.padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Text(
                    text = "Daily Logging",
                    style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold)
                )

                // Mood selector
                Text(text = "How is your mood today?", style = MaterialTheme.typography.bodyLarge)
                val moods = listOf(
                    "Happy" to "🌸",
                    "Energetic" to "🔥",
                    "Sensitive" to "☁️",
                    "Irritated" to "⚡",
                    "Tired" to "💤"
                )
                var activeMood by remember { mutableStateOf(userProfile.currentMood) }

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    moods.forEach { (moodName, emoji) ->
                        val isSelected = activeMood == moodName
                        Column(
                            horizontalAlignment = Alignment.CenterHorizontally,
                            modifier = Modifier
                                .clip(CircleShape)
                                .background(
                                    if (isSelected) MaterialTheme.colorScheme.primary.copy(alpha = 0.2f)
                                    else Color.Transparent
                                )
                                .clickable { activeMood = moodName }
                                .padding(8.dp)
                        ) {
                            Text(text = emoji, fontSize = 28.sp)
                            Text(text = moodName, style = MaterialTheme.typography.labelMedium)
                        }
                    }
                }

                // Physical Symptoms
                Text(text = "Physical Symptoms:", style = MaterialTheme.typography.bodyLarge)
                val symptomOptions = listOf("Cramps", "Bloating", "Headache", "Acne", "Backache")
                val activeSymptoms = remember { mutableStateListOf<String>().apply { addAll(userProfile.symptoms) } }

                FlowRow(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    symptomOptions.forEach { symptom ->
                        val isSelected = activeSymptoms.contains(symptom)
                        FilterChip(
                            selected = isSelected,
                            onClick = {
                                if (isSelected) activeSymptoms.remove(symptom)
                                else activeSymptoms.add(symptom)
                            },
                            label = { Text(symptom) }
                        )
                    }
                }

                Button(
                    onClick = { onSaveDailyLog(activeMood, activeSymptoms.toList()) },
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(12.dp)
                ) {
                    Text("Save Log & Update Partner")
                }
            }
        }

        // 4. Partner Connection
        Card(
            modifier = Modifier.fillMaxWidth(),
            shape = RoundedCornerShape(20.dp),
            colors = CardDefaults.cardColors(
                containerColor = MaterialTheme.colorScheme.surfaceVariant
            )
        ) {
            Column(modifier = Modifier.padding(16.dp)) {
                Text(
                    text = "Partner Connection",
                    style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold)
                )
                Spacer(modifier = Modifier.height(8.dp))

                if (partnerProfile != null) {
                    Text(
                        text = "Linked with: ${partnerProfile.displayName} (${partnerProfile.email})",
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
                } else {
                    Text(
                        text = "Share this code with your partner to connect: ${userProfile.linkCode}",
                        style = MaterialTheme.typography.bodyMedium,
                        fontWeight = FontWeight.Bold,
                        color = MaterialTheme.colorScheme.primary
                    )
                }
            }
        }
    }
}

fun getPhaseColor(phase: CyclePhase?): Color {
    return when (phase) {
        CyclePhase.MENSTRUATION -> MenstruationRed
        CyclePhase.FOLLICULAR -> FollicularGreen
        CyclePhase.OVULATION -> OvulationPurple
        CyclePhase.LUTEAL -> LutealBlue
        CyclePhase.PMS -> PmsOrange
        null -> Color.Gray
    }
}
