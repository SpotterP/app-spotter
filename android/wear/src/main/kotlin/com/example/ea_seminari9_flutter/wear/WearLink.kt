package com.example.ea_seminari9_flutter.wear

import android.content.Context
import android.net.Uri
import android.util.Log
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import org.json.JSONArray

// El canal de datos del reloj con el móvil. Lee el entreno en curso que publica el móvil
// ('/spotter/snapshot') y le manda las series apuntadas ('/spotter/command/<id>').
// Lo que no se puede entregar se queda en el reloj y se reenvía al recuperar la conexión: la serie
// no se pierde, y el id del comando hace que el móvil no la apunte dos veces.
object WearLink {
    private const val SNAPSHOT_PATH = "/spotter/snapshot"
    private const val COMMAND_PREFIX = "/spotter/command/"
    private const val JSON_KEY = "json"
    private const val PREFS = "wear_link"
    private const val QUEUE_KEY = "pending_commands"
    private const val TAG = "WearLink"

    // Las series apuntadas que el móvil todavía no ha confirmado
    private val queue = ArrayDeque<WatchCommand>()
    private var loaded = false

    // Escucha el entreno en curso. Cada vez que el móvil publica algo nuevo, se avisa con el estado
    // (o null cuando el móvil quita el entreno)
    fun listen(context: Context, onSnapshot: (WatchSnapshot?) -> Unit) {
        load(context)
        read(context, onSnapshot)
        // Al volver la conexión, las series que esperaban se reenvían
        retry(context)

        Wearable.getDataClient(context.applicationContext).addListener { event ->
            for (i in 0 until event.count) {
                val dataEvent = event.get(i)
                if (dataEvent.type != DataEvent.TYPE_CHANGED) continue
                if (dataEvent.dataItem.uri.path != SNAPSHOT_PATH) continue

                val json = DataMapItem.fromDataItem(dataEvent.dataItem).dataMap.getString(JSON_KEY)
                onSnapshot(json?.let { WatchSnapshot.fromJson(it) })
                // Con el móvil cerca, es el momento de soltar lo que esperaba
                retry(context)
            }
        }

        // Y también al arrancar la app del reloj: el móvil puede tener una serie esperando
        Wearable.getDataClient(context.applicationContext).dataItems.addOnSuccessListener { buffer ->
            for (i in 0 until buffer.count) {
                val item = buffer.get(i)
                if (item.uri.path == SNAPSHOT_PATH) {
                    val json = DataMapItem.fromDataItem(item).dataMap.getString(JSON_KEY)
                    onSnapshot(json?.let { WatchSnapshot.fromJson(it) })
                }
            }
        }
    }

    // Lee el último estado publicado, sin esperar a que cambie
    private fun read(context: Context, onSnapshot: (WatchSnapshot?) -> Unit) {
        Wearable.getDataClient(context.applicationContext)
            .getDataItem(Uri.parse("wear://*/$SNAPSHOT_PATH"))
            .addOnSuccessListener { item ->
                val json = item?.let { DataMapItem.fromDataItem(it).dataMap.getString(JSON_KEY) }
                onSnapshot(json?.let { WatchSnapshot.fromJson(it) })
            }
            .addOnFailureListener { Log.w(TAG, "No se puede leer el entreno del móvil", it) }
    }

    // Manda una serie al móvil. Primero se guarda en el reloj: si ahora no hay conexión, se reenvía
    fun send(context: Context, command: WatchCommand) {
        load(context)
        queue.addLast(command)
        save(context)
        retry(context)
    }

    // Cuántas series están esperando al móvil
    fun pendingCount(context: Context): Int {
        load(context)
        return queue.size
    }

    // Reenvía lo que esté esperando. Lo que se entrega se quita de la lista
    fun retry(context: Context) {
        load(context)
        if (queue.isEmpty()) return

        val dataClient = Wearable.getDataClient(context.applicationContext)
        for (command in queue.toList()) {
            val request = PutDataMapRequest.create("$COMMAND_PREFIX${command.id}").apply {
                dataMap.putString(JSON_KEY, command.toJson())
            }.asPutDataRequest()

            dataClient.putDataItem(request)
                .addOnSuccessListener {
                    queue.remove(command)
                    save(context)
                }
                .addOnFailureListener { Log.w(TAG, "La serie espera a que vuelva la conexión con el móvil", it) }
        }
    }

    private fun load(context: Context) {
        if (loaded) return
        loaded = true
        val saved = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(QUEUE_KEY, null) ?: return
        try {
            val array = JSONArray(saved)
            for (i in 0 until array.length()) {
                WatchCommand.fromJson(array.optString(i, ""))?.let { queue.addLast(it) }
            }
        } catch (e: Exception) {
            Log.w(TAG, "No se pueden leer las series guardadas", e)
        }
    }

    private fun save(context: Context) {
        val array = JSONArray()
        for (command in queue) array.put(command.toJson())
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(QUEUE_KEY, array.toString()).apply()
    }
}
