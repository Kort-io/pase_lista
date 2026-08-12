import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../control/controlador_lista.dart';
import '../dominio/modelos.dart';

class VistaRaiz extends StatelessWidget {
  const VistaRaiz({super.key, required this.controlador});

  final ControladorLista controlador;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controlador,
    builder: (context, _) {
      if (controlador.cargando) {
        return const _PantallaCarga();
      }
      if (controlador.perfil == null) {
        return _PantallaPerfil(controlador: controlador);
      }
      if (controlador.sesionActual == null) {
        return _PantallaInicio(controlador: controlador);
      }
      return _PantallaSesion(controlador: controlador);
    },
  );
}

class _PantallaCarga extends StatelessWidget {
  const _PantallaCarga();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class _Marco extends StatelessWidget {
  const _Marco({required this.child, this.anchoMaximo = 760});

  final Widget child;
  final double anchoMaximo;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: constraints.maxWidth < 520 ? 20 : 36,
          vertical: 24,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: anchoMaximo),
            child: child,
          ),
        ),
      ),
    ),
  );
}

class _Marca extends StatelessWidget {
  const _Marca({this.compacta = false});

  final bool compacta;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: compacta ? 38 : 46,
        height: compacta ? 38 : 46,
        decoration: BoxDecoration(
          color: const Color(0xFF0D6B57),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Icon(
          Icons.bluetooth_searching_rounded,
          color: Colors.white,
        ),
      ),
      const SizedBox(width: 12),
      Text(
        'PRESENTES',
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w900,
          letterSpacing: 1.4,
        ),
      ),
    ],
  );
}

class _PantallaPerfil extends StatefulWidget {
  const _PantallaPerfil({required this.controlador});

  final ControladorLista controlador;

  @override
  State<_PantallaPerfil> createState() => _PantallaPerfilState();
}

class _PantallaPerfilState extends State<_PantallaPerfil> {
  final _nombre = TextEditingController();
  final _matricula = TextEditingController();
  String? _error;
  bool _guardando = false;

  @override
  void dispose() {
    _nombre.dispose();
    _matricula.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    setState(() {
      _guardando = true;
      _error = null;
    });
    final error = await widget.controlador.guardarPerfil(
      nombre: _nombre.text,
      matricula: _matricula.text,
    );
    if (!mounted) return;
    setState(() {
      _guardando = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: _Marco(
      anchoMaximo: 620,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Marca(),
          const SizedBox(height: 54),
          Text(
            'Tu presencia viaja contigo.',
            style: Theme.of(context).textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.w900,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Guarda estos datos una vez. Permanecen en este telefono y solo se comparten por Bluetooth dentro de una lista con el mismo codigo.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.5),
          ),
          const SizedBox(height: 34),
          TextField(
            controller: _nombre,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            decoration: const InputDecoration(
              labelText: 'Nombre completo',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _matricula,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Matricula',
              prefixIcon: Icon(Icons.badge_outlined),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _guardando ? null : _guardar,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(_guardando ? 'Guardando...' : 'Continuar'),
            ),
          ),
          const SizedBox(height: 20),
          const _AvisoPrivacidad(),
        ],
      ),
    ),
  );
}

class _PantallaInicio extends StatefulWidget {
  const _PantallaInicio({required this.controlador});

  final ControladorLista controlador;

  @override
  State<_PantallaInicio> createState() => _PantallaInicioState();
}

class _PantallaInicioState extends State<_PantallaInicio> {
  final _nombreSesion = TextEditingController();
  final _codigo = TextEditingController();
  String? _error;
  bool _ocupado = false;

  @override
  void dispose() {
    _nombreSesion.dispose();
    _codigo.dispose();
    super.dispose();
  }

