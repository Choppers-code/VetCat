import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_plataforma.dart';
import '../../datos/proveedores.dart';
import '../../datos/zona_de_la_clinica.dart';
import '../../navegacion/destinos.dart';
import '../clinica/mi_plan.dart' show BarraDeLimite;
import '../comunes.dart';

final _correo = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

TonoDeEstado tonoDeClinica(String estado) => switch (estado) {
  'ACTIVA' => TonoDeEstado.bueno,
  'SUSPENDIDA' => TonoDeEstado.aviso,
  _ => TonoDeEstado.malo,
};

/// Detalle administrativo de una clínica (CLI-003 a CLI-008): contacto, zona,
/// plan, actividad y uso; desde aquí se editan sus datos y se suspende,
/// reactiva o da de baja. No enlaza a nada clínico (RNF-SEG-004).
class PantallaDeDetalleDeClinica extends ConsumerWidget {
  const PantallaDeDetalleDeClinica({required this.clinicaId, super.key});

  final int clinicaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detalle = ref.watch(detalleDeClinicaProvider(clinicaId));
    return Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextButton.icon(
            onPressed: () => context.go(Rutas.plataformaClinicas),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Clínicas de la plataforma'),
          ),
          const SizedBox(height: VetcatEspaciado.s),
          Expanded(
            child: detalle.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => VetcatMensaje(
                mensajeDeError(error),
                alReintentar: () =>
                    ref.invalidate(detalleDeClinicaProvider(clinicaId)),
              ),
              data: (clinica) => _Contenido(clinica),
            ),
          ),
        ],
      ),
    );
  }
}

class _Contenido extends ConsumerStatefulWidget {
  const _Contenido(this.clinica);

  final ClinicaDetalle clinica;

  @override
  ConsumerState<_Contenido> createState() => _EstadoDelContenido();
}

class _EstadoDelContenido extends ConsumerState<_Contenido> {
  bool _ocupado = false;

  ClinicaDetalle get _clinica => widget.clinica;

