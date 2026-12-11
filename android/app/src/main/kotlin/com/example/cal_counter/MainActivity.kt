package com.example.cal_counter

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Widget «Balance del día» (BalanceWidget.kt): la app le envía los
        // datos del día cada vez que cambian.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, BalanceWidget.CANAL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "mostrarBalance" -> {
                        val datos = call.arguments as? Map<*, *>
                        if (datos == null) {
                            result.error("argumentos", "Faltan los datos del día", null)
                        } else {
                            BalanceWidget.guardar(applicationContext, datos)
                            BalanceWidget.actualizarTodos(applicationContext)
                            result.success(null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
