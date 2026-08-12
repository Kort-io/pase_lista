import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pase_lista/aplicacion.dart';
import 'package:pase_lista/control/controlador_lista.dart';
import 'package:pase_lista/infraestructura/transporte_bluetooth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TransportePrueba implements TransporteBluetooth {
  final controlador = StreamController<EventoBluetooth>.broadcast();

  @override
  Stream<EventoBluetooth> get eventos => controlador.stream;

  @override
  Future<void> disponer() => controlador.close();

  @override
  Future<void> detener() async {}

  @override
  Future<void> enviar(String mensaje) async {}

  @override
  Future<Map<String, Object?>> iniciar({
    required String idNodo,
    required String nombre,
  }) async => {'estado': 'activo'};
}

void main() {
  testWidgets('solicita perfil antes de iniciar una lista', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final controlador = ControladorLista(transporte: TransportePrueba());

    await tester.pumpWidget(AplicacionPaseLista(controlador: controlador));
    await tester.pumpAndSettle();

    expect(find.text('Tu presencia viaja contigo.'), findsOneWidget);
    expect(find.text('Nombre completo'), findsOneWidget);
    expect(find.text('Matricula'), findsOneWidget);
    expect(find.textContaining('Sin nube y sin Internet'), findsOneWidget);

    controlador.dispose();
  });
}
