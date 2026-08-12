import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../datos/almacen_local.dart';
import '../dominio/modelos.dart';
import '../dominio/motor_propagacion.dart';
import '../infraestructura/transporte_bluetooth.dart';

enum EstadoRadio { detenido, solicitandoPermiso, activo, noDisponible, error }

class ControladorLista extends ChangeNotifier {
  ControladorLista({
    AlmacenLocal? almacen,
    TransporteBluetooth? transporte,
    DateTime Function()? reloj,
  }) : _almacen = almacen ?? AlmacenLocal(),
       _transporte = transporte ?? CanalBluetoothNativo(),
       _reloj = reloj ?? DateTime.now;

  final AlmacenLocal _almacen;
  final TransporteBluetooth _transporte;
  final DateTime Function() _reloj;
  final List<SesionLista> _sesiones = [];
  final Set<String> _conexiones = {};
  StreamSubscription<EventoBluetooth>? _suscripcion;
  Timer? _reenvioPendiente;
  MotorPropagacion? _motor;

  bool cargando = true;
  PerfilLocal? perfil;
  SesionLista? sesionActual;
  EstadoRadio estadoRadio = EstadoRadio.detenido;
  String detalleRadio = 'Bluetooth detenido';

  List<SesionLista> get sesiones => List.unmodifiable(_sesiones);
  int get conexiones => _conexiones.length;
  bool get sesionEnCurso => sesionActual?.activa == true && _motor != null;

  Future<void> inicializar() async {
    perfil = await _almacen.cargarPerfil();
    _sesiones
      ..clear()
      ..addAll(await _almacen.cargarSesiones());
    _suscripcion = _transporte.eventos.listen(_procesarEvento);
    cargando = false;
    notifyListeners();
  }

  Future<String?> guardarPerfil({
    required String nombre,
    required String matricula,
  }) async {
    final nombreLimpio = nombre.trim().replaceAll(RegExp(r'\s+'), ' ');
    final matriculaLimpia = normalizarMatricula(matricula);
    if (nombreLimpio.length < 3) return 'Escribe tu nombre completo.';
    if (matriculaLimpia.length < 3) return 'Escribe una matricula valida.';
    perfil = PerfilLocal(
      nombre: nombreLimpio,
      matricula: matriculaLimpia,
      dispositivoId:
          perfil?.dispositivoId ?? await _almacen.obtenerDispositivoId(),
    );
    await _almacen.guardarPerfil(perfil!);
    notifyListeners();
    return null;
  }

  Future<String?> crearSesion(String nombre) async {
    final nombreLimpio = nombre.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (nombreLimpio.length < 3) {
      return 'Escribe el nombre de la clase o actividad.';
    }
    final sesion = SesionLista(
      codigo: _generarCodigo(),
      nombre: nombreLimpio,
      creadaEnUtc: _reloj().toUtc(),
      anfitrion: true,
      activa: true,
      registros: const {},
    );
    await _activarSesion(sesion);
    return null;
  }

  Future<String?> unirse(String codigo) async {
    final limpio = codigo.trim().toUpperCase().replaceAll(
      RegExp(r'[^A-Z2-9]'),
      '',
    );
    if (limpio.length != 8) return 'El codigo debe tener ocho caracteres.';
    final existente = _sesiones
        .where((sesion) => sesion.codigo == limpio)
        .firstOrNull;
    final sesion =
        existente?.copiarCon(activa: true) ??
        SesionLista(
          codigo: limpio,
          nombre: 'Lista $limpio',
          creadaEnUtc: _reloj().toUtc(),
          anfitrion: false,
          activa: true,
          registros: const {},
        );
    await _activarSesion(sesion);
    return null;
  }

  Future<void> _activarSesion(SesionLista sesion) async {
    final perfilActual = perfil;
    if (perfilActual == null) return;
    _motor = MotorPropagacion(
      codigoSesion: sesion.codigo,
      idNodo: perfilActual.dispositivoId,
      iniciales: sesion.registros.values,
    );
    _motor!.registrar(RegistroPresencia.desdePerfil(perfilActual, _reloj()));
    sesionActual = sesion.copiarCon(
      activa: true,
      registros: {
        for (final registro in _motor!.registros) registro.id: registro,
      },
    );
    _guardarSesionActualEnLista();
    await _persistir();
    estadoRadio = EstadoRadio.solicitandoPermiso;
    detalleRadio = 'Preparando Bluetooth';
    notifyListeners();
    try {
      final respuesta = await _transporte.iniciar(
        idNodo: perfilActual.dispositivoId,
        nombre: perfilActual.nombre,
      );
      final estado = respuesta['estado'] as String?;
      if (estado == 'activo') {
        estadoRadio = EstadoRadio.activo;
        detalleRadio = 'Buscando dispositivos cercanos';
      } else if (estado == 'solicitando_permisos') {
        estadoRadio = EstadoRadio.solicitandoPermiso;
        detalleRadio = 'Autoriza dispositivos cercanos';
      } else if (estado == 'no_disponible') {
        estadoRadio = EstadoRadio.noDisponible;
        detalleRadio = (respuesta['detalle'] as String?) ?? 'BLE no disponible';
      }
    } catch (error) {
      estadoRadio = EstadoRadio.error;
      detalleRadio = 'No fue posible iniciar Bluetooth';
    }
    notifyListeners();
  }