  /// Tras un cambio: el detalle y la lista se vuelven a pedir y se avisa.
  void _cambiada(String aviso) {
    ref
      ..invalidate(detalleDeClinicaProvider(_clinica.id))
      ..invalidate(clinicasDePlataformaProvider);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(aviso)));
  }

  Future<void> _editar() async {
    final editada = await showDialog<ClinicaDetalle>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DialogoDeEdicionDeClinica(clinica: _clinica),
    );
    if (editada == null || !mounted) return;
    _cambiada('Datos de ${editada.nombre} guardados.');
  }

  /// Suspender o reactivar, tras confirmarlo.
  Future<void> _cambiarAcceso({required bool suspender}) async {
    final nombre = _clinica.nombre;
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: Text(suspender ? 'Suspender $nombre' : 'Reactivar $nombre'),
        content: SizedBox(
          width: 420,
          child: Text(
            suspender
                ? 'Su personal y sus clientes no podrán entrar a la clínica '
                      'hasta que la reactives. Sus datos no se borran.'
                : 'Su personal y sus clientes vuelven a entrar con todos sus '
                      'datos.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contexto).pop(false),
            child: const Text('Cancelar'),
          ),
          SizedBox(
            width: 140,
            child: FilledButton(
              onPressed: () => Navigator.of(contexto).pop(true),
              child: Text(suspender ? 'Suspender' : 'Reactivar'),
            ),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;
    setState(() => _ocupado = true);
    final repositorio = ref.read(repositorioDePlataformaProvider);
    try {
      await (suspender
          ? repositorio.suspender(_clinica.id)
          : repositorio.reactivar(_clinica.id));
      if (!mounted) return;
      _cambiada(suspender ? '$nombre suspendida.' : '$nombre reactivada.');
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(mensajeDeError(error))));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _darDeBaja() async {
    final baja = await showDialog<ClinicaDetalle>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DialogoDeBajaDeClinica(clinica: _clinica),
    );
    if (baja == null || !mounted) return;
    _cambiada('${baja.nombre} dada de baja.');
  }

  @override
  Widget build(BuildContext context) {
    final c = _clinica;
    final temas = Theme.of(context).textTheme;
    return ListView(
      children: [
        Row(
          children: [
            Expanded(child: Text(c.nombre, style: temas.headlineMedium)),
            EtiquetaDeEstado(c.estado, tono: tonoDeClinica(c.estado)),
          ],
        ),
        const SizedBox(height: VetcatEspaciado.m),
        _Seccion(
          titulo: 'Datos administrativos',
          filas: [
            ('Correo de contacto', c.correoContacto ?? 'sin correo'),
            ('Teléfono de contacto', c.telefonoContacto ?? 'sin teléfono'),
            ('Zona horaria', c.zonaHoraria),
            ('Alta', fechaHoraEnZona(c.creadaEn, c.zonaHoraria)),
            (
              'Última actividad',
              c.ultimaActividad == null
                  ? 'sin actividad'
                  : fechaHoraEnZona(c.ultimaActividad, c.zonaHoraria),
            ),
          ],
        ),
        _Seccion(
          titulo: 'Plan y uso',
          filas: [
            ('Plan', c.plan ?? 'sin plan'),
            ('Vigente hasta', fechaCorta(c.vigenteHasta)),
            ('Personal activo', '${c.usuariosActivos}'),
            ('Mascotas activas', '${c.mascotasActivas}'),
          ],
          pie: [for (final limite in c.limites) BarraDeLimite(limite: limite)],
        ),
        const SizedBox(height: VetcatEspaciado.m),
        if (c.deBaja)
          const Text(
            'La clínica está dada de baja: nadie puede entrar y ya no se '
            'puede editar ni reactivar. Sus datos se conservan.',
          )
        else
          Wrap(
            spacing: VetcatEspaciado.s,
            runSpacing: VetcatEspaciado.s,
            children: [
              SizedBox(
                width: 180,
                child: OutlinedButton(
                  onPressed: _ocupado ? null : _editar,
                  child: const Text('Editar datos'),
                ),
              ),
              SizedBox(
                width: 180,
                child: FilledButton.tonal(
                  onPressed: _ocupado
                      ? null
                      : () => _cambiarAcceso(suspender: c.activa),
                  child: Text(c.activa ? 'Suspender' : 'Reactivar'),
                ),
              ),
              SizedBox(
                width: 180,
                child: TextButton(
                  onPressed: _ocupado ? null : _darDeBaja,
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                  child: const Text('Dar de baja'),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _Seccion extends StatelessWidget {
  const _Seccion({
    required this.titulo,
    required this.filas,
    this.pie = const [],
  });

  final String titulo;
  final List<(String, String)> filas;
  final List<Widget> pie;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: VetcatEspaciado.s),
          for (final (etiqueta, valor) in filas) Text('$etiqueta: $valor'),
          if (pie.isNotEmpty) ...[
            const SizedBox(height: VetcatEspaciado.m),
            ...pie,
          ],
        ],
      ),
    ),
  );
}

/// Editar nombre, contacto y zona horaria (CLI-003).
class DialogoDeEdicionDeClinica extends ConsumerStatefulWidget {
  const DialogoDeEdicionDeClinica({required this.clinica, super.key});

  final ClinicaDetalle clinica;

  @override
  ConsumerState<DialogoDeEdicionDeClinica> createState() =>
      _EstadoDeLaEdicion();
}

class _EstadoDeLaEdicion extends ConsumerState<DialogoDeEdicionDeClinica> {
  final _formulario = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.clinica.nombre);
  late final _correoContacto = TextEditingController(
    text: widget.clinica.correoContacto ?? '',
  );
  late final _telefono = TextEditingController(
    text: widget.clinica.telefonoContacto ?? '',
  );
  late final _zona = TextEditingController(text: widget.clinica.zonaHoraria);
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    for (final control in [_nombre, _correoContacto, _telefono, _zona]) {
      control.dispose();
    }
    super.dispose();
  }

  String? Function(String?) _obligatorio(int maximo) => (valor) {
    final texto = (valor ?? '').trim();
    if (texto.isEmpty) return 'Obligatorio';
    if (texto.length > maximo) return 'Máximo $maximo caracteres';
    return null;
  };

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      final editada = await ref
          .read(repositorioDePlataformaProvider)
          .editar(
            widget.clinica.id,
            EditarClinicaRequest(
              nombre: _nombre.text.trim(),
              correoContacto: _correoContacto.text.trim(),
              telefonoContacto: _telefono.text.trim(),
              zonaHoraria: _zona.text.trim(),
            ),
          );
      if (!mounted) return;
      Navigator.of(context).pop(editada);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = mensajeDeError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const separacion = SizedBox(height: VetcatEspaciado.m);
    return AlertDialog(
      title: Text('Editar ${widget.clinica.nombre}'),
      content: SizedBox(
        width: 480,
        child: Form(
          key: _formulario,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nombre,
                  decoration: const InputDecoration(
                    labelText: 'Nombre de la clínica',
                  ),
                  validator: _obligatorio(100),
                ),
                separacion,
                TextFormField(
                  controller: _correoContacto,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Correo de contacto (opcional)',
                  ),
                  validator: (valor) {
                    final texto = (valor ?? '').trim();
                    if (texto.isEmpty) return null;
                    return texto.length > 200 || !_correo.hasMatch(texto)
                        ? 'Correo no válido'
                        : null;
                  },
                ),
                separacion,
                TextFormField(
                  controller: _telefono,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Teléfono de contacto (opcional)',
                  ),
                  validator: (valor) => (valor ?? '').trim().length > 30
                      ? 'Máximo 30 caracteres'
                      : null,
                ),
                separacion,
                TextFormField(
                  controller: _zona,
                  decoration: const InputDecoration(
                    labelText: 'Zona horaria',
                    helperText: 'Zona IANA, por ejemplo America/Bogota',
                  ),
                  validator: _obligatorio(60),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: VetcatEspaciado.s),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        SizedBox(
          width: 140,
          child: FilledButton(
            onPressed: _guardando ? null : _guardar,
            child: Text(_guardando ? 'Guardando…' : 'Guardar'),
          ),
        ),
      ],
    );
  }
}

