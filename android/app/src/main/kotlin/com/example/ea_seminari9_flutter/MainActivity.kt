package com.example.ea_seminari9_flutter

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity (y no FlutterActivity) hace falta para que Health Connect pueda abrir su ventana de permisos.
// Además atiende el canal 'spotter/home_widget': guarda el estado del widget de la pantalla de inicio y lo refresca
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
    }
}
