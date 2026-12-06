package dev.samuel.rotapet

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.ZoneOffset
import java.time.ZonedDateTime
import kotlin.random.Random

class PetEngineTest {
    /** 10:00 UTC — awake for every species. */
    private val start = ZonedDateTime.of(2026, 12, 6, 10, 0, 0, 0, ZoneOffset.UTC).toInstant().toEpochMilli()
    private var clock = start

    private fun engine(state: PetState = PetState.newEgg(start)) =
        PetEngine(state, now = { clock }, zone = ZoneOffset.UTC, random = Random(7))

    private fun PetEngine.advance(minutes: Int) {
        clock += minutes * MINUTE
        tick()
    }

    @Test
    fun `egg hatches after five minutes`() {
        val e = engine()
        e.advance(4)
        assertEquals(Species.EGG, e.state.species)
        e.advance(1)
        assertEquals(Species.PIXI, e.state.species)
    }

    @Test
    fun `baby becomes a child after 65 minutes`() {
        val e = engine()
        e.advance(5)
        repeat(65) {
            e.feedMeal()
            e.feedSnack()
            e.advance(1)
        }
        assertEquals(Species.BLOOP, e.state.species)
    }

    @Test
    fun `pixi sleeps at night`() {
        assertTrue(Species.PIXI.isSleepTime(21)); assertTrue(Species.PIXI.isSleepTime(3))
        assertFalse(Species.PIXI.isSleepTime(9)); assertFalse(Species.PIXI.isSleepTime(19))
    }

    @Test
    fun `an egg never sleeps`() {
        assertFalse(Species.EGG.isSleepTime(23))
    }

    @Test
    fun `hearts drain four times slower than the species table`() {
        val e = engine(PetState.newEgg(start).apply { species = Species.BLOOP }) // 45 / 40 min
        e.advance(1) // first step consumes the initial timers
        val hunger = e.state.hunger
        val happy = e.state.happy
        e.advance(45 * 4 - 1)
        assertEquals(hunger, e.state.hunger)
        e.advance(1)
        assertEquals(hunger - 1, e.state.hunger)
        assertEquals(happy - 1, e.state.happy) // 160 min passed for happiness too
    }

    @Test
    fun `music raises happiness one heart every 20 minutes`() {
        val e = engine(PetState.newEgg(start).apply { species = Species.BLOOP; happy = 1 })
        e.advance(1)
        val happy = e.state.happy
        e.setMusic(true)
        e.advance(19)
        assertEquals(happy, e.state.happy)
        e.advance(1)
        assertEquals(happy + 1, e.state.happy)
        e.setMusic(false)
        e.advance(40)
        assertEquals(happy + 1, e.state.happy)
    }

    @Test
    fun `music does not count for time before it started`() {
        val e = engine(PetState.newEgg(start).apply { species = Species.BLOOP; happy = 1 })
        e.advance(1)
        val happy = e.state.happy
        clock += 120 * MINUTE // app closed for two hours, no tick
        e.setMusic(true) // music noticed now
        e.tick() // catch-up must not credit those two hours
        assertEquals(happy, e.state.happy)
    }

    private fun bloop(configure: PetState.() -> Unit = {}): PetEngine {
        val e = engine(PetState.newEgg(start).apply { species = Species.BLOOP })
        e.advance(1) // first step consumes the initial decay timers
        e.state.configure()
        return e
    }

    @Test
    fun `a won run adds happiness, food and new clothes`() {
        val e = bloop { hunger = 1; happy = 1 }
        assertTrue(e.finishRun(true, meals = 2, snacks = 1, clothes = listOf("gorro")))
        assertEquals(3, e.state.hunger)
        assertEquals(3, e.state.happy) // 1 win + 1 snack
        assertEquals(setOf("gorro"), e.state.clothes)
    }

    @Test
    fun `hearts are capped at four`() {
        val e = bloop { hunger = 4; happy = 4 }
        assertTrue(e.finishRun(true, 3, 3, emptyList()))
        assertEquals(4, e.state.hunger)
        assertEquals(4, e.state.happy)
    }

