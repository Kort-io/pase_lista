package mx.edu.utsjr.pase_lista

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattDescriptor
import android.bluetooth.BluetoothGattServer
import android.bluetooth.BluetoothGattServerCallback
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.bluetooth.le.AdvertiseCallback
import android.bluetooth.le.AdvertiseData
import android.bluetooth.le.AdvertiseSettings
import android.bluetooth.le.BluetoothLeAdvertiser
import android.bluetooth.le.BluetoothLeScanner
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanFilter
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.ParcelUuid
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.ArrayDeque
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicInteger

@SuppressLint("MissingPermission")
class TransporteBleAndroid(
    private val actividad: Activity,
    private val emitir: (Map<String, Any?>) -> Unit,
) {
    companion object {
        private val UUID_SERVICIO: UUID = UUID.fromString("7f3b1001-b7d5-4d5a-9ef1-6c6f7e2a0001")
        private val UUID_DATOS: UUID = UUID.fromString("7f3b1001-b7d5-4d5a-9ef1-6c6f7e2a0002")
        private val UUID_CCCD: UUID = UUID.fromString("00002902-0000-1000-8000-00805f9b34fb")
        private const val VERSION_TRAMA: Byte = 1
        private const val CABECERA = 9
        private const val CARGA_POR_TRAMA = 128
        private const val MAXIMO_PARTES = 4096
        private const val MAXIMO_MENSAJE = 512 * 1024
    }

    private data class ConexionCentral(
        val gatt: BluetoothGatt,
        var caracteristica: BluetoothGattCharacteristic? = null,
        val cola: ArrayDeque<ByteArray> = ArrayDeque(),
        var escribiendo: Boolean = false,
    )

    private data class ConexionPeriferica(
        val dispositivo: BluetoothDevice,
        val cola: ArrayDeque<ByteArray> = ArrayDeque(),
        var notificando: Boolean = false,
    )

    private data class Ensamble(
        val partes: Array<ByteArray?>,
        var recibidas: Int = 0,
        val creadoEn: Long = System.currentTimeMillis(),
    )

    private val gestor: BluetoothManager? =
        actividad.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
    private val adaptador: BluetoothAdapter? get() = gestor?.adapter
    private var anunciante: BluetoothLeAdvertiser? = null
    private var escaner: BluetoothLeScanner? = null
    private var servidor: BluetoothGattServer? = null
    private var caracteristicaServidor: BluetoothGattCharacteristic? = null
    private val centrales = ConcurrentHashMap<String, ConexionCentral>()
    private val perifericos = ConcurrentHashMap<String, ConexionPeriferica>()
    private val conectando = ConcurrentHashMap.newKeySet<String>()
    private val enfriamiento = ConcurrentHashMap<String, Long>()
    private val ensambles = ConcurrentHashMap<String, Ensamble>()
    private val contadorMensaje = AtomicInteger(1)
    private var activo = false
    private var idNodo = ""
    private var nombreNodo = ""

    fun permisosNecesarios(): Array<String> = when {
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.S -> arrayOf(
            Manifest.permission.BLUETOOTH_SCAN,
            Manifest.permission.BLUETOOTH_ADVERTISE,
            Manifest.permission.BLUETOOTH_CONNECT,
        )
        else -> arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
    }

    fun tienePermisos(): Boolean = permisosNecesarios().all {
        actividad.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED
    }

    fun emitirEstado(estado: String, detalle: String? = null) {
        emitir(
            buildMap {
                put("tipo", "estado")
                put("estado", estado)
                if (detalle != null) put("detalle", detalle)
            },
        )
    }

    fun iniciar(nuevoIdNodo: String, nuevoNombre: String): Map<String, Any?> {
        detener()
        idNodo = nuevoIdNodo
        nombreNodo = nuevoNombre
        val bluetooth = adaptador
            ?: return noDisponible("Este dispositivo no incluye Bluetooth Low Energy.")
        if (!bluetooth.isEnabled) {
            return noDisponible("Enciende Bluetooth y vuelve a abrir la lista.")
        }
        anunciante = bluetooth.bluetoothLeAdvertiser
        escaner = bluetooth.bluetoothLeScanner
        if (anunciante == null || escaner == null) {
            return noDisponible("El radio BLE no esta disponible en este dispositivo.")
        }
        activo = true
        abrirServidor()
        iniciarAnuncio()
        iniciarEscaneo()
        emitirEstado("activo")
        return mapOf("estado" to "activo")
    }

    private fun noDisponible(detalle: String): Map<String, Any?> {
        emitirEstado("no_disponible", detalle)
        return mapOf("estado" to "no_disponible", "detalle" to detalle)
    }

    private fun abrirServidor() {
        servidor = gestor?.openGattServer(actividad, callbackServidor)
        val caracteristica = BluetoothGattCharacteristic(
            UUID_DATOS,
            BluetoothGattCharacteristic.PROPERTY_WRITE or
                BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE or
                BluetoothGattCharacteristic.PROPERTY_NOTIFY,
            BluetoothGattCharacteristic.PERMISSION_WRITE,
        )
        caracteristica.addDescriptor(
            BluetoothGattDescriptor(
                UUID_CCCD,
                BluetoothGattDescriptor.PERMISSION_READ or BluetoothGattDescriptor.PERMISSION_WRITE,
            ),
        )
        caracteristicaServidor = caracteristica
        val servicio = android.bluetooth.BluetoothGattService(
            UUID_SERVICIO,
            android.bluetooth.BluetoothGattService.SERVICE_TYPE_PRIMARY,
        )
        servicio.addCharacteristic(caracteristica)
        servidor?.addService(servicio)
    }

    private fun iniciarAnuncio() {
        val configuracion = AdvertiseSettings.Builder()
            .setAdvertiseMode(AdvertiseSettings.ADVERTISE_MODE_LOW_LATENCY)
            .setTxPowerLevel(AdvertiseSettings.ADVERTISE_TX_POWER_MEDIUM)
            .setConnectable(true)
            .build()
        val datos = AdvertiseData.Builder()
            .setIncludeDeviceName(false)
            .addServiceUuid(ParcelUuid(UUID_SERVICIO))
            .build()
        anunciante?.startAdvertising(configuracion, datos, callbackAnuncio)
    }

    private fun iniciarEscaneo() {
        val filtro = ScanFilter.Builder().setServiceUuid(ParcelUuid(UUID_SERVICIO)).build()
        val configuracion = ScanSettings.Builder()
            .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY)
            .build()
        escaner?.startScan(listOf(filtro), configuracion, callbackEscaneo)
    }

    fun enviar(mensaje: String) {
        if (!activo || mensaje.isEmpty()) return
        val tramas = fragmentar(mensaje)
        centrales.values.forEach { conexion ->
            synchronized(conexion) {
                tramas.forEach { conexion.cola.add(it.copyOf()) }
                escribirSiguiente(conexion)
            }
        }
        perifericos.values.forEach { conexion ->
            synchronized(conexion) {
                tramas.forEach { conexion.cola.add(it.copyOf()) }
                notificarSiguiente(conexion)
            }
        }
    }

    fun detener() {
        activo = false
        try { anunciante?.stopAdvertising(callbackAnuncio) } catch (_: Exception) {}
        try { escaner?.stopScan(callbackEscaneo) } catch (_: Exception) {}
        centrales.values.forEach {
            try { it.gatt.disconnect() } catch (_: Exception) {}
            try { it.gatt.close() } catch (_: Exception) {}
        }
        centrales.clear()
        perifericos.clear()
        conectando.clear()
        enfriamiento.clear()
        ensambles.clear()
        try { servidor?.clearServices() } catch (_: Exception) {}
        try { servidor?.close() } catch (_: Exception) {}
        servidor = null
        caracteristicaServidor = null
        anunciante = null
        escaner = null
    }

    private val callbackAnuncio = object : AdvertiseCallback() {
        override fun onStartFailure(errorCode: Int) {
            emitirError("No se pudo anunciar este telefono por BLE (codigo $errorCode).")
        }
    }

    private val callbackEscaneo = object : ScanCallback() {
        override fun onScanResult(callbackType: Int, result: ScanResult) {
            if (!activo) return
            val direccion = result.device.address
            if (centrales.size >= 4) return
            if ((enfriamiento[direccion] ?: 0L) > System.currentTimeMillis()) return
            if (centrales.containsKey(direccion) || !conectando.add(direccion)) return
            try {
                result.device.connectGatt(
                    actividad,
                    false,
                    callbackGatt,
                    BluetoothDevice.TRANSPORT_LE,
                )
            } catch (_: Exception) {
                conectando.remove(direccion)
            }
        }

        override fun onScanFailed(errorCode: Int) {
            emitirError("El escaneo Bluetooth fallo (codigo $errorCode).")
        }
    }

    private val callbackGatt = object : BluetoothGattCallback() {
        override fun onConnectionStateChange(gatt: BluetoothGatt, status: Int, newState: Int) {
            val direccion = gatt.device.address
            if (status == BluetoothGatt.GATT_SUCCESS && newState == BluetoothProfile.STATE_CONNECTED) {
                centrales[direccion] = ConexionCentral(gatt)
                conectando.remove(direccion)
                gatt.requestMtu(185)
                gatt.discoverServices()
            } else if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                centrales.remove(direccion)
                conectando.remove(direccion)
                gatt.close()
                emitirDesconexion("c:$direccion")
            }
        }

        override fun onMtuChanged(gatt: BluetoothGatt, mtu: Int, status: Int) {
            if (status == BluetoothGatt.GATT_SUCCESS) gatt.discoverServices()
        }

        override fun onServicesDiscovered(gatt: BluetoothGatt, status: Int) {
            if (status != BluetoothGatt.GATT_SUCCESS) return
            val caracteristica = gatt.getService(UUID_SERVICIO)?.getCharacteristic(UUID_DATOS) ?: return
            val conexion = centrales[gatt.device.address] ?: return
            conexion.caracteristica = caracteristica
            gatt.setCharacteristicNotification(caracteristica, true)
            val descriptor = caracteristica.getDescriptor(UUID_CCCD)
            if (descriptor == null) {
                emitirConexion("c:${gatt.device.address}")
                return
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                gatt.writeDescriptor(descriptor, BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE)
            } else {
                @Suppress("DEPRECATION")
                run {
                    descriptor.value = BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
                    gatt.writeDescriptor(descriptor)
                }
            }
        }

        override fun onDescriptorWrite(gatt: BluetoothGatt, descriptor: BluetoothGattDescriptor, status: Int) {
            if (status == BluetoothGatt.GATT_SUCCESS) {
                emitirConexion("c:${gatt.device.address}")
                programarRotacion(gatt)
            }
        }

        @Deprecated("Deprecated in Java")
        override fun onCharacteristicChanged(
            gatt: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
        ) {
            @Suppress("DEPRECATION")
            recibirTrama("c:${gatt.device.address}", characteristic.value ?: return)
        }

        override fun onCharacteristicChanged(
            gatt: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
            value: ByteArray,
        ) {
            recibirTrama("c:${gatt.device.address}", value)
        }

        override fun onCharacteristicWrite(
            gatt: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
            status: Int,
        ) {
            val conexion = centrales[gatt.device.address] ?: return
            synchronized(conexion) {
                conexion.escribiendo = false
                escribirSiguiente(conexion)
            }
        }
    }

    private val callbackServidor = object : BluetoothGattServerCallback() {
        override fun onConnectionStateChange(device: BluetoothDevice, status: Int, newState: Int) {
            if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                perifericos.remove(device.address)
                emitirDesconexion("p:${device.address}")
            }
        }

        override fun onCharacteristicWriteRequest(
            device: BluetoothDevice,
            requestId: Int,
            characteristic: BluetoothGattCharacteristic,
            preparedWrite: Boolean,
            responseNeeded: Boolean,
            offset: Int,
            value: ByteArray,
        ) {
            if (characteristic.uuid == UUID_DATOS && !preparedWrite && offset == 0) {
                recibirTrama("p:${device.address}", value)
                if (responseNeeded) servidor?.sendResponse(device, requestId, BluetoothGatt.GATT_SUCCESS, 0, null)
            } else if (responseNeeded) {
                servidor?.sendResponse(device, requestId, BluetoothGatt.GATT_FAILURE, offset, null)
            }
        }

        override fun onDescriptorWriteRequest(
            device: BluetoothDevice,
            requestId: Int,
            descriptor: BluetoothGattDescriptor,
            preparedWrite: Boolean,
            responseNeeded: Boolean,
            offset: Int,
            value: ByteArray,
        ) {
            if (descriptor.uuid == UUID_CCCD) {
                perifericos[device.address] = ConexionPeriferica(device)
                emitirConexion("p:${device.address}")
                if (responseNeeded) servidor?.sendResponse(device, requestId, BluetoothGatt.GATT_SUCCESS, 0, null)
            } else if (responseNeeded) {
                servidor?.sendResponse(device, requestId, BluetoothGatt.GATT_FAILURE, offset, null)
            }
        }

        override fun onNotificationSent(device: BluetoothDevice, status: Int) {
            val conexion = perifericos[device.address] ?: return
            synchronized(conexion) {
                conexion.notificando = false
                notificarSiguiente(conexion)
            }
        }
    }

    private fun escribirSiguiente(conexion: ConexionCentral) {
        if (conexion.escribiendo || conexion.cola.isEmpty()) return
        val caracteristica = conexion.caracteristica ?: return
        val datos = conexion.cola.removeFirst()
        val inicio = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            conexion.gatt.writeCharacteristic(
                caracteristica,
                datos,
                BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT,
            ) == android.bluetooth.BluetoothStatusCodes.SUCCESS
        } else {
            @Suppress("DEPRECATION")
            run {
                caracteristica.writeType = BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT
                caracteristica.value = datos
                conexion.gatt.writeCharacteristic(caracteristica)
            }
        }
        conexion.escribiendo = inicio
        if (!inicio) emitirError("No se pudo escribir a un dispositivo cercano.")
    }

    private fun notificarSiguiente(conexion: ConexionPeriferica) {
        if (conexion.notificando || conexion.cola.isEmpty()) return
        val caracteristica = caracteristicaServidor ?: return
        val datos = conexion.cola.removeFirst()
        val inicio = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            servidor?.notifyCharacteristicChanged(conexion.dispositivo, caracteristica, false, datos) ==
                android.bluetooth.BluetoothStatusCodes.SUCCESS
        } else {
            @Suppress("DEPRECATION")
            run {
                caracteristica.value = datos
                servidor?.notifyCharacteristicChanged(conexion.dispositivo, caracteristica, false) == true
            }
        }
        conexion.notificando = inicio
        if (!inicio) emitirError("No se pudo notificar a un dispositivo cercano.")
    }

    private fun fragmentar(mensaje: String): List<ByteArray> {
        val contenido = mensaje.toByteArray(Charsets.UTF_8)
        require(contenido.size <= MAXIMO_MENSAJE) { "Mensaje BLE demasiado grande" }
        val total = maxOf(1, (contenido.size + CARGA_POR_TRAMA - 1) / CARGA_POR_TRAMA)
        val id = contadorMensaje.getAndIncrement()
        return (0 until total).map { indice ->
            val inicio = indice * CARGA_POR_TRAMA
            val fin = minOf(contenido.size, inicio + CARGA_POR_TRAMA)
            val carga = contenido.copyOfRange(inicio, fin)
            ByteBuffer.allocate(CABECERA + carga.size)
                .order(ByteOrder.BIG_ENDIAN)
                .put(VERSION_TRAMA)
                .putInt(id)
                .putShort(indice.toShort())
                .putShort(total.toShort())
                .put(carga)
                .array()
        }
    }

    private fun recibirTrama(origen: String, datos: ByteArray) {
        if (datos.size < CABECERA) return
        val buffer = ByteBuffer.wrap(datos).order(ByteOrder.BIG_ENDIAN)
        if (buffer.get() != VERSION_TRAMA) return
        val id = buffer.int
        val indice = buffer.short.toInt() and 0xffff
        val total = buffer.short.toInt() and 0xffff
        if (total !in 1..MAXIMO_PARTES || indice >= total) return
        val carga = ByteArray(buffer.remaining())
        buffer.get(carga)
        val clave = "$origen:$id"
        if (ensambles.size > 128) limpiarEnsamblesAntiguos()
        val ensamble = ensambles.computeIfAbsent(clave) { Ensamble(arrayOfNulls(total)) }
        if (ensamble.partes.size != total || ensamble.partes[indice] != null) return
        ensamble.partes[indice] = carga
        ensamble.recibidas += 1
        if (ensamble.recibidas != total) return
        val salida = ByteArrayOutputStream()
        ensamble.partes.forEach { parte -> if (parte != null) salida.write(parte) }
        ensambles.remove(clave)
        val bytes = salida.toByteArray()
        if (bytes.size > MAXIMO_MENSAJE) return
        emitir(mapOf("tipo" to "datos", "mensaje" to bytes.toString(Charsets.UTF_8)))
    }

    private fun limpiarEnsamblesAntiguos() {
        val limite = System.currentTimeMillis() - 60_000
        ensambles.entries.removeIf { it.value.creadoEn < limite }
        if (ensambles.size > 128) ensambles.clear()
    }

    private fun programarRotacion(gatt: BluetoothGatt) {
        val direccion = gatt.device.address
        Handler(Looper.getMainLooper()).postDelayed({
            if (!activo || centrales[direccion]?.gatt !== gatt) return@postDelayed
            enfriamiento[direccion] = System.currentTimeMillis() + 25_000
            gatt.disconnect()
        }, 20_000)
    }

    private fun emitirConexion(id: String) = emitir(mapOf("tipo" to "conectado", "id" to id))
    private fun emitirDesconexion(id: String) = emitir(mapOf("tipo" to "desconectado", "id" to id))
    private fun emitirError(detalle: String) = emitir(mapOf("tipo" to "error", "detalle" to detalle))
}