  Future<void> sincronizarAhora() async {
    final motor = _motor;
    if (motor == null) return;
    try {
      await _transporte.enviar(motor.crearMensaje());
    } catch (_) {
      estadoRadio = EstadoRadio.error;
      detalleRadio = 'No se pudo enviar la lista';
      notifyListeners();
    }
  }

  Future<void> finalizarSesion() async {
    _reenvioPendiente?.cancel();
    await _transporte.detener();
    final actual = sesionActual;
    if (actual != null) {
      sesionActual = actual.copiarCon(activa: false);
      _guardarSesionActualEnLista();
      await _persistir();
    }
    sesionActual = null;
    _motor = null;
    _conexiones.clear();
    estadoRadio = EstadoRadio.detenido;
    detalleRadio = 'Bluetooth detenido';
    notifyListeners();
  }

  void abrirHistorial(SesionLista sesion) {
    sesionActual = sesion.copiarCon(activa: false);
    _motor = null;
    _conexiones.clear();
    estadoRadio = EstadoRadio.detenido;
    detalleRadio = 'Lista guardada en este telefono';
    notifyListeners();
  }

  void cerrarHistorial() {
    if (sesionEnCurso) return;
    sesionActual = null;
    notifyListeners();
  }

  String crearCsv() {
    final sesion = sesionActual;
    if (sesion == null) return '';
    final lineas = <String>['Nombre,Matricula,Hora UTC'];
    final registros = sesion.registros.values.toList()
      ..sort(
        (a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()),
      );
    for (final registro in registros) {
      final nombre = registro.nombre.replaceAll('"', '""');
      lineas.add(
        '"$nombre",${registro.matricula},${registro.marcadoEnUtc.toIso8601String()}',
      );
    }
    return lineas.join('\r\n');
  }

  void _procesarEvento(EventoBluetooth evento) {
    switch (evento.tipo) {
      case TipoEventoBluetooth.estado:
        final estado = evento.datos['estado'] as String?;
        if (estado == 'activo') {
          estadoRadio = EstadoRadio.activo;
          detalleRadio = 'Buscando dispositivos cercanos';
        } else if (estado == 'solicitando_permisos') {
          estadoRadio = EstadoRadio.solicitandoPermiso;
          detalleRadio = 'Autoriza dispositivos cercanos';
        } else if (estado == 'no_disponible') {
          estadoRadio = EstadoRadio.noDisponible;
          detalleRadio =
              (evento.datos['detalle'] as String?) ?? 'BLE no disponible';
        }
      case TipoEventoBluetooth.conectado:
        final id =
            evento.datos['id'] as String? ??
            'conexion-${_conexiones.length + 1}';
        _conexiones.add(id);
        detalleRadio =
            'Intercambiando con ${_conexiones.length} dispositivo(s)';
        unawaited(sincronizarAhora());
      case TipoEventoBluetooth.desconectado:
        final id = evento.datos['id'] as String?;
        if (id != null) _conexiones.remove(id);
        detalleRadio = _conexiones.isEmpty
            ? 'Buscando dispositivos cercanos'
            : 'Intercambiando con ${_conexiones.length} dispositivo(s)';
      case TipoEventoBluetooth.datos:
        final mensaje = evento.datos['mensaje'] as String?;
        if (mensaje != null) _mezclarMensaje(mensaje);
      case TipoEventoBluetooth.error:
        estadoRadio = EstadoRadio.error;
        detalleRadio =
            evento.datos['detalle'] as String? ?? 'Error de Bluetooth';
    }
    notifyListeners();
  }

  void _mezclarMensaje(String mensaje) {
    final motor = _motor;
    if (motor == null) return;
    final resultado = motor.procesar(mensaje);
    if (!resultado.cambio) return;
    final actual = sesionActual;
    if (actual == null) return;
    sesionActual = actual.copiarCon(
      registros: {
        for (final registro in motor.registros) registro.id: registro,
      },
    );
    _guardarSesionActualEnLista();
    unawaited(_persistir());
    _reenvioPendiente?.cancel();
    _reenvioPendiente = Timer(const Duration(milliseconds: 350), () {
      unawaited(sincronizarAhora());
    });
  }

  void _guardarSesionActualEnLista() {
    final actual = sesionActual;
    if (actual == null) return;
    final indice = _sesiones.indexWhere(
      (sesion) => sesion.codigo == actual.codigo,
    );
    if (indice < 0) {
      _sesiones.insert(0, actual);
    } else {
      _sesiones[indice] = actual;
    }
  }

  Future<void> _persistir() => _almacen.guardarSesiones(_sesiones);

  String _generarCodigo() {
    const alfabeto = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final aleatorio = Random.secure();
    return List.generate(
      8,
      (_) => alfabeto[aleatorio.nextInt(alfabeto.length)],
    ).join();
  }

  @override
  void dispose() {
    _reenvioPendiente?.cancel();
    unawaited(_suscripcion?.cancel());
    unawaited(_transporte.disponer());
    super.dispose();
  }
}
