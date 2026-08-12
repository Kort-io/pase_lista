import 'package:flutter/material.dart';

import 'control/controlador_lista.dart';
import 'presentacion/pantallas.dart';

class AplicacionPaseLista extends StatefulWidget {
  const AplicacionPaseLista({super.key, this.controlador});

  final ControladorLista? controlador;

  @override
  State<AplicacionPaseLista> createState() => _AplicacionPaseListaState();
}

class _AplicacionPaseListaState extends State<AplicacionPaseLista> {
  late final ControladorLista _controlador;

  @override
  void initState() {
    super.initState();
    _controlador = widget.controlador ?? ControladorLista();
    _controlador.inicializar();
  }

  @override
  void dispose() {
    if (widget.controlador == null) _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const tinta = Color(0xFF102521);
    const verde = Color(0xFF0D6B57);
    const crema = Color(0xFFF5F2E9);
    final esquema = ColorScheme.fromSeed(
      seedColor: verde,
      brightness: Brightness.light,
      surface: crema,
    );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Pase de lista offline',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: esquema,
        scaffoldBackgroundColor: crema,
        textTheme: ThemeData.light().textTheme.apply(
          bodyColor: tinta,
          displayColor: tinta,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.78),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: const BorderSide(color: Color(0xFFD8DDD7)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: const BorderSide(color: verde, width: 2),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 54),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      home: VistaRaiz(controlador: _controlador),
    );
  }
}
