package dev.samuel.rotapet

import java.time.Instant
import java.time.ZoneId
import kotlin.math.max
import kotlin.math.min
import kotlin.random.Random

const val MINUTE = 60_000L
const val HOUR = 60 * MINUTE

/** Everything the pet is. Mutable on purpose: only [PetEngine] touches it. */
data class PetState(
    var species: Species = Species.EGG,
    var bornAt: Long = 0,
    var stageStartedAt: Long = 0,
    var lastTick: Long = 0,
    var ageDays: Int = 0,
    var hunger: Int = MAX_HEARTS,
    var happy: Int = MAX_HEARTS,
    /** Discipline in quarters: 0..4 = 0..100 %. */
    var discipline: Int = 0,
    var weight: Int = 5,
    var poops: Int = 0,
    var poopSince: Long? = null,
    var nextPoopAt: Long = 0,
    var hungerNextAt: Long = 0,
    var happyNextAt: Long = 0,
    var sick: Boolean = false,
    var sickSince: Long? = null,
    var medicineLeft: Int = 0,
    var asleep: Boolean = false,
    var lightsOn: Boolean = true,
    /** When the attention icon lit up (null = all good). */
    var attentionSince: Long? = null,
    /** A "misbehaving" call waiting to be disciplined. */
    var callSince: Long? = null,
    var nextCallAt: Long = 0,
    /** Mistakes in the current stage (they pick the next evolution). */
    var careMistakes: Int = 0,
    var disciplineMistakes: Int = 0,
    /** Lifetime care mistakes (they shorten the lifespan). */
    var totalCareMistakes: Int = 0,
    var snackTimes: MutableList<Long> = mutableListOf(),
    var dead: Boolean = false,
    var diedAt: Long? = null,
    /** Clothing ids found in runs (survives a new egg). */
    var clothes: MutableSet<String> = mutableSetOf(),
) {
    companion object {
        const val MAX_HEARTS = 4
        const val MAX_DISCIPLINE = 4
        const val MAX_POOPS = 4

        fun newEgg(now: Long) = PetState(bornAt = now, stageStartedAt = now, lastTick = now)
    }
}

/**
 * The virtual-pet state machine.
 *
 * Time advances in one-minute steps from [PetState.lastTick] to now, so the pet keeps
 * "living" while the app is closed: on the next launch [tick] catches up (max. 7 days).
 * Clock, time zone and randomness are injectable → fully testable on the plain JVM.
 */
