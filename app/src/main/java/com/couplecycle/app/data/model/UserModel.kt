package com.couplecycle.app.data.model

import com.couplecycle.app.domain.CycleEngine
import com.couplecycle.app.domain.CycleStatus
import java.time.LocalDate

data class UserModel(
    val uid: String = "",
    val email: String = "",
    val displayName: String = "",
    val role: String = "", // "TRACKER" or "PARTNER" or "" (unassigned)
    val partnerUid: String? = null,
    val linkCode: String = "",
    
    // Cycle details (only filled if role is TRACKER)
    val lastPeriodDateStr: String = "", // "yyyy-MM-dd"
    val cycleLength: Int = 28,
    val periodLength: Int = 5,
    val currentMood: String = "",
    val symptoms: List<String> = emptyList(),
    val lastUpdated: Long = 0L
) {
    fun toCycleStatus(): CycleStatus? {
        if (lastPeriodDateStr.isEmpty()) return null
        return try {
            val date = LocalDate.parse(lastPeriodDateStr)
            CycleEngine.calculateStatus(date, cycleLength, periodLength)
        } catch (e: Exception) {
            null
        }
    }
}