  Future<void> _crear() async {
    setState(() => _ocupado = true);
    final error = await widget.controlador.crearSesion(_nombreSesion.text);
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _error = error;
    });
  }

  Future<void> _unirse() async {
    setState(() => _ocupado = true);
    final error = await widget.controlador.unirse(_codigo.text);
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final perfil = widget.controlador.perfil!;
    return Scaffold(
      body: _Marco(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const _Marca(compacta: true),
                CircleAvatar(
                  backgroundColor: const Color(0xFFE0EAE5),
                  child: Text(perfil.nombre.characters.first.toUpperCase()),
                ),
              ],
            ),
            const SizedBox(height: 42),
            Text(
              'Hola, ${perfil.nombre.split(' ').first}.',
              style: Theme.of(
                context,
              ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Text(
              'Inicia una lista o escribe el codigo que ves en el salon.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 30),
            LayoutBuilder(
              builder: (context, constraints) {
                final horizontal = constraints.maxWidth >= 680;
                final tarjetas = [
                  _TarjetaAccion(
                    icono: Icons.add_circle_outline_rounded,
                    titulo: 'Crear lista',
                    texto: 'Para docente o responsable',
                    contenido: [
                      TextField(
                        controller: _nombreSesion,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Clase o actividad',
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _ocupado ? null : _crear,
                          child: const Text('Crear y activar Bluetooth'),
                        ),
                      ),
                    ],
                  ),
                  _TarjetaAccion(
                    icono: Icons.login_rounded,
                    titulo: 'Unirme',
                    texto: 'Tu registro se propagara en cadena',
                    contenido: [
                      TextField(
                        controller: _codigo,
                        maxLength: 8,
                        textCapitalization: TextCapitalization.characters,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[A-Za-z2-9]'),
                          ),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Codigo de 8 caracteres',
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 54),
                          ),
                          onPressed: _ocupado ? null : _unirse,
                          child: const Text('Entrar a la lista'),
                        ),
                      ),
                    ],
                  ),
                ];
                return horizontal
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: tarjetas[0]),
                          const SizedBox(width: 18),
                          Expanded(child: tarjetas[1]),
                        ],
                      )
                    : Column(
                        children: [
                          tarjetas[0],
                          const SizedBox(height: 16),
                          tarjetas[1],
                        ],
                      );
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (widget.controlador.sesiones.isNotEmpty) ...[
              const SizedBox(height: 34),
              Text(
                'Guardadas en este telefono',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              ...widget.controlador.sesiones
                  .take(3)
                  .map(
                    (sesion) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.history_rounded),
                      title: Text(sesion.nombre),
                      subtitle: Text(
                        '${sesion.codigo} · ${sesion.registros.length} presentes',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => widget.controlador.abrirHistorial(sesion),
                    ),
                  ),
            ],
            const SizedBox(height: 24),
            const _AvisoPrivacidad(),
          ],
        ),
      ),
    );
  }
}

class _TarjetaAccion extends StatelessWidget {
  const _TarjetaAccion({
    required this.icono,
    required this.titulo,
    required this.texto,
    required this.contenido,
  });

  final IconData icono;
  final String titulo;
  final String texto;
  final List<Widget> contenido;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(26),
      border: Border.all(color: const Color(0xFFD8DDD7)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icono, size: 31, color: const Color(0xFF0D6B57)),
        const SizedBox(height: 16),
        Text(
          titulo,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 4),
        Text(texto),
        const SizedBox(height: 20),
        ...contenido,
      ],
    ),
  );
}

class _PantallaSesion extends StatelessWidget {
  const _PantallaSesion({required this.controlador});

  final ControladorLista controlador;

