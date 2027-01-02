package com.example.ea_seminari9_flutter

import android.content.Context
import android.net.Uri
import android.util.Log
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import org.json.JSONArray
import org.json.JSONObject

// El puente con el reloj Wear OS (tarjeta app-spotter#191). El móvil es la única fuente de verdad:
// publica lo que toca en un DataItem ('/spotter/snapshot') y apunta las series que llegan del reloj,
// que viajan como un DataItem por serie ('/spotter/command/<id>').
// El canal de datos guarda lo que no se puede entregar y lo sincroniza cuando vuelve la conexión:
// las series apuntadas sin reloj cerca no se pierden, ni las que apunta el reloj sin el móvil cerca.
object WearLink {
    // Dónde viaja el estado del entreno y dónde las series que apunta el reloj
    const val SNAPSHOT_PATH = "/spotter/snapshot"
    const val COMMAND_PATH_PREFIX = "/spotter/command/"
    // La clave del mapa de datos que lleva el JSON del contrato
    const val JSON_KEY = "json"

    private const val TAG = "WearLink"
    private const val PREFS = "wear_link"
    private const val PENDING_KEY = "pending_commands"

    // Lo que atiende los comandos que llegan del reloj (el canal de Flutter). Es null hasta que
    // la app de Flutter empieza a escuchar
    private var handler: ((String) -> Unit)? = null
    private var attached = false

    // El reloj puede mandar una serie con la app cerrada: se queda guardada hasta que Flutter escucha
    private val pending = ArrayDeque<String>()
    private var loaded = false

    // Publica en el reloj el ejercicio y la serie que tocan. Si no hay reloj cerca, el canal de datos
    // lo entrega cuando lo haya
    fun publish(context: Context, json: String) {
        val request = PutDataMapRequest.create(SNAPSHOT_PATH).apply {
            dataMap.putString(JSON_KEY, json)
        }.asPutDataRequest()
        Wearable.getDataClient(context.applicationContext).putDataItem(request)
    }

    // Quita el entreno del reloj al guardar o descartar (el reloj vuelve a "sin entrenamiento")
    fun clear(context: Context) {
        Wearable.getDataClient(context.applicationContext).deleteDataItems(Uri.parse("wear://*/$SNAPSHOT_PATH"))
    }

    // Empieza a escuchar el reloj y suelta las series que se quedaron esperando
    fun listen(context: Context, onCommand: (String) -> Unit) {
        handler = onCommand
        attach(context.applicationContext)
        loadPending(context.applicationContext)
        flush(context.applicationContext)
    }

    // Deja de escuchar (la pantalla del entreno se ha cerrado)
    fun stop() {
        handler = null
    }

    private fun attach(context: Context) {
        if (attached) return
        attached = true
        Wearable.getDataClient(context).addListener { event ->
            for (i in 0 until event.count) {
                val dataEvent = event.get(i)
                if (dataEvent.type == DataEvent.TYPE_CHANGED) {
                    val path = dataEvent.dataItem.uri.path ?: continue
                    if (!path.startsWith(COMMAND_PATH_PREFIX)) continue

                    val json = DataMapItem.fromDataItem(dataEvent.dataItem).dataMap.getString(JSON_KEY)
                    // Se apunta antes de borrar: si el móvil se cierra en medio, la serie sigue aquí
                    if (json != null) {
                        loadPending(context)
                        pending.addLast(json)
                        flush(context)
                    }
                    // Borrar el comando hace que el canal de datos no lo vuelva a entregar
                    Wearable.getDataClient(context).deleteDataItems(dataEvent.dataItem.uri)
                }
            }
        }
    }

    // Entrega a Flutter lo que haya esperando, en orden. Se entrega y se quita: el móvil apunta la
    // serie con su id, así un reenvío nunca la apunta dos veces
    private fun flush(context: Context) {
        val listener = handler ?: return
        while (pending.isNotEmpty()) {
            listener(pending.first())
            pending.removeFirst()
        }
        savePending(context)
    }

    private fun loadPending(context: Context) {
        if (loaded) return
        loaded = true
        val saved = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(PENDING_KEY, null) ?: return
        try {
            val array = JSONArray(saved)
            for (i in 0 until array.length()) {
                val json = array.optString(i, null)
                if (json != null) pending.addLast(json)
            }
        } catch (e: Exception) {
            Log.w(TAG, "No se pueden leer los comandos guardados del reloj", e)
        }
    }

    private fun savePending(context: Context) {
        val array = JSONArray()
        for (json in pending) array.put(json)
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(PENDING_KEY, array.toString()).apply()
    }
}
