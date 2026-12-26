package com.galarmenhanced.app.stickynote

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.UUID

data class StickyNoteItem(
    val id: String,
    val text: String,
    val audioPath: String?,
    val colorKey: String,
    val isVisibleOnScreen: Boolean,
    val posX: Float,
    val posY: Float,
    val createdAt: Long,
    val updatedAt: Long,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("text", text)
        put("audioPath", audioPath ?: JSONObject.NULL)
        put("colorKey", colorKey)
        put("isVisibleOnScreen", isVisibleOnScreen)
        put("posX", posX.toDouble())
        put("posY", posY.toDouble())
        put("createdAt", createdAt)
        put("updatedAt", updatedAt)
    }

    fun toMap(): Map<String, Any?> = mapOf(
        "id" to id,
        "text" to text,
        "audioPath" to audioPath,
        "colorKey" to colorKey,
        "isVisibleOnScreen" to isVisibleOnScreen,
        "posX" to posX.toDouble(),
        "posY" to posY.toDouble(),
        "createdAt" to createdAt,
        "updatedAt" to updatedAt,
    )

    companion object {
        val RANDOM_COLORS = listOf("red", "light_blue", "green", "pink")

        fun fromJson(obj: JSONObject): StickyNoteItem {
            val rawAudio = obj.opt("audioPath")
            val audio = if (rawAudio == null || rawAudio == JSONObject.NULL) null else rawAudio.toString()
            return StickyNoteItem(
                id = obj.optString("id", UUID.randomUUID().toString()),
                text = obj.optString("text", ""),
                audioPath = audio?.takeIf { it.isNotBlank() },
                colorKey = obj.optString("colorKey", "yellow").ifBlank { "yellow" },
                isVisibleOnScreen = obj.optBoolean("isVisibleOnScreen", true),
                posX = obj.optDouble("posX", 80.0).toFloat(),
                posY = obj.optDouble("posY", 280.0).toFloat(),
                createdAt = obj.optLong("createdAt", System.currentTimeMillis()),
                updatedAt = obj.optLong("updatedAt", System.currentTimeMillis()),
            )
        }
    }
}

object StickyNoteStore {
    private const val PREFS_NAME = "u3m_sticky_notes_prefs"
    private const val KEY_NOTES = "notes_json"
    private const val KEY_SERVICE_ENABLED = "service_enabled"
    private const val KEY_NOTIF_ACTION = "notif_action_enabled"
    private const val KEY_COLOR_MODE = "color_mode" // "yellow" | "random"

    private fun prefs(context: Context): SharedPreferences =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    @Synchronized
    fun getNotes(context: Context): List<StickyNoteItem> {
        val raw = prefs(context).getString(KEY_NOTES, null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            buildList {
                for (i in 0 until arr.length()) {
                    add(StickyNoteItem.fromJson(arr.getJSONObject(i)))
                }
            }
        } catch (_: Exception) {
            emptyList()
        }
    }

    @Synchronized
    fun saveNotes(context: Context, notes: List<StickyNoteItem>) {
        val arr = JSONArray()
        notes.forEach { arr.put(it.toJson()) }
        prefs(context).edit().putString(KEY_NOTES, arr.toString()).apply()
    }

    @Synchronized
    fun addNote(context: Context, text: String, audioPath: String?): StickyNoteItem {
        val current = getNotes(context).toMutableList()
        val visibleCount = current.count { it.isVisibleOnScreen }
        val density = context.resources.displayMetrics.density
        val x = (28f + (visibleCount % 4) * 44f) * density
        val y = (160f + (visibleCount / 4) * 44f) * density
        val now = System.currentTimeMillis()
        val colorKey = if (getColorMode(context) == "random") {
            StickyNoteItem.RANDOM_COLORS.random()
        } else {
            "yellow"
        }
        val item = StickyNoteItem(
            id = "${now}_${UUID.randomUUID().toString().take(6)}",
            text = text,
            audioPath = audioPath,
            colorKey = colorKey,
            isVisibleOnScreen = true,
            posX = x,
            posY = y,
            createdAt = now,
            updatedAt = now,
        )
        current.add(0, item)
        saveNotes(context, current)
        return item
    }

    @Synchronized
    fun getNoteById(context: Context, id: String): StickyNoteItem? =
        getNotes(context).firstOrNull { it.id == id }

    fun getEffectiveColorKey(context: Context, note: StickyNoteItem): String {
        if (getColorMode(context) != "random") return "yellow"
        return if (note.colorKey in StickyNoteItem.RANDOM_COLORS) {
            note.colorKey
        } else {
            val assigned = StickyNoteItem.RANDOM_COLORS.random()
            val updated = getNotes(context).map {
                if (it.id == note.id) it.copy(colorKey = assigned) else it
            }
            saveNotes(context, updated)
            assigned
        }
    }

    @Synchronized
    fun updatePosition(context: Context, id: String, x: Float, y: Float) {
        val now = System.currentTimeMillis()
        val updated = getNotes(context).map {
            if (it.id == id) it.copy(posX = x, posY = y, updatedAt = now) else it
        }
        saveNotes(context, updated)
    }

    @Synchronized
    fun setVisibleOnScreen(context: Context, id: String, visible: Boolean) {
        val now = System.currentTimeMillis()
        val updated = getNotes(context).map {
            if (it.id == id) it.copy(isVisibleOnScreen = visible, updatedAt = now) else it
        }
        saveNotes(context, updated)
    }

    @Synchronized
    fun updateNoteText(context: Context, id: String, newText: String): StickyNoteItem? {
        val now = System.currentTimeMillis()
        var updatedItem: StickyNoteItem? = null
        val updated = getNotes(context).map {
            if (it.id == id) {
                val copy = it.copy(text = newText, updatedAt = now)
                updatedItem = copy
                copy
            } else {
                it
            }
        }
        saveNotes(context, updated)
        return updatedItem
    }

    @Synchronized
    fun deleteNote(context: Context, id: String) {
        val current = getNotes(context)
        val target = current.firstOrNull { it.id == id }
        target?.audioPath?.let { path ->
            runCatching { File(path).delete() }
        }
        saveNotes(context, current.filterNot { it.id == id })
    }

    fun isServiceEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_SERVICE_ENABLED, false)

    fun setServiceEnabled(context: Context, enabled: Boolean) {
        prefs(context).edit().putBoolean(KEY_SERVICE_ENABLED, enabled).apply()
    }

    fun isNotifActionEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_NOTIF_ACTION, true)

    fun setNotifActionEnabled(context: Context, enabled: Boolean) {
        prefs(context).edit().putBoolean(KEY_NOTIF_ACTION, enabled).apply()
    }

    fun getColorMode(context: Context): String =
        prefs(context).getString(KEY_COLOR_MODE, "yellow") ?: "yellow"

    fun setColorMode(context: Context, mode: String) {
        val safe = if (mode == "random") "random" else "yellow"
        prefs(context).edit().putString(KEY_COLOR_MODE, safe).apply()
    }
}