  @override
  Widget build(BuildContext context) {
    final sesion = controlador.sesionActual!;
    final registros = sesion.registros.values.toList()
      ..sort(
        (a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()),
      );
    return Scaffold(
      appBar: AppBar(
        title: Text(sesion.nombre),
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            tooltip: 'Salir de la lista',
            onPressed: () => _confirmarSalida(context),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final ancho = constraints.maxWidth;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 920),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    ancho < 520 ? 18 : 32,
                    8,
                    ancho < 520 ? 18 : 32,
                    18,
                  ),
                  child: Column(
                    children: [
                      _ResumenSesion(controlador: controlador),
                      const SizedBox(height: 16),
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(26),
                            border: Border.all(color: const Color(0xFFD8DDD7)),
                          ),
                          child: registros.isEmpty
                              ? const Center(
                                  child: Text(
                                    'Esperando el primer registro...',
                                  ),
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.all(10),
                                  itemCount: registros.length,
                                  separatorBuilder: (_, _) =>
                                      const Divider(height: 1),
                                  itemBuilder: (context, indice) =>
                                      _FilaPresente(
                                        indice: indice + 1,
                                        registro: registros[indice],
                                      ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: controlador.sesionEnCurso
                                ? FilledButton.icon(
                                    onPressed: controlador.sincronizarAhora,
                                    icon: const Icon(Icons.sync_rounded),
                                    label: const Text('Sincronizar ahora'),
                                  )
                                : FilledButton.tonalIcon(
                                    onPressed: controlador.cerrarHistorial,
                                    icon: const Icon(Icons.arrow_back_rounded),
                                    label: const Text('Volver'),
                                  ),
                          ),
                          if (sesion.anfitrion) ...[
                            const SizedBox(width: 10),
                            IconButton.filledTonal(
                              tooltip: 'Copiar lista en CSV',
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: controlador.crearCsv()),
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Lista CSV copiada.'),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.table_view_rounded),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _confirmarSalida(BuildContext context) async {
    if (!controlador.sesionEnCurso) {
      controlador.cerrarHistorial();
      return;
    }
    final salir = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Cerrar esta lista?'),
        content: const Text(
          'Los registros quedan guardados en este telefono. Bluetooth se detendra.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
    if (salir == true) await controlador.finalizarSesion();
  }
}

class _ResumenSesion extends StatelessWidget {
  const _ResumenSesion({required this.controlador});

  final ControladorLista controlador;

  @override
  Widget build(BuildContext context) {
    final sesion = controlador.sesionActual!;
    final (color, icono) = switch (controlador.estadoRadio) {
      EstadoRadio.activo => (
        const Color(0xFF0D6B57),
        Icons.bluetooth_connected_rounded,
      ),
      EstadoRadio.solicitandoPermiso => (
        const Color(0xFF8A5A00),
        Icons.bluetooth_searching_rounded,
      ),
      EstadoRadio.noDisponible => (
        const Color(0xFF8A3C35),
        Icons.bluetooth_disabled_rounded,
      ),
      EstadoRadio.error => (
        const Color(0xFF8A3C35),
        Icons.error_outline_rounded,
      ),
      EstadoRadio.detenido => (
        const Color(0xFF5E6763),
        Icons.bluetooth_disabled_rounded,
      ),
    };
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF102521),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'CODIGO DEL SALON',
                      style: TextStyle(
                        color: Color(0xFFB9CBC4),
                        fontSize: 12,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      sesion.codigo,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 27,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 3,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${sesion.registros.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const Text(
                    'presentes',
                    style: TextStyle(color: Color(0xFFB9CBC4)),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(icono, color: Colors.white, size: 20),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    controlador.detalleRadio,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                Text(
                  '${controlador.conexiones} cerca',
                  style: const TextStyle(
                    color: Color(0xFFD9E5E0),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Row(
            children: [
              _NodoCadena(etiqueta: 'A'),
              Expanded(child: Divider(color: Color(0xFF5A756D), thickness: 2)),
              _NodoCadena(etiqueta: 'B'),
              Expanded(child: Divider(color: Color(0xFF5A756D), thickness: 2)),
              _NodoCadena(etiqueta: 'C'),
              SizedBox(width: 10),
              Expanded(
                flex: 3,
                child: Text(
                  'Cada encuentro lleva consigo los registros anteriores.',
                  style: TextStyle(color: Color(0xFFB9CBC4), fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NodoCadena extends StatelessWidget {
  const _NodoCadena({required this.etiqueta});

  final String etiqueta;

  @override
  Widget build(BuildContext context) => Container(
    width: 28,
    height: 28,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      color: Color(0xFF2A806E),
      shape: BoxShape.circle,
    ),
    child: Text(
      etiqueta,
      style: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w800,
        fontSize: 12,
      ),
    ),
  );
}

class _FilaPresente extends StatelessWidget {
  const _FilaPresente({required this.indice, required this.registro});

  final int indice;
  final RegistroPresencia registro;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: CircleAvatar(
      backgroundColor: const Color(0xFFE0EAE5),
      child: Text(
        '$indice',
        style: const TextStyle(
          color: Color(0xFF0D6B57),
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
    title: Text(registro.nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Text(registro.matricula),
    trailing: const Icon(Icons.check_circle_rounded, color: Color(0xFF0D6B57)),
  );
}

class _AvisoPrivacidad extends StatelessWidget {
  const _AvisoPrivacidad();

  @override
  Widget build(BuildContext context) => const Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(Icons.lock_outline_rounded, size: 18),
      SizedBox(width: 9),
      Expanded(
        child: Text(
          'Sin nube y sin Internet. Nada se envia fuera de los telefonos presentes.',
        ),
      ),
    ],
  );
}
