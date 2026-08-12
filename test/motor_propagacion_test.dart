import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pase_lista/dominio/modelos.dart';
import 'package:pase_lista/dominio/motor_propagacion.dart';

PerfilLocal perfil(String nombre, String matricula, String nodo) =>
    PerfilLocal(nombre: nombre, matricula: matricula, dispositivoId: nodo);

void main() {
  group('MotorPropagacion', () {
    test('propaga A a C pasando por B y elimina duplicados', () {
      const codigo = 'ABCD2345';
      final a = MotorPropagacion(codigoSesion: codigo, idNodo: 'nodo-a');
      final b = MotorPropagacion(codigoSesion: codigo, idNodo: 'nodo-b');
      final c = MotorPropagacion(codigoSesion: codigo, idNodo: 'nodo-c');
      final instante = DateTime.utc(2026, 8, 12, 16);

      a.registrar(
        RegistroPresencia.desdePerfil(
          perfil('Ana', 'UT001', 'nodo-a'),
          instante,
        ),
      );
      b.registrar(
        RegistroPresencia.desdePerfil(
          perfil('Bruno', 'UT002', 'nodo-b'),
          instante,
        ),
      );
      c.registrar(
        RegistroPresencia.desdePerfil(
          perfil('Carla', 'UT003', 'nodo-c'),
          instante,
        ),
      );

      expect(b.procesar(a.crearMensaje()).agregados, 1);
      expect(c.procesar(b.crearMensaje()).agregados, 2);
      expect(c.total, 3);
      expect(a.procesar(c.crearMensaje()).agregados, 2);
      expect(a.total, 3);

      expect(a.procesar(c.crearMensaje()).agregados, 0);
      expect(a.total, 3);
      expect(a.registros.map((r) => r.matricula).toSet(), {
        'UT001',
        'UT002',
        'UT003',
      });
    });

    test('deduplica una matricula aunque venga de dos dispositivos', () {
      const codigo = 'EFGH6789';
      final a = MotorPropagacion(codigoSesion: codigo, idNodo: 'a');
      final b = MotorPropagacion(codigoSesion: codigo, idNodo: 'b');
      final instante = DateTime.utc(2026, 8, 12);
      a.registrar(
        RegistroPresencia.desdePerfil(perfil('Ana', 'ut-001', 'a'), instante),
      );
      b.registrar(
        RegistroPresencia.desdePerfil(
          perfil('Ana Perez', 'UT001', 'b'),
          instante,
        ),
      );

      expect(a.procesar(b.crearMensaje()).agregados, 0);
      expect(a.total, 1);
    });

    test('rechaza mensajes de otra sesion', () {
      final a = MotorPropagacion(codigoSesion: 'AAAA2222', idNodo: 'a');
      final b = MotorPropagacion(codigoSesion: 'BBBB3333', idNodo: 'b');

      final resultado = a.procesar(b.crearMensaje());

      expect(resultado.valido, isFalse);
      expect(resultado.descartado, 'firma_invalida');
    });

    test('rechaza una carga manipulada', () {
      const codigo = 'CCCC4444';
      final a = MotorPropagacion(codigoSesion: codigo, idNodo: 'a');
      final b = MotorPropagacion(codigoSesion: codigo, idNodo: 'b');
      final original = jsonDecode(b.crearMensaje()) as Map<String, Object?>;
      original['origen'] = 'intruso';

      final resultado = a.procesar(jsonEncode(original));

      expect(resultado.valido, isFalse);
      expect(resultado.descartado, 'firma_invalida');
    });

    test('normaliza matriculas antes de crear la identidad', () {
      expect(normalizarMatricula(' ut- 12 34 '), 'UT1234');
      expect(
        identificadorAsistente('UT-1234'),
        identificadorAsistente('ut 1234'),
      );
    });
  });
}
