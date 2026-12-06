package dev.samuel.rotapet

enum class Stage { EGG, BABY, CHILD, TEEN, ADULT, SECRET }

/**
 * The original Rotapet cast.
 *
 * The *structure* mirrors the 1996 virtual-pet formula (1 baby → 1 child → 2 teens →
 * 6 adults → 1 secret), ranked from healthiest to least healthy. Names and designs are
 * our own — never use Bandai's characters or sprites.
 *
 * Healthier species get hungry/bored more slowly, poop less often and live longer.
 */
enum class Species(
    val wire: String,
    val stage: Stage,
    /** Minutes between losing one hunger heart. */
    val hungerDecayMin: Int,
    /** Minutes between losing one happy heart. */
    val happyDecayMin: Int,
    /** Minutes between poops. */
    val poopEveryMin: Int,
    /** Local hour it falls asleep / wakes up. */
    val sleepHour: Int,
    val wakeHour: Int,
    /** Natural lifespan in days (0 = not an end stage). */
    val lifespanDays: Int,
) {
    EGG("egg", Stage.EGG, 0, 0, 0, 0, 0, 0),
    PIXI("pixi", Stage.BABY, 5, 5, 25, 0, 0, 0),
    BLOOP("bloop", Stage.CHILD, 45, 40, 180, 20, 9, 0),
    NOVA("nova", Stage.TEEN, 60, 55, 150, 21, 9, 0),
    SMOG("smog", Stage.TEEN, 45, 40, 120, 21, 9, 0),
    COMETA("cometa", Stage.ADULT, 90, 80, 180, 22, 9, 16),
    ORBI("orbi", Stage.ADULT, 80, 70, 170, 22, 9, 14),
    GLITCH("glitch", Stage.ADULT, 70, 60, 160, 23, 10, 12),
    MOCHI("mochi", Stage.ADULT, 60, 50, 150, 21, 9, 10),
    SLIMO("slimo", Stage.ADULT, 45, 40, 120, 21, 9, 8),
    ROCA("roca", Stage.ADULT, 35, 30, 100, 20, 9, 6),
    NEBULA("nebula", Stage.SECRET, 90, 90, 200, 23, 10, 20);

    /** Babies never sleep; everybody else sleeps between sleepHour and wakeHour. */
    fun isSleepTime(hour: Int): Boolean = when {
        stage == Stage.EGG || stage == Stage.BABY -> false
        sleepHour > wakeHour -> hour >= sleepHour || hour < wakeHour
        else -> hour in sleepHour until wakeHour
    }

    companion object {
        fun fromWire(s: String?): Species? = entries.firstOrNull { it.wire == s }
    }
}

/** Evolution rules — see docs/tamagotchi-referencia.md, sections 5 and 6. */
object Evolution {
    const val HATCH_MIN = 5
    const val BABY_MIN = 65
    const val TEEN_AGE = 3
    const val ADULT_AGE = 6
    const val SECRET_AGE = 11

    /** Child → teen: a well-cared child becomes the "good" teen. */
    fun teenFrom(careMistakes: Int): Species =
        if (careMistakes <= 1) Species.NOVA else Species.SMOG

    /** Teen → adult, from the care and discipline mistakes made during the teen stage. */
    fun adultFrom(teen: Species, careMistakes: Int, disciplineMistakes: Int): Species =
        if (teen == Species.NOVA && careMistakes <= 2) {
            when (disciplineMistakes) {
                0 -> Species.COMETA
                1 -> Species.ORBI
                else -> Species.GLITCH
            }
        } else {
            when {
                disciplineMistakes <= 1 -> Species.MOCHI
                disciplineMistakes <= 3 -> Species.SLIMO
                else -> Species.ROCA
            }
        }

    /** The secret: an undisciplined Glitch that is then cared for almost perfectly. */
    fun secretFrom(adult: Species, careMistakes: Int): Species? =
        if (adult == Species.GLITCH && careMistakes <= 1) Species.NEBULA else null
}
