package com.example.ea_seminari9_flutter.wear

import org.json.JSONObject
import java.util.UUID

// Lo que el móvil publica del entreno en curso, tal como lo enseña el reloj (contrato del canal
// 'spotter/watch', tarjeta app-spotter#191). Si llega algo roto se ignora y el reloj se queda como estaba
data class WatchSnapshot(
    val routineName: String?,
    val exerciseId: String,
    val exercise: String,
    val setNumber: Int,
    val setTotal: Int?,
    val plannedReps: Int?,
    val lastReps: Int?,
    val lastWeight: Double?,
    val nextExercise: String?,
    val doneSets: Int,
    val plannedSets: Int,
    val restState: String,
    val restEndsAtMs: Long?,
    val restTotalSeconds: Int?,
    val restRemainingSeconds: Int?,
) {
    // Lo que le queda al descanso ahora mismo, en segundos. Es null si no hay descanso
    fun restSeconds(nowMs: Long): Int? = when (restState) {
        "running" -> restEndsAtMs?.let { ((it - nowMs).coerceAtLeast(0) / 1000).toInt() }
        "paused" -> restRemainingSeconds
        else -> null
    }

    // El peso con el que empieza el contador: el de la última serie de este ejercicio
    val weight: Double get() = lastWeight ?: 0.0

    // Las repeticiones con las que empieza el contador: las previstas o, si no hay, las de la última vez
    val startReps: Int get() = plannedReps ?: lastReps ?: 0

    companion object {
        fun fromJson(text: String): WatchSnapshot? {
            return try {
                val json = JSONObject(text)
                val exercise = json.optString("exercise", "")
                val setNumber = json.optInt("setNumber", 0)
                // Sin ejercicio o sin serie no hay nada que enseñar
                if (exercise.isEmpty() || setNumber < 1) return null

                WatchSnapshot(
                    routineName = json.optStringOrNull("routineName"),
                    exerciseId = json.optString("exerciseId", ""),
                    exercise = exercise,
                    setNumber = setNumber,
                    setTotal = json.optIntOrNull("setTotal"),
                    plannedReps = json.optIntOrNull("plannedReps"),
                    lastReps = json.optIntOrNull("lastReps"),
                    lastWeight = json.optDoubleOrNull("lastWeight"),
                    nextExercise = json.optStringOrNull("nextExercise"),
                    doneSets = json.optInt("doneSets", 0),
                    plannedSets = json.optInt("plannedSets", 0),
                    restState = json.optString("restState", "none"),
                    restEndsAtMs = json.optLongOrNull("restEndsAtMs"),
                    restTotalSeconds = json.optIntOrNull("restTotalSeconds"),
                    restRemainingSeconds = json.optIntOrNull("restRemainingSeconds"),
                )
            } catch (e: Exception) {
                null
            }
        }
    }
}

// Una serie que apunta el reloj y que el móvil guarda en el entrenamiento
data class WatchCommand(
    val id: String,
    val createdAtMs: Long,
    val exerciseId: String,
    val exerciseName: String,
    val reps: Int,
    val weight: Double,
    val rpe: Int?,
    val note: String?,
) {
    fun toJson(): String = JSONObject().apply {
        put("id", id)
        put("type", "setDone")
        put("createdAtMs", createdAtMs)
        put("exerciseId", exerciseId)
        put("exerciseName", exerciseName)
        put("reps", reps)
        put("weight", weight)
        rpe?.let { put("rpe", it) }
        if (!note.isNullOrBlank()) put("note", note)
    }.toString()

    companion object {
        // La serie que sale de lo que ha apuntado Marta en el reloj. El id hace que el móvil no la
        // apunte dos veces si el canal la reenvía
        fun create(snapshot: WatchSnapshot, reps: Int, rpe: Int?, note: String?): WatchCommand = WatchCommand(
            id = UUID.randomUUID().toString(),
            createdAtMs = System.currentTimeMillis(),
            exerciseId = snapshot.exerciseId,
            exerciseName = snapshot.exercise,
            reps = reps,
            weight = snapshot.weight,
            rpe = rpe,
            note = note?.trim()?.takeIf { it.isNotEmpty() },
        )

        // Lee un comando guardado en el reloj para reenviarlo al móvil cuando vuelva la conexión
        fun fromJson(text: String): WatchCommand? {
            return try {
                val json = JSONObject(text)
                val id = json.optString("id", "")
                val reps = json.optInt("reps", 0)
                if (id.isEmpty() || reps < 1) return null

                WatchCommand(
                    id = id,
                    createdAtMs = json.optLong("createdAtMs", 0),
                    exerciseId = json.optString("exerciseId", ""),
                    exerciseName = json.optString("exerciseName", ""),
                    reps = reps,
                    weight = json.optDouble("weight", 0.0),
                    rpe = json.optIntOrNull("rpe"),
                    note = json.optStringOrNull("note"),
                )
            } catch (e: Exception) {
                null
            }
        }
    }
}

// Un número que puede venir o no: JSONObject devuelve 0 cuando falta, y para nosotros "falta" es null
private fun JSONObject.optIntOrNull(key: String): Int? = if (has(key) && !isNull(key)) getInt(key) else null

private fun JSONObject.optLongOrNull(key: String): Long? = if (has(key) && !isNull(key)) getLong(key) else null

private fun JSONObject.optDoubleOrNull(key: String): Double? = if (has(key) && !isNull(key)) getDouble(key) else null

private fun JSONObject.optStringOrNull(key: String): String? = if (has(key) && !isNull(key)) getString(key) else null