    @Test
    fun `a lost run costs one hunger and one happy heart`() {
        val e = bloop { hunger = 3; happy = 3 }
        assertTrue(e.finishRun(false, 2, 2, listOf("gorro")))
        assertEquals(2, e.state.hunger)
        assertEquals(2, e.state.happy)
        assertTrue(e.state.clothes.isEmpty())
    }

    @Test
    fun `duplicate clothes become snacks`() {
        val e = bloop { happy = 1; clothes = mutableSetOf("gorro") }
        assertTrue(e.finishRun(true, 0, 0, listOf("gorro", "gorro", "capa")))
        assertEquals(setOf("gorro", "capa"), e.state.clothes)
        assertEquals(4, e.state.happy) // 1 + 1 win + 2 dupes, capped
    }

    @Test
    fun `unknown clothing ids are ignored`() {
        val e = bloop { clothes = mutableSetOf("capa") }
        assertTrue(e.finishRun(true, 0, 0, listOf("sombrero")))
        assertEquals(setOf("capa"), e.state.clothes)
    }

    @Test
    fun `run snacks do not count toward snack sickness`() {
        val e = bloop()
        e.finishRun(true, 0, 6, emptyList())
        assertFalse(e.state.sick)
        assertTrue(e.state.snackTimes.isEmpty())
    }

    @Test
    fun `finishing a run is refused while asleep or sick`() {
        val asleep = bloop { asleep = true; hunger = 2; happy = 2 }
        assertFalse(asleep.finishRun(true, 1, 1, listOf("gorro")))
        assertEquals(2, asleep.state.hunger)
        assertEquals(2, asleep.state.happy)
        assertTrue(asleep.state.clothes.isEmpty())
        val sick = bloop { sick = true; happy = 2 }
        assertFalse(sick.finishRun(true, 0, 0, emptyList()))
        assertEquals(2, sick.state.happy)
        assertFalse(engine().finishRun(true, 0, 0, emptyList())) // egg
    }

    @Test
    fun `clothes survive a new egg`() {
        val e = bloop { clothes = mutableSetOf("capa") }
        e.newEgg()
        assertEquals(setOf("capa"), e.state.clothes)
        assertEquals(Species.EGG, e.state.species)
    }

    @Test
    fun `ignoring an empty hunger meter for 15 minutes is a care mistake`() {
        val e = engine(PetState.newEgg(start).apply { species = Species.BLOOP; hunger = 0; happy = 4 })
        e.advance(14)
        assertEquals(0, e.state.careMistakes)
        e.advance(2)
        assertEquals(1, e.state.careMistakes)
    }

    @Test
    fun `too many snacks make it sick and medicine cures it`() {
        val e = engine(PetState.newEgg(start).apply { species = Species.BLOOP })
        repeat(6) { e.feedSnack() }
        assertTrue(e.state.sick)
        assertFalse(e.feedMeal()) // sick pets refuse food
        while (e.state.sick) assertTrue(e.medicine())
    }

    @Test
    fun `adult choice follows care and discipline mistakes`() {
        assertEquals(Species.COMETA, Evolution.adultFrom(Species.NOVA, 0, 0))
        assertEquals(Species.ORBI, Evolution.adultFrom(Species.NOVA, 2, 1))
        assertEquals(Species.GLITCH, Evolution.adultFrom(Species.NOVA, 1, 3))
        assertEquals(Species.MOCHI, Evolution.adultFrom(Species.NOVA, 3, 0))
        assertEquals(Species.SLIMO, Evolution.adultFrom(Species.SMOG, 0, 2))
        assertEquals(Species.ROCA, Evolution.adultFrom(Species.SMOG, 5, 4))
        assertEquals(Species.NEBULA, Evolution.secretFrom(Species.GLITCH, 1))
    }

    @Test
    fun `sleeping pets age one day when they wake up`() {
        val e = engine(PetState.newEgg(start).apply { species = Species.BLOOP })
        e.advance(11 * 60) // 21:00 — asleep since 20:00
        assertTrue(e.state.asleep)
        e.toggleLights()
        e.advance(12 * 60) // 09:00 next day — awake
        assertFalse(e.state.asleep)
        assertEquals(1, e.state.ageDays)
    }
}
