import 'dart:async';

import 'package:flutter/services.dart';

enum TipoEventoBluetooth { estado, conectado, desconectado, datos, error }

class EventoBluetooth {
  const EventoBluetooth({required this.tipo, required this.datos});

  final TipoEventoBluetooth tipo;
  final Map<String, Object?> datos;
}

abstract class TransporteBluetooth {
  Stream<EventoBluetooth> get eventos;
  Future<Map<String, Object?>> iniciar({
    required String idNodo,
    required String nombre,
  });
  Future<void> enviar(String mensaje);
  Future<void> detener();
  Future<void> disponer();
}

class CanalBluetoothNativo implements TransporteBluetooth {
  CanalBluetoothNativo() {
    _canal.setMethodCallHandler(_atenderLlamada);
  }

  static const _canal = MethodChannel('mx.edu.utsjr.pase_lista/bluetooth');
  final _eventos = StreamController<EventoBluetooth>.broadcast();

  @override
  Stream<EventoBluetooth> get eventos => _eventos.stream;

  @override
  Future<Map<String, Object?>> iniciar({
    required String idNodo,
    required String nombre,
  }) async {
    final resultado = await _canal.invokeMapMethod<String, Object?>('iniciar', {
      'idNodo': idNodo,
      'nombre': nombre,
    });
    return resultado ?? {'estado': 'desconocido'};
  }

  @override
  Future<void> enviar(String mensaje) =>
      _canal.invokeMethod<void>('enviar', {'mensaje': mensaje});

  @override
  Future<void> detener() => _canal.invokeMethod<void>('detener');

  Future<void> _atenderLlamada(MethodCall llamada) async {
    if (llamada.method != 'evento' || llamada.arguments is! Map) return;
    final datos = Map<String, Object?>.from(llamada.arguments as Map);
    final tipoTexto = datos.remove('tipo') as String?;
    final tipo = switch (tipoTexto) {
      'conectado' => TipoEventoBluetooth.conectado,
      'desconectado' => TipoEventoBluetooth.desconectado,
      'datos' => TipoEventoBluetooth.datos,
      'error' => TipoEventoBluetooth.error,
      _ => TipoEventoBluetooth.estado,
    };
    _eventos.add(EventoBluetooth(tipo: tipo, datos: datos));
  }

  @override
  Future<void> disponer() async {
    await detener();
    _canal.setMethodCallHandler(null);
    await _eventos.close();
  }
}
