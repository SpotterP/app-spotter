package com.example.ea_seminari9_flutter

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import java.util.Locale

// Guarda en SharedPreferences el estado del widget de la pantalla de inicio que manda Dart
// (canal 'spotter/home_widget', tarjeta #274). Los números van como enteros largos y el texto
// como String; un valor null no se guarda y al leerlo vuelve a ser null
object HomeWidgetStore {
    const val PREFS = "spotter_home_widget"

    private fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    // Guarda el estado completo: se borra el anterior antes para no dejar claves de otro modo
    fun save(context: Context, state: Map<*, *>) {
        val editor = prefs(context).edit().clear()
        for ((key, value) in state) {
            val name = key as? String ?: continue
            when (value) {
                null -> Unit
                is Number -> editor.putLong(name, value.toLong())
                is Boolean -> editor.putBoolean(name, value)
                else -> editor.putString(name, value.toString())
            }
        }
        editor.apply()
    }

    // Borra el estado guardado: el widget vuelve al texto neutro
    fun clear(context: Context) {
        prefs(context).edit().clear().apply()
    }

    fun read(context: Context): Map<String, Any?> = prefs(context).all

    fun number(state: Map<String, Any?>, key: String): Long? = (state[key] as? Number)?.toLong()

    fun text(state: Map<String, Any?>, key: String): String? = state[key] as? String
}

// Widget de la pantalla de inicio (tarjeta #274): enseña la rutina que toca hoy o, mientras se
// entrena, el ejercicio, la serie y el descanso. Al tocarlo se abre Spotter
class SpotterWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        val views = buildViews(context)
        for (appWidgetId in appWidgetIds) appWidgetManager.updateAppWidget(appWidgetId, views)
    }

    companion object {
        // Refresca todos los widgets de Spotter que haya en la pantalla de inicio
        fun refreshAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, SpotterWidgetProvider::class.java))
            if (ids.isEmpty()) return

            val views = buildViews(context)
            for (id in ids) manager.updateAppWidget(id, views)
        }

        // Pinta el widget con el estado guardado: planned (la rutina de hoy), workout (el entreno
        // en curso) o el texto neutro si no hay nada publicado
        fun buildViews(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.spotter_widget)
            val state = HomeWidgetStore.read(context)

            // Al tocar cualquier parte del widget se abre la app
            val intent = Intent(context, MainActivity::class.java)
            var flags = PendingIntent.FLAG_UPDATE_CURRENT
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) flags = flags or PendingIntent.FLAG_IMMUTABLE
            views.setOnClickPendingIntent(R.id.widget_root, PendingIntent.getActivity(context, 0, intent, flags))

            val mode = HomeWidgetStore.text(state, "mode")
            val routine = HomeWidgetStore.text(state, "routineName")

            if (mode == "workout") {
                renderWorkout(views, state, routine)
            } else if (mode == "planned" && !routine.isNullOrBlank()) {
                renderPlanned(views, state, routine)
            } else {
                views.setTextViewText(R.id.widget_label, context.getString(R.string.spotter_widget_label))
                views.setTextViewText(R.id.widget_title, context.getString(R.string.spotter_widget_empty))
                views.setViewVisibility(R.id.widget_subtitle, View.GONE)
                views.setViewVisibility(R.id.widget_rest, View.GONE)
            }
            return views
        }

        // Antes de entrenar: "Hoy toca" y el nombre de la rutina, con el número de ejercicios y los primeros
        private fun renderPlanned(views: RemoteViews, state: Map<String, Any?>, routine: String) {
            views.setTextViewText(R.id.widget_label, "Hoy toca")
            views.setTextViewText(R.id.widget_title, routine)

            val subtitle = plannedSubtitle(state)
            if (subtitle == null) {
                views.setViewVisibility(R.id.widget_subtitle, View.GONE)
            } else {
                views.setViewVisibility(R.id.widget_subtitle, View.VISIBLE)
                views.setTextViewText(R.id.widget_subtitle, subtitle)
            }
            views.setViewVisibility(R.id.widget_rest, View.GONE)
        }

        private fun plannedSubtitle(state: Map<String, Any?>): String? {
            val count = HomeWidgetStore.number(state, "exerciseCount")?.toInt()
            val first = HomeWidgetStore.text(state, "firstExercises")?.takeIf { it.isNotBlank() }
            val countText = when {
                count == null -> null
                count == 1 -> "1 ejercicio"
                else -> "$count ejercicios"
            }
            return listOfNotNull(countText, first).joinToString(" · ").takeIf { it.isNotEmpty() }
        }

        // Entrenando: el nombre de la rutina arriba, el ejercicio, la serie y el descanso
        private fun renderWorkout(views: RemoteViews, state: Map<String, Any?>, routine: String?) {
            views.setTextViewText(R.id.widget_label, routine?.takeIf { it.isNotBlank() } ?: "Entrenando")
            views.setTextViewText(R.id.widget_title, HomeWidgetStore.text(state, "exercise") ?: "Entreno en curso")
            views.setTextViewText(R.id.widget_subtitle, setLine(state))
            views.setViewVisibility(R.id.widget_subtitle, View.VISIBLE)

            val rest = restLine(state)
            if (rest == null) {
                views.setViewVisibility(R.id.widget_rest, View.GONE)
            } else {
                views.setViewVisibility(R.id.widget_rest, View.VISIBLE)
                views.setTextViewText(R.id.widget_rest, rest)
            }
        }

        // "Serie X de Y", o solo "Serie X" si el total no se sabe (ejercicio añadido sobre la marcha)
        private fun setLine(state: Map<String, Any?>): String {
            val number = HomeWidgetStore.number(state, "setNumber")?.toInt() ?: 1
            val total = HomeWidgetStore.number(state, "setTotal")?.toInt()
            return if (total == null) "Serie $number" else "Serie $number de $total"
        }

        // El descanso como en la pantalla de bloqueo: corriendo con su duración, en pausa con lo que queda
        private fun restLine(state: Map<String, Any?>): String? {
            val restState = HomeWidgetStore.text(state, "restState")
            val total = HomeWidgetStore.number(state, "restTotalSeconds")?.toInt()
            val remaining = HomeWidgetStore.number(state, "restRemainingSeconds")?.toInt()
            return when (restState) {
                "running" -> total?.let { "Descanso ${clock(it)}" } ?: "Descanso"
                "paused" -> remaining?.let { "Descanso en pausa · $it s" } ?: "Descanso en pausa"
                else -> null
            }
        }

        // Segundos como m:ss, igual que el panel del descanso de la app
        private fun clock(seconds: Int): String {
            val safe = if (seconds < 0) 0 else seconds
            return String.format(Locale.US, "%d:%02d", safe / 60, safe % 60)
        }
    }
}