/// Baja definitiva (CLI-006): se confirma escribiendo el nombre de la clínica.
class DialogoDeBajaDeClinica extends ConsumerStatefulWidget {
  const DialogoDeBajaDeClinica({required this.clinica, super.key});

  final ClinicaDetalle clinica;

  @override
  ConsumerState<DialogoDeBajaDeClinica> createState() => _EstadoDeLaBaja();
}

class _EstadoDeLaBaja extends ConsumerState<DialogoDeBajaDeClinica> {
  final _nombre = TextEditingController();
  bool _guardando = false;
  String? _error;

  bool get _coincide => _nombre.text.trim() == widget.clinica.nombre.trim();

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _confirmar() async {
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      final baja = await ref
          .read(repositorioDePlataformaProvider)
          .darDeBaja(widget.clinica.id, _nombre.text.trim());
      if (!mounted) return;
      Navigator.of(context).pop(baja);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = mensajeDeError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Dar de baja ${widget.clinica.nombre}'),
    content: SizedBox(
      width: 480,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Nadie podrá volver a entrar a la clínica y no se podrá reactivar '
            'desde la consola. Sus datos se conservan.',
          ),
          const SizedBox(height: VetcatEspaciado.m),
          TextField(
            controller: _nombre,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Escribe «${widget.clinica.nombre}» para confirmar',
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: VetcatEspaciado.s),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _guardando ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancelar'),
      ),
      SizedBox(
        width: 160,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
          onPressed: _guardando || !_coincide ? null : _confirmar,
          child: Text(_guardando ? 'Dando de baja…' : 'Dar de baja'),
        ),
      ),
    ],
  );
}
