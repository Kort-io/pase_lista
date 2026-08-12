import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'modelos.dart';

class ResultadoMezcla {
  const ResultadoMezcla({required this.agregados, this.descartado});

  final int agregados;
  final String? descartado;

  bool get cambio => agregados > 0;
  bool get valido => descartado == null;
}

class MotorPropagacion {
  MotorPropagacion({
    required this.codigoSesion,
    required this.idNodo,
    Iterable<RegistroPresencia> iniciales = const [],
  }) {
    for (final registro in iniciales) {
      _registros[registro.id] = registro;
    }
  }

  static const int versionProtocolo = 1;
  static const int maximoRegistros = 1000;
  static const int maximoBytesMensaje = 512 * 1024;

  final String codigoSesion;
  final String idNodo;
  final Map<String, RegistroPresencia> _registros = {};
  final Set<String> _mensajesVistos = {};
  int _secuencia = 0;

  List<RegistroPresencia> get registros {
    final lista = _registros.values.toList()
      ..sort((a, b) {
        final porNombre = a.nombre.toLowerCase().compareTo(
          b.nombre.toLowerCase(),
        );
        return porNombre != 0 ? porNombre : a.matricula.compareTo(b.matricula);
      });
    return List.unmodifiable(lista);
  }

  int get total => _registros.length;

  bool registrar(RegistroPresencia registro) {
    if (_registros.containsKey(registro.id)) return false;
    _registros[registro.id] = registro;
    return true;
  }

  String crearMensaje() {
    _secuencia += 1;
    final ordenados = _registros.values.toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    final cuerpo = <String, Object?>{
      'v': versionProtocolo,
      'tipo': 'sincronizacion',
      'sesion': codigoSesion,
      'origen': idNodo,
      'secuencia': _secuencia,
      'huella': _huella(ordenados),
      'registros': ordenados.map((registro) => registro.toJson()).toList(),
    };
    final firma = _firmar(jsonEncode(cuerpo));
    return jsonEncode({...cuerpo, 'firma': firma});
  }

  ResultadoMezcla procesar(String mensaje) {
    if (utf8.encode(mensaje).length > maximoBytesMensaje) {
      return const ResultadoMezcla(
        agregados: 0,
        descartado: 'mensaje_demasiado_grande',
      );
    }
    try {
      final recibido = Map<String, Object?>.from(jsonDecode(mensaje) as Map);
      final firma = recibido.remove('firma') as String?;
      if (firma == null ||
          !_compararSeguro(firma, _firmar(jsonEncode(recibido)))) {
        return const ResultadoMezcla(
          agregados: 0,
          descartado: 'firma_invalida',
        );
      }
      if (recibido['v'] != versionProtocolo ||
          recibido['tipo'] != 'sincronizacion') {
        return const ResultadoMezcla(
          agregados: 0,
          descartado: 'protocolo_incompatible',
        );
      }
      if (recibido['sesion'] != codigoSesion) {
        return const ResultadoMezcla(
          agregados: 0,
          descartado: 'sesion_distinta',
        );
      }
      final claveMensaje =
          '${recibido['origen']}:${recibido['secuencia']}:${recibido['huella']}';
      if (_mensajesVistos.contains(claveMensaje)) {
        return const ResultadoMezcla(agregados: 0);
      }
      _recordarMensaje(claveMensaje);

      final lista = recibido['registros'] as List<Object?>;
      if (lista.length > maximoRegistros) {
        return const ResultadoMezcla(
          agregados: 0,
          descartado: 'demasiados_registros',
        );
      }
      var agregados = 0;
      for (final item in lista) {
        final registro = RegistroPresencia.fromJson(
          Map<String, Object?>.from(item! as Map),
        );
        if (_registros.containsKey(registro.id)) continue;
        _registros[registro.id] = registro;
        agregados += 1;
      }
      return ResultadoMezcla(agregados: agregados);
    } catch (_) {
      return const ResultadoMezcla(
        agregados: 0,
        descartado: 'mensaje_malformado',
      );
    }
  }

  String _firmar(String cuerpo) {
    final clave = utf8.encode('pase-lista-offline:$codigoSesion');
    return Hmac(sha256, clave).convert(utf8.encode(cuerpo)).toString();
  }

  String _huella(Iterable<RegistroPresencia> registros) => sha256
      .convert(
        utf8.encode(jsonEncode(registros.map((r) => r.toJson()).toList())),
      )
      .toString();

  bool _compararSeguro(String a, String b) {
    if (a.length != b.length) return false;
    var diferencia = 0;
    for (var i = 0; i < a.length; i += 1) {
      diferencia |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diferencia == 0;
  }

  void _recordarMensaje(String clave) {
    _mensajesVistos.add(clave);
    if (_mensajesVistos.length > 256) {
      _mensajesVistos.remove(_mensajesVistos.first);
    }
  }
}
