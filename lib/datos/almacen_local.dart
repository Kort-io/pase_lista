import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../dominio/modelos.dart';

class AlmacenLocal {
  static const _clavePerfil = 'perfil_local_v1';
  static const _claveSesiones = 'sesiones_lista_v1';
  static const _claveDispositivo = 'dispositivo_id_v1';

  Future<String> obtenerDispositivoId() async {
    final preferencias = await SharedPreferences.getInstance();
    final existente = preferencias.getString(_claveDispositivo);
    if (existente != null && existente.isNotEmpty) return existente;
    final aleatorio = Random.secure();
    final nuevo = List.generate(
      16,
      (_) => aleatorio.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    await preferencias.setString(_claveDispositivo, nuevo);
    return nuevo;
  }

  Future<PerfilLocal?> cargarPerfil() async {
    final texto = (await SharedPreferences.getInstance()).getString(
      _clavePerfil,
    );
    if (texto == null) return null;
    try {
      return PerfilLocal.fromJson(
        Map<String, Object?>.from(jsonDecode(texto) as Map),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> guardarPerfil(PerfilLocal perfil) async {
    await (await SharedPreferences.getInstance()).setString(
      _clavePerfil,
      jsonEncode(perfil.toJson()),
    );
  }

  Future<List<SesionLista>> cargarSesiones() async {
    final texto = (await SharedPreferences.getInstance()).getString(
      _claveSesiones,
    );
    if (texto == null) return [];
    try {
      return (jsonDecode(texto) as List<Object?>)
          .map(
            (item) =>
                SesionLista.fromJson(Map<String, Object?>.from(item! as Map)),
          )
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> guardarSesiones(List<SesionLista> sesiones) async {
    await (await SharedPreferences.getInstance()).setString(
      _claveSesiones,
      jsonEncode(sesiones.map((sesion) => sesion.toJson()).toList()),
    );
  }
}
