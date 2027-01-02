package com.example.ea_seminari9_flutter

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

// FlutterFragmentActivity (y no FlutterActivity) hace falta para que Health Connect pueda abrir su ventana de permisos.
// Además atiende los canales 'spotter/home_widget' (el widget de la pantalla de inicio) y 'spotter/watch'
// (el reloj Wear OS: publica el entreno en curso y apunta las series que llegan del reloj)
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "spotter/home_widget")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "update" -> {
                        val state = call.arguments as? Map<*, *>
                        if (state == null) {
                            result.error("bad_args", "El estado del widget tiene que ser un mapa", null)
                        } else {
                            HomeWidgetStore.save(this, state)
                            SpotterWidgetProvider.refreshAll(this)
                            result.success(null)
                        }
                    }
                    "clear" -> {
                        HomeWidgetStore.clear(this)
                        SpotterWidgetProvider.refreshAll(this)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        // El reloj: 'update' publica el entreno en curso, 'clear' lo quita y 'listen' empieza a recibir
        // las series que apunta el reloj (también las que se quedaron sin entregar)
        val wearChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "spotter/watch")
        wearChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "update" -> {
                    val state = call.arguments as? Map<*, *>
                    if (state == null) {
                        result.error("bad_args", "El estado del reloj tiene que ser un mapa", null)
                    } else {
                        WearLink.publish(this, JSONObject(state).toString())
                        result.success(null)
                    }
                }
                "clear" -> {
                    WearLink.clear(this)
                    result.success(null)
                }
                "listen" -> {
                    WearLink.listen(this) { json ->
                        // Los comandos se entregan en el hilo de la interfaz, como pide Flutter
                        runOnUiThread {
                            wearChannel.invokeMethod("command", toFlutterMap(json))
                        }
                    }
                    result.success(null)
                }
                "stop" -> {
                    WearLink.stop()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    // El JSON del contrato, como mapa que entiende Flutter (Map, List y tipos básicos)
    private fun toFlutterMap(json: String): Map<String, Any?>? {
        return try {
            JSONObject(json).toMap()
        } catch (e: Exception) {
            null
        }
    }

    private fun JSONObject.toMap(): Map<String, Any?> {
        val map = LinkedHashMap<String, Any?>()
        for (key in keys()) {
            map[key] = flutterValue(get(key))
        }
        return map
    }

    private fun flutterValue(value: Any?): Any? = when (value) {
        null, JSONObject.NULL -> null
        is JSONArray -> (0 until value.length()).map { flutterValue(value.opt(it)) }
        is JSONObject -> value.toMap()
        else -> value
    }
}
