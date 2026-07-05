package com.yules.app.domain

import org.junit.Assert.*
import org.junit.Test
import java.time.LocalDate

class CycleEngineTest {

    @Test
    fun testMenstruationPhase() {
        val lastPeriodDate = LocalDate.now() // Day 1 of cycle
        val status = CycleEngine.calculateStatus(lastPeriodDate, cycleLength = 28, periodLength = 5, targetDate = LocalDate.now())
        
        assertEquals(CyclePhase.MENSTRUATION, status.phase)
        assertEquals(1, status.dayOfCycle)
        assertEquals(28, status.daysUntilNextPeriod)
        assertEquals(FertilityLevel.LOW, status.fertility)
    }

    @Test
    fun testFollicularPhase() {
        val lastPeriodDate = LocalDate.now().minusDays(6) // Day 7 of cycle
        val status = CycleEngine.calculateStatus(lastPeriodDate, cycleLength = 28, periodLength = 5, targetDate = LocalDate.now())
        
        assertEquals(CyclePhase.FOLLICULAR, status.phase)
        assertEquals(7, status.dayOfCycle)
        assertEquals(22, status.daysUntilNextPeriod)
        assertEquals(FertilityLevel.LOW, status.fertility)
    }

    @Test
    fun testOvulationPhase() {
        val lastPeriodDate = LocalDate.now().minusDays(13) // Day 14 of cycle (Ovulation Day)
        val status = CycleEngine.calculateStatus(lastPeriodDate, cycleLength = 28, periodLength = 5, targetDate = LocalDate.now())
        
        assertEquals(CyclePhase.OVULATION, status.phase)
        assertEquals(14, status.dayOfCycle)
        assertEquals(15, status.daysUntilNextPeriod)
        assertEquals(FertilityLevel.PEAK, status.fertility)
    }

    @Test
    fun testLutealPhase() {
        val lastPeriodDate = LocalDate.now().minusDays(19) // Day 20 of cycle
        val status = CycleEngine.calculateStatus(lastPeriodDate, cycleLength = 28, periodLength = 5, targetDate = LocalDate.now())
        
        assertEquals(CyclePhase.LUTEAL, status.phase)
        assertEquals(20, status.dayOfCycle)
        assertEquals(9, status.daysUntilNextPeriod)
        assertEquals(FertilityLevel.LOW, status.fertility)
    }

    @Test
    fun testPMSPhase() {
        val lastPeriodDate = LocalDate.now().minusDays(25) // Day 26 of cycle
        val status = CycleEngine.calculateStatus(lastPeriodDate, cycleLength = 28, periodLength = 5, targetDate = LocalDate.now())
        
        assertEquals(CyclePhase.PMS, status.phase)
        assertEquals(26, status.dayOfCycle)
        assertEquals(3, status.daysUntilNextPeriod)
        assertEquals(FertilityLevel.LOW, status.fertility)
    }
}