class PetEngine(
    state: PetState,
    private val now: () -> Long = System::currentTimeMillis,
    private val zone: ZoneId = ZoneId.systemDefault(),
    private val random: Random = Random.Default,
) {
    var state: PetState = state
        private set

    private val s get() = state

    fun newEgg() {
        state = PetState.newEgg(now()).also { it.clothes = s.clothes }
    }

    /** When music started playing (as observed live), or null. Not persisted on purpose. */
    private var musicSince: Long? = null

    /** Music cheers the pet up: +1 happy heart per [MUSIC_HAPPY_MIN] minutes of it. */
    fun setMusic(playing: Boolean) {
        if (playing && musicSince == null) {
            tick() // settle the time before the music started
            musicSince = s.lastTick
        } else if (!playing) {
            musicSince = null
        }
    }

    /** Simulates every whole minute since the last tick. Returns true if time advanced. */
    fun tick(): Boolean {
        val target = now()
        var steps = 0
        while (s.lastTick + MINUTE <= target && steps < MAX_CATCH_UP_STEPS) {
            s.lastTick += MINUTE
            step(s.lastTick)
            steps++
        }
        if (s.lastTick + MINUTE <= target) s.lastTick = target // older than a week: skip
        return steps > 0
    }

    // ── simulation ──────────────────────────────────────────────────────────

    private fun step(t: Long) {
        if (s.dead) return
        val minutesInStage = (t - s.stageStartedAt) / MINUTE

        if (s.species.stage == Stage.EGG) {
            if (minutesInStage >= Evolution.HATCH_MIN) evolveTo(Species.PIXI, t)
            return
        }

        sleepSchedule(t)
        if (!s.asleep) {
            decay(t)
            music(t)
            poop(t)
            misbehave(t)
        }
        sickness(t)
        attention(t)
        evolve(t, minutesInStage)
        death(t)
    }

    private fun sleepSchedule(t: Long) {
        val hour = Instant.ofEpochMilli(t).atZone(zone).hour
        val shouldSleep = s.species.isSleepTime(hour)
        if (shouldSleep && !s.asleep) {
            s.asleep = true
            s.callSince = null
        } else if (!shouldSleep && s.asleep) {
            s.asleep = false
            s.lightsOn = true
            s.ageDays++ // one "year" per wake-up, like the original
            resetTimers(t)
        }
    }

    private fun decay(t: Long) {
        if (t >= s.hungerNextAt) {
            s.hunger = max(0, s.hunger - 1)
            s.hungerNextAt = t + hungerEvery()
        }
        if (t >= s.happyNextAt) {
            s.happy = max(0, s.happy - 1)
            s.happyNextAt = t + happyEvery()
        }
    }

    private fun hungerEvery() = s.species.hungerDecayMin * DECAY_SLOWDOWN * MINUTE
    private fun happyEvery() = s.species.happyDecayMin * DECAY_SLOWDOWN * MINUTE

    private fun music(t: Long) {
        val since = musicSince ?: return
        val minutes = (t - since) / MINUTE
        if (minutes > 0 && minutes % MUSIC_HAPPY_MIN == 0L) {
            s.happy = min(PetState.MAX_HEARTS, s.happy + 1)
        }
    }

    private fun poop(t: Long) {
        if (t < s.nextPoopAt) return
        s.poops = min(PetState.MAX_POOPS, s.poops + 1)
        if (s.poopSince == null) s.poopSince = t
        s.nextPoopAt = t + s.species.poopEveryMin * MINUTE
    }

    /** Calls for attention for no reason — discipline answers them. */
    private fun misbehave(t: Long) {
        if (s.species.stage == Stage.BABY) return
        val since = s.callSince
        if (since == null) {
            if (t >= s.nextCallAt && s.hunger > 0 && s.happy > 0 && !s.sick) s.callSince = t
        } else if (t - since >= 15 * MINUTE) {
            s.disciplineMistakes++
            s.callSince = null
            scheduleNextCall(t)
        }
    }

    private fun sickness(t: Long) {
        val poopSince = s.poopSince
        if (poopSince != null && t - poopSince >= 3 * HOUR) makeSick(t)
        s.snackTimes.removeAll { t - it > HOUR }
    }

    private fun attention(t: Long) {
        // While asleep only the light matters (meters are frozen at night).
        val needs = if (s.asleep) s.lightsOn else s.hunger == 0 || s.happy == 0 || s.sick
        if (!needs) {
            s.attentionSince = null
            return
        }
        val since = s.attentionSince
        if (since == null) {
            s.attentionSince = t
        } else if (t - since >= 15 * MINUTE) {
            careMistake()
            s.attentionSince = t + 45 * MINUTE // next mistake for this neglect in 1 h
        }
    }

    private fun evolve(t: Long, minutesInStage: Long) {
        if (s.asleep) return // evolutions only happen awake
        val sp = s.species
        val next = when (sp.stage) {
            Stage.BABY -> if (minutesInStage >= Evolution.BABY_MIN) Species.BLOOP else null
            Stage.CHILD -> if (s.ageDays >= Evolution.TEEN_AGE) Evolution.teenFrom(s.careMistakes) else null
            Stage.TEEN -> if (s.ageDays >= Evolution.ADULT_AGE) {
                Evolution.adultFrom(sp, s.careMistakes, s.disciplineMistakes)
            } else null
            Stage.ADULT -> if (s.ageDays >= Evolution.SECRET_AGE) Evolution.secretFrom(sp, s.careMistakes) else null
            else -> null
        }
        if (next != null) evolveTo(next, t)
    }

    private fun death(t: Long) {
        val sp = s.species
        val sickSince = s.sickSince
        val oldAge = sp.lifespanDays > 0 && s.ageDays >= sp.lifespanDays - s.totalCareMistakes / 3
        val neglect = s.totalCareMistakes >= 20
        val untreated = s.sick && sickSince != null && t - sickSince >= 24 * HOUR
        if (oldAge || neglect || untreated) {
            s.dead = true
            s.diedAt = t
        }
    }

    private fun evolveTo(next: Species, t: Long) {
        s.species = next
        s.stageStartedAt = t
        s.careMistakes = 0
        s.disciplineMistakes = 0
        s.discipline /= 2 // like the original: 100 % → 50 % after evolving
        resetTimers(t)
        s.nextPoopAt = t + next.poopEveryMin * MINUTE
        scheduleNextCall(t)
    }

    private fun resetTimers(t: Long) {
        s.hungerNextAt = t + hungerEvery()
        s.happyNextAt = t + happyEvery()
    }

    private fun scheduleNextCall(t: Long) {
        s.nextCallAt = t + (90 + random.nextInt(150)) * MINUTE
    }

    private fun careMistake() {
        s.careMistakes++
        s.totalCareMistakes++
    }

    private fun makeSick(t: Long) {
        if (s.sick) return
        s.sick = true
        s.sickSince = t
        s.medicineLeft = 1 + random.nextInt(2) // sometimes it needs two doses
    }

    // ── actions (called from the UI) ────────────────────────────────────────

    private val canInteract get() = !s.dead && s.species != Species.EGG && !s.asleep

    fun feedMeal(): Boolean {
        if (!canInteract || s.sick) return false
        s.hunger = min(PetState.MAX_HEARTS, s.hunger + 1)
        s.weight++
        return true
    }

    fun feedSnack(): Boolean {
        if (!canInteract || s.sick) return false
        val t = now()
        s.happy = min(PetState.MAX_HEARTS, s.happy + 1)
        s.weight += 2
        s.snackTimes.add(t)
        s.snackTimes.removeAll { t - it > HOUR }
        if (s.snackTimes.size > 5) makeSick(t) // too many snacks
        return true
    }

    /** One finished "left or right" game. Always burns weight; a win adds a heart. */
    fun play(won: Boolean): Boolean {
        if (!canInteract || s.sick) return false
        s.weight = max(1, s.weight - 1)
        if (won) s.happy = min(PetState.MAX_HEARTS, s.happy + 1)
        return true
    }

    /**
     * A side-scrolling run ended. Win: +1 happy, each meal +1 hunger, each snack +1 happy,
     * new clothes are kept (owned/duplicate ones become a snack). Loss: -1 hunger, -1 happy.
     * Run snacks are plain hearts: no weight, no snack-sickness count.
     */
    fun finishRun(won: Boolean, meals: Int, snacks: Int, clothes: List<String>): Boolean {
        if (!canInteract || s.sick) return false
        if (won) {
            var happy = 1 + max(0, snacks)
            for (id in clothes) {
                if (id !in Clothes.ALL) continue
                if (!s.clothes.add(id)) happy++
            }
            s.hunger = min(PetState.MAX_HEARTS, s.hunger + max(0, meals))
            s.happy = min(PetState.MAX_HEARTS, s.happy + happy)
        } else {
            s.hunger = max(0, s.hunger - 1)
            s.happy = max(0, s.happy - 1)
        }
        return true
    }

    fun toggleLights(): Boolean {
        if (s.dead || s.species == Species.EGG) return false
        s.lightsOn = !s.lightsOn
        return true
    }

    fun medicine(): Boolean {
        if (s.dead || !s.sick) return false
        s.medicineLeft--
        if (s.medicineLeft <= 0) {
            s.sick = false
            s.sickSince = null
        }
        return true
    }

    fun clean(): Boolean {
        if (s.dead || s.poops == 0) return false
        s.poops = 0
        s.poopSince = null
        return true
    }

    /** True when it answered a misbehaving call; scolding for nothing costs a happy heart. */
    fun discipline(): Boolean {
        if (!canInteract) return false
        return if (s.callSince != null) {
            s.discipline = min(PetState.MAX_DISCIPLINE, s.discipline + 1)
            s.callSince = null
            scheduleNextCall(now())
            true
        } else {
            s.happy = max(0, s.happy - 1)
            false
        }
    }

    // ── wire format for Flutter ─────────────────────────────────────────────

    fun snapshot(): Map<String, Any?> {
        val attention = s.attentionSince?.let { it <= now() } ?: false
        return mapOf(
            "species" to s.species.wire,
            "stage" to s.species.stage.name.lowercase(),
            "ageDays" to s.ageDays,
            "hunger" to s.hunger,
            "happy" to s.happy,
            "discipline" to s.discipline,
            "weight" to s.weight,
            "poops" to s.poops,
            "sick" to s.sick,
            "asleep" to s.asleep,
            "lightsOn" to s.lightsOn,
            "attention" to (attention || s.callSince != null),
            "calling" to (s.callSince != null),
            "dead" to s.dead,
            "careMistakes" to s.totalCareMistakes,
            "bornAt" to s.bornAt,
            "clothes" to Clothes.ALL.filter { it in s.clothes },
        )
    }

    companion object {
        private const val MAX_CATCH_UP_STEPS = 7 * 24 * 60

        /** Hearts drain this many times slower than the per-species table says. */
        const val DECAY_SLOWDOWN = 4 // e.g. PIXI: 5 → 20 min per heart

        /** Minutes of music per happy heart gained. */
        const val MUSIC_HAPPY_MIN = 20L
    }
}
