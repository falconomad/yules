package com.couplecycle.app.domain

import java.time.LocalDate
import java.time.temporal.ChronoUnit

enum class CyclePhase(val displayName: String) {
    MENSTRUATION("Menstruation"),
    FOLLICULAR("Follicular Phase"),
    OVULATION("Ovulation Phase"),
    LUTEAL("Luteal Phase"),
    PMS("PMS Warning Zone")
}

enum class FertilityLevel(val displayName: String) {
    LOW("Low"),
    MEDIUM("Medium"),
    HIGH("High"),
    PEAK("Peak")
}

data class CycleStatus(
    val phase: CyclePhase,
    val dayOfCycle: Int,
    val daysUntilNextPeriod: Int,
    val fertility: FertilityLevel,
    val moodSummary: String,
    val funnyAlert: String,
    val survivalTip: String
)

object CycleEngine {

    /**
     * Calculates the cycle status for a target date based on cycle metrics.
     */
    fun calculateStatus(
        lastPeriodDate: LocalDate,
        cycleLength: Int = 28,
        periodLength: Int = 5,
        targetDate: LocalDate = LocalDate.now()
    ): CycleStatus {
        val daysSinceLastPeriod = ChronoUnit.DAYS.between(lastPeriodDate, targetDate).toInt()
        
        // Calculate day of cycle, keeping it within 1..cycleLength (supporting multiple cycles in future/past)
        val rawDay = (daysSinceLastPeriod % cycleLength) + 1
        val dayOfCycle = if (rawDay <= 0) rawDay + cycleLength else rawDay

        val daysUntilNextPeriod = if (dayOfCycle <= periodLength) {
            periodLength - dayOfCycle // already in period, or countdown to end?
            // Actually standard prediction for NEXT period start date:
            cycleLength - dayOfCycle + 1
        } else {
            cycleLength - dayOfCycle + 1
        }

        // Key cycle marker calculations
        val ovulationDay = cycleLength - 14
        val fertilityWindowStart = ovulationDay - 5
        val fertilityWindowEnd = ovulationDay + 1
        val pmsStart = cycleLength - 6

        val phase: CyclePhase
        val fertility: FertilityLevel
        val moodSummary: String
        val funnyAlert: String
        val survivalTip: String

        when {
            dayOfCycle in 1..periodLength -> {
                phase = CyclePhase.MENSTRUATION
                fertility = FertilityLevel.LOW
                moodSummary = "Low energy, physical discomfort, and emotional vulnerability."
                funnyAlert = "🔴 Level 5 Alert: She is shedding her uterine lining. Tread carefully."
                survivalTip = "Bring hot water bottles, chocolate, and do not ask her to make decisions. Just listen and pamper."
            }
            dayOfCycle in (periodLength + 1) until fertilityWindowStart -> {
                phase = CyclePhase.FOLLICULAR
                fertility = FertilityLevel.LOW
                moodSummary = "Rising energy, stable emotions, creative, and highly motivated."
                funnyAlert = "🟢 Safe Zone: System fully functional and mood levels optimal."
                survivalTip = "Fantastic time for date nights, outdoor adventures, or talking about future goals. Match her positive vibe!"
            }
            dayOfCycle in fertilityWindowStart..fertilityWindowEnd -> {
                phase = CyclePhase.OVULATION
                fertility = if (dayOfCycle == ovulationDay) FertilityLevel.PEAK else FertilityLevel.HIGH
                moodSummary = "Peak confidence, glowing skin, high social drive, and feeling romantic."
                funnyAlert = "🔥 Peak Alert: High level of charm and attraction. Proceed with enthusiasm."
                survivalTip = "Give genuine compliments, plan a romantic dinner, and show initiative. She is feeling her absolute best."
            }
            dayOfCycle in (fertilityWindowEnd + 1) until pmsStart -> {
                phase = CyclePhase.LUTEAL
                fertility = FertilityLevel.LOW
                moodSummary = "Calming down, nesting, craving comfort, and winding down socially."
                funnyAlert = "🟡 Cozy Zone: Prepare for low-key movie nights and home-cooked meals."
                survivalTip = "Plan cozy indoor activities, listen to her talk about her day, and keep stress levels minimal."
            }
            else -> { // dayOfCycle in pmsStart..cycleLength
                phase = CyclePhase.PMS
                fertility = FertilityLevel.LOW
                moodSummary = "Sensitive, easily irritated, sugar cravings, bloating, and fatigue."
                funnyAlert = "⚠️ Orange Warning: PMS in progress. Avoid sudden movements or phrases like 'calm down'."
                survivalTip = "Stock up on her favorite snacks. Take over household chores without being asked. Offer comfort, not logical solutions."
            }
        }

        return CycleStatus(
            phase = phase,
            dayOfCycle = dayOfCycle,
            daysUntilNextPeriod = daysUntilNextPeriod,
            fertility = fertility,
            moodSummary = moodSummary,
            funnyAlert = funnyAlert,
            survivalTip = survivalTip
        )
    }
}
