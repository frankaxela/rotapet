package dev.samuel.rotapet

import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject
import java.security.MessageDigest

/** Saves the pet as JSON in SharedPreferences after every change. */
class PetStore(private val prefs: SharedPreferences) {

    fun load(): PetState? {
        val raw = prefs.getString(KEY, null) ?: return null
        return runCatching { fromJson(JSONObject(raw)) }.getOrNull() // corrupt → new egg
    }

    fun save(s: PetState) {
        val o = JSONObject()
            .put("species", s.species.wire)
            .put("bornAt", s.bornAt)
            .put("stageStartedAt", s.stageStartedAt)
            .put("lastTick", s.lastTick)
            .put("ageDays", s.ageDays)
            .put("hunger", s.hunger)
            .put("happy", s.happy)
            .put("discipline", s.discipline)
            .put("weight", s.weight)
            .put("poops", s.poops)
            .put("poopSince", s.poopSince ?: JSONObject.NULL)
            .put("nextPoopAt", s.nextPoopAt)
            .put("hungerNextAt", s.hungerNextAt)
            .put("happyNextAt", s.happyNextAt)
            .put("sick", s.sick)
            .put("sickSince", s.sickSince ?: JSONObject.NULL)
            .put("medicineLeft", s.medicineLeft)
            .put("asleep", s.asleep)
            .put("lightsOn", s.lightsOn)
            .put("attentionSince", s.attentionSince ?: JSONObject.NULL)
            .put("callSince", s.callSince ?: JSONObject.NULL)
            .put("nextCallAt", s.nextCallAt)
            .put("careMistakes", s.careMistakes)
            .put("disciplineMistakes", s.disciplineMistakes)
            .put("totalCareMistakes", s.totalCareMistakes)
            .put("snackTimes", JSONArray(s.snackTimes))
            .put("dead", s.dead)
            .put("diedAt", s.diedAt ?: JSONObject.NULL)
            .put("clothes", JSONArray(s.clothes.toList()))
        prefs.edit().putString(KEY, o.toString()).apply()
    }

    private fun fromJson(o: JSONObject): PetState {
        fun JSONObject.longOrNull(k: String): Long? = if (isNull(k)) null else optLong(k)
        val snacks = o.optJSONArray("snackTimes") ?: JSONArray()
        val clothes = o.optJSONArray("clothes") ?: JSONArray()
        return PetState(
            species = Species.fromWire(o.optString("species")) ?: Species.EGG,
            bornAt = o.optLong("bornAt"),
            stageStartedAt = o.optLong("stageStartedAt"),
            lastTick = o.optLong("lastTick"),
            ageDays = o.optInt("ageDays"),
            hunger = o.optInt("hunger"),
            happy = o.optInt("happy"),
            discipline = o.optInt("discipline"),
            weight = o.optInt("weight", 5),
            poops = o.optInt("poops"),
            poopSince = o.longOrNull("poopSince"),
            nextPoopAt = o.optLong("nextPoopAt"),
            hungerNextAt = o.optLong("hungerNextAt"),
            happyNextAt = o.optLong("happyNextAt"),
            sick = o.optBoolean("sick"),
            sickSince = o.longOrNull("sickSince"),
            medicineLeft = o.optInt("medicineLeft"),
            asleep = o.optBoolean("asleep"),
            lightsOn = o.optBoolean("lightsOn", true),
            attentionSince = o.longOrNull("attentionSince"),
            callSince = o.longOrNull("callSince"),
            nextCallAt = o.optLong("nextCallAt"),
            careMistakes = o.optInt("careMistakes"),
            disciplineMistakes = o.optInt("disciplineMistakes"),
            totalCareMistakes = o.optInt("totalCareMistakes"),
            snackTimes = MutableList(snacks.length()) { snacks.getLong(it) },
            dead = o.optBoolean("dead"),
            diedAt = o.longOrNull("diedAt"),
            clothes = MutableList(clothes.length()) { clothes.optString(it) }
                .filterTo(mutableSetOf()) { it in Clothes.ALL },
        )
    }

    private companion object {
        const val KEY = "pet_state"
    }
}

/** The Wi‑Fi networks marked as "home", stored only as SHA‑256 hashes. */
class HomeNetworks(private val prefs: SharedPreferences) {
    private fun hashes(): Set<String> = prefs.getStringSet(KEY, emptySet()) ?: emptySet()

    fun contains(ssid: String) = sha256(ssid) in hashes()

    fun add(ssid: String) {
        prefs.edit().putStringSet(KEY, hashes() + sha256(ssid)).apply()
    }

    fun clear() {
        prefs.edit().remove(KEY).apply()
    }

    fun count() = hashes().size

    private fun sha256(s: String) =
        MessageDigest.getInstance("SHA-256").digest(s.toByteArray()).joinToString("") { "%02x".format(it) }

    private companion object {
        const val KEY = "home_networks"
    }
}
