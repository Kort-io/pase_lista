import 'dart:convert';

import 'package:crypto/crypto.dart';

String normalizarMatricula(String valor) =>
    valor.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

String identificadorAsistente(String matricula) =>
    sha256.convert(utf8.encode(normalizarMatricula(matricula))).toString();

class PerfilLocal {
  const PerfilLocal({
    required this.nombre,
    required this.matricula,
    required this.dispositivoId,
  });

  final String nombre;
  final String matricula;
  final String dispositivoId;

  Map<String, Object?> toJson() => {
    'nombre': nombre,
    'matricula': matricula,
    'dispositivoId': dispositivoId,
  };

  factory PerfilLocal.fromJson(Map<String, Object?> json) => PerfilLocal(
    nombre: json['nombre']! as String,
    matricula: json['matricula']! as String,
    dispositivoId: json['dispositivoId']! as String,
  );
}

class RegistroPresencia {
  const RegistroPresencia({
    required this.id,
    required this.nombre,
    required this.matricula,
    required this.dispositivoOrigen,
    required this.marcadoEnUtc,
  });

  final String id;
  final String nombre;
  final String matricula;
  final String dispositivoOrigen;
  final DateTime marcadoEnUtc;

  factory RegistroPresencia.desdePerfil(PerfilLocal perfil, DateTime instante) {
    return RegistroPresencia(
      id: identificadorAsistente(perfil.matricula),
      nombre: perfil.nombre.trim(),
      matricula: normalizarMatricula(perfil.matricula),
      dispositivoOrigen: perfil.dispositivoId,
      marcadoEnUtc: instante.toUtc(),
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'nombre': nombre,
    'matricula': matricula,
    'dispositivoOrigen': dispositivoOrigen,
    'marcadoEnUtc': marcadoEnUtc.toIso8601String(),
  };

  factory RegistroPresencia.fromJson(Map<String, Object?> json) {
    final matricula = normalizarMatricula(json['matricula']! as String);
    final id = json['id']! as String;
    if (id != identificadorAsistente(matricula)) {
      throw const FormatException(
        'La matricula no coincide con su identificador.',
      );
    }
    return RegistroPresencia(
      id: id,
      nombre: (json['nombre']! as String).trim(),
      matricula: matricula,
      dispositivoOrigen: json['dispositivoOrigen']! as String,
      marcadoEnUtc: DateTime.parse(json['marcadoEnUtc']! as String).toUtc(),
    );
  }
}

class SesionLista {
  const SesionLista({
    required this.codigo,
    required this.nombre,
    required this.creadaEnUtc,
    required this.anfitrion,
    required this.activa,
    required this.registros,
  });

  final String codigo;
  final String nombre;
  final DateTime creadaEnUtc;
  final bool anfitrion;
  final bool activa;
  final Map<String, RegistroPresencia> registros;

  SesionLista copiarCon({
    bool? activa,
    Map<String, RegistroPresencia>? registros,
  }) => SesionLista(
    codigo: codigo,
    nombre: nombre,
    creadaEnUtc: creadaEnUtc,
    anfitrion: anfitrion,
    activa: activa ?? this.activa,
    registros: registros ?? this.registros,
  );

  Map<String, Object?> toJson() => {
    'codigo': codigo,
    'nombre': nombre,
    'creadaEnUtc': creadaEnUtc.toIso8601String(),
    'anfitrion': anfitrion,
    'activa': activa,
    'registros': registros.values.map((registro) => registro.toJson()).toList(),
  };

  factory SesionLista.fromJson(Map<String, Object?> json) {
    final registros = <String, RegistroPresencia>{};
    for (final item in (json['registros']! as List<Object?>)) {
      final registro = RegistroPresencia.fromJson(
        Map<String, Object?>.from(item! as Map),
      );
      registros[registro.id] = registro;
    }
    return SesionLista(
      codigo: json['codigo']! as String,
      nombre: json['nombre']! as String,
      creadaEnUtc: DateTime.parse(json['creadaEnUtc']! as String).toUtc(),
      anfitrion: json['anfitrion']! as bool,
      activa: json['activa']! as bool,
      registros: registros,
    );
  }
}
