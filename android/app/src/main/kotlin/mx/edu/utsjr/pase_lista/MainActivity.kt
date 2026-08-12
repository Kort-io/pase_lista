package mx.edu.utsjr.pase_lista

import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CANAL = "mx.edu.utsjr.pase_lista/bluetooth"
        private const val SOLICITUD_PERMISOS = 4107
    }

    private lateinit var canal: MethodChannel
    private lateinit var transporte: TransporteBleAndroid
    private var inicioPendiente: Pair<String, String>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        canal = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CANAL)
        transporte = TransporteBleAndroid(this) { evento ->
            runOnUiThread { canal.invokeMethod("evento", evento) }
        }
        canal.setMethodCallHandler { llamada, resultado ->
            when (llamada.method) {
                "iniciar" -> {
                    val idNodo = llamada.argument<String>("idNodo").orEmpty()
                    val nombre = llamada.argument<String>("nombre").orEmpty()
                    if (!transporte.tienePermisos()) {
                        inicioPendiente = idNodo to nombre
                        requestPermissions(transporte.permisosNecesarios(), SOLICITUD_PERMISOS)
                        transporte.emitirEstado("solicitando_permisos")
                        resultado.success(mapOf("estado" to "solicitando_permisos"))
                    } else {
                        resultado.success(transporte.iniciar(idNodo, nombre))
                    }
                }
                "enviar" -> {
                    val mensaje = llamada.argument<String>("mensaje").orEmpty()
                    transporte.enviar(mensaje)
                    resultado.success(null)
                }
                "detener" -> {
                    transporte.detener()
                    resultado.success(null)
                }
                else -> resultado.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != SOLICITUD_PERMISOS) return
        val concedidos = grantResults.isNotEmpty() &&
            grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        val pendiente = inicioPendiente
        inicioPendiente = null
        if (concedidos && pendiente != null) {
            transporte.iniciar(pendiente.first, pendiente.second)
        } else {
            transporte.emitirEstado(
                "no_disponible",
                "Se necesitan permisos de dispositivos cercanos para pasar lista.",
            )
        }
    }

    override fun onDestroy() {
        if (::transporte.isInitialized) transporte.detener()
        super.onDestroy()
    }
}
