import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_configuracion.dart';
import '../../datos/proveedores.dart';
import '../../datos/zona_de_la_clinica.dart';

String _fechaTexto(DateTime fecha) =>
    '${fecha.year}-${fecha.month.toString().padLeft(2, '0')}-'
    '${fecha.day.toString().padLeft(2, '0')}';

String _horaTexto(DateTime fecha) =>
    '${fecha.hour.toString().padLeft(2, '0')}:'
    '${fecha.minute.toString().padLeft(2, '0')}';

/// Fecha y hora de pared como las espera `GET /citas` (sin desplazamiento).
String _fechaHoraTexto(DateTime fecha) =>
    '${_fechaTexto(fecha)}T${_horaTexto(fecha)}:00';

/// Bloqueos de agenda (CON-007 a CON-009).
class SeccionBloqueos extends ConsumerWidget {
  const SeccionBloqueos({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.all(VetcatEspaciado.l),
    child: ref
        .watch(bloqueosProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => VetcatMensaje(
            mensajeDeError(error),
            alReintentar: () => ref.invalidate(bloqueosProvider),
          ),
          data: (bloqueos) => _ListaDeBloqueos(bloqueos),
        ),
  );
}

class _ListaDeBloqueos extends ConsumerWidget {
  const _ListaDeBloqueos(this.bloqueos);

  final List<Bloqueo> bloqueos;

  String _destino(
    Bloqueo bloqueo,
    List<Consultorio> consultorios,
    List<Veterinario> veterinarios,
  ) {
    if (bloqueo.consultorioId != null) {
      for (final c in consultorios) {
        if (c.id == bloqueo.consultorioId) return 'Consultorio: ${c.nombre}';
      }
      return 'Consultorio #${bloqueo.consultorioId}';
    }
    for (final v in veterinarios) {
      if (v.id == bloqueo.veterinarioId) return 'Veterinario: ${v.nombre}';
    }
    return 'Veterinario #${bloqueo.veterinarioId}';
  }

  Future<void> _nuevo(
    BuildContext context,
    WidgetRef ref,
    List<Consultorio> consultorios,
    List<Veterinario> veterinarios,
  ) async {
    if (consultorios.isEmpty && veterinarios.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No hay consultorios ni veterinarios para bloquear.'),
        ),
      );
      return;
    }
    final mensaje = await showDialog<String>(
      context: context,
      builder: (_) => _DialogoDeBloqueo(
        consultorios: consultorios,
        veterinarios: veterinarios,
      ),
    );
    if (mensaje == null || !context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mensaje)));
  }

  Future<void> _cambiarRango(BuildContext context, WidgetRef ref) async {
    final (desde, hasta) = ref.read(rangoDeBloqueosProvider);
    final elegido = await showDateRangePicker(
      context: context,
      firstDate: DateTime(desde.year - 1),
      lastDate: DateTime(desde.year + 2),
      initialDateRange: DateTimeRange(start: desde, end: hasta),
    );
    if (elegido == null) return;
    ref.read(rangoDeBloqueosProvider.notifier).cambiar((
      elegido.start,
      elegido.end,
    ));
  }

  Future<void> _eliminar(
    BuildContext context,
    WidgetRef ref,
    Bloqueo bloqueo,
  ) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Dar de baja el bloqueo?'),
        content: const Text(
          'El horario queda libre, pero las citas ya canceladas no se '
          'restauran.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Dar de baja'),
          ),
        ],
      ),
    );
    if (confirmado != true || !context.mounted) return;
    final mensajero = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(repositorioDeConfiguracionProvider)
          .eliminarBloqueo(bloqueo.id);
      ref.invalidate(bloqueosProvider);
      mensajero.showSnackBar(
        const SnackBar(content: Text('Bloqueo dado de baja')),
      );
    } on Object catch (error) {
      mensajero.showSnackBar(SnackBar(content: Text(mensajeDeError(error))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final consultorios = ref.watch(consultoriosProvider).value ?? const [];
    final veterinarios = ref.watch(veterinariosProvider).value ?? const [];
    final zona = ref.watch(datosDeClinicaProvider).value?.zonaHoraria;
    final (desde, hasta) = ref.watch(rangoDeBloqueosProvider);
    return ListView(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Bloqueos de horario',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
            SizedBox(
              width: 230,
              child: FilledButton.icon(
                onPressed: () =>
                    _nuevo(context, ref, consultorios, veterinarios),
                icon: const Icon(Icons.block),
                label: const Text('Nuevo bloqueo'),
              ),
            ),
          ],
        ),
        const SizedBox(height: VetcatEspaciado.s),
        Row(
          children: [
            Text(
              'Del ${fechaCorta(_fechaTexto(desde))} al '
              '${fechaCorta(_fechaTexto(hasta))}',
            ),
            TextButton(
              onPressed: () => _cambiarRango(context, ref),
              child: const Text('Cambiar rango'),
            ),
          ],
        ),
        const SizedBox(height: VetcatEspaciado.m),
        if (bloqueos.isEmpty)
          const Text('No hay bloqueos en este rango.')
        else
          for (final bloqueo in bloqueos)
            Card(
              child: ListTile(
                title: Text(bloqueo.motivo),
                subtitle: Text(
                  '${fechaHoraEnZona(bloqueo.inicio, zona)} a '
                  '${fechaHoraEnZona(bloqueo.fin, zona)}\n'
                  '${_destino(bloqueo, consultorios, veterinarios)}'
                  '${bloqueo.autorNombre == null ? '' : ' · por ${bloqueo.autorNombre}'}'
                  '${bloqueo.citasCanceladas > 0 ? ' · ${bloqueo.citasCanceladas} citas canceladas' : ''}',
                ),
                onTap: bloqueo.citas.isEmpty
                    ? null
                    : () => showDialog<void>(
                        context: context,
                        builder: (_) => _CitasDelBloqueo(bloqueo),
                      ),
                isThreeLine: true,
                trailing: bloqueo.activo
                    ? IconButton(
                        tooltip: 'Dar de baja',
                        onPressed: () => _eliminar(context, ref, bloqueo),
                        icon: const Icon(Icons.delete_outline),
                      )
                    : null,
              ),
            ),
      ],
    );
  }
}

/// Citas canceladas por un bloqueo, cuando el backend las manda (#535).
class _CitasDelBloqueo extends StatelessWidget {
  const _CitasDelBloqueo(this.bloqueo);

  final Bloqueo bloqueo;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Citas canceladas · ${bloqueo.motivo}'),
    content: SizedBox(
      width: 520,
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final cita in bloqueo.citas)
            ListTile(
              dense: true,
              title: Text(cita.mascotaNombre),
              subtitle: Text(
                '${cita.propietarioNombre} · '
                '${fechaHoraDePared(cita.inicio)} · ${cita.estado}',
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cerrar'),
      ),
    ],
  );
}

class _DialogoDeBloqueo extends ConsumerStatefulWidget {
  const _DialogoDeBloqueo({
    required this.consultorios,
    required this.veterinarios,
  });

  final List<Consultorio> consultorios;
  final List<Veterinario> veterinarios;

  @override
  ConsumerState<_DialogoDeBloqueo> createState() => _EstadoDelBloqueo();
}

class _EstadoDelBloqueo extends ConsumerState<_DialogoDeBloqueo> {
  late String _destinoTipo = widget.veterinarios.isNotEmpty
      ? 'veterinario'
      : 'consultorio';
  late int? _destinoId = _primeroDe(_destinoTipo);
  late final _fecha = TextEditingController(text: _fechaTexto(DateTime.now()));
  late final _repetirHasta = TextEditingController();
  late final _inicio = TextEditingController(text: '09:00');
  late final _fin = TextEditingController(text: '10:00');
  final _motivo = TextEditingController();
  bool _todoElDia = false;
  bool _ocupado = false;
  String? _error;

  int? _primeroDe(String tipo) => tipo == 'veterinario'
      ? (widget.veterinarios.isEmpty ? null : widget.veterinarios.first.id)
      : (widget.consultorios.isEmpty ? null : widget.consultorios.first.id);

  @override
  void dispose() {
    _fecha.dispose();
    _repetirHasta.dispose();
    _inicio.dispose();
    _fin.dispose();
    _motivo.dispose();
    super.dispose();
  }

  DateTime? _rango([bool inicio = true, DateTime? dia]) {
    final fecha = dia ?? DateTime.tryParse(_fecha.text.trim());
    if (fecha == null) return null;
    if (_todoElDia) {
      return inicio
          ? DateTime(fecha.year, fecha.month, fecha.day)
          : DateTime(fecha.year, fecha.month, fecha.day, 23, 59);
    }
    final partes = (inicio ? _inicio : _fin).text.trim().split(':');
    if (partes.length != 2) return null;
    final hora = int.tryParse(partes[0]);
    final minuto = int.tryParse(partes[1]);
    if (hora == null || minuto == null) return null;
    return DateTime(fecha.year, fecha.month, fecha.day, hora, minuto);
  }

  /// Días del bloqueo: el de la fecha y, si se indicó, hasta la de repetición.
  List<DateTime>? _dias() {
    final primera = DateTime.tryParse(_fecha.text.trim());
    if (primera == null) return null;
    final texto = _repetirHasta.text.trim();
    final ultima = texto.isEmpty ? primera : DateTime.tryParse(texto);
    if (ultima == null || ultima.isBefore(primera)) return null;
    final dias = <DateTime>[];
    for (
      var dia = DateTime(primera.year, primera.month, primera.day);
      !dia.isAfter(ultima);
      dia = dia.add(const Duration(days: 1))
    ) {
      dias.add(dia);
    }
    return dias;
  }

  String? _validar() {
    if (_destinoId == null) return 'Elige el destino del bloqueo.';
    if (_motivo.text.trim().isEmpty) return 'Escribe el motivo del bloqueo.';
    final desde = _rango();
    final hasta = _rango(false);
    if (desde == null || hasta == null) {
      return 'Revisa la fecha (AAAA-MM-DD) y las horas (HH:MM).';
    }
    if (!hasta.isAfter(desde)) return 'El fin debe ser mayor que el inicio.';
    if (_dias() == null) {
      return 'La fecha de repetición debe ser igual o posterior.';
    }
    return null;
  }

  Future<void> _revisarYGuardar() async {
    final problema = _validar();
    if (problema != null) {
      setState(() => _error = problema);
      return;
    }
    final destino = _destinoId!;
    final dias = _dias()!;
    final zona = ref.read(datosDeClinicaProvider).value?.zonaHoraria;
    setState(() {
      _ocupado = true;
      _error = null;
    });
    final mensajero = ScaffoldMessenger.of(context);
    final navegador = Navigator.of(context);
    try {
      final repositorio = ref.read(repositorioDeConfiguracionProvider);
      final primero = dias.first;
      final ultimo = dias.last;
      final citas = await repositorio.citasDeAgenda(
        desde: _fechaHoraTexto(primero),
        hasta: _fechaHoraTexto(ultimo.add(const Duration(days: 1))),
        veterinarioId: _destinoTipo == 'veterinario' ? destino : null,
        consultorioId: _destinoTipo == 'consultorio' ? destino : null,
      );
      final afectadas = <int, CitaDeAgenda>{
        for (final cita in citas)
          if ((cita.estado == 'PENDIENTE' || cita.estado == 'CONFIRMADA') &&
              _seSolapa(cita, dias, zona))
            cita.id: cita,
      }.values.toList();
      if (afectadas.isNotEmpty && mounted) {
        final seguir = await showDialog<bool>(
          context: context,
          builder: (_) =>
              _ConfirmarBloqueo(citas: afectadas, motivo: _motivo.text.trim()),
        );
        if (seguir != true) {
          if (mounted) setState(() => _ocupado = false);
          return;
        }
      }
      var canceladas = 0;
      for (final dia in dias) {
        final desde = _rango(true, dia)!;
        final hasta = _rango(false, dia)!;
        final bloqueo = await repositorio.crearBloqueo(
          BloqueoRequest(
            veterinarioId: _destinoTipo == 'veterinario' ? destino : null,
            consultorioId: _destinoTipo == 'consultorio' ? destino : null,
            inicio: isoConDesfase(desde, desfaseDeZona(zona, desde)),
            fin: isoConDesfase(hasta, desfaseDeZona(zona, hasta)),
            motivo: _motivo.text.trim(),
          ),
        );
        canceladas += bloqueo.citasCanceladas;
      }
      ref.invalidate(bloqueosProvider);
      navegador.pop(
        dias.length > 1
            ? 'Bloqueo guardado en ${dias.length} días'
            : canceladas > 0
            ? 'Bloqueo guardado; se cancelaron $canceladas citas'
            : 'Bloqueo guardado',
      );
      mensajero.showSnackBar(const SnackBar(content: Text('Bloqueo guardado')));
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _ocupado = false;
          _error = mensajeDeError(error);
        });
      }
    }
  }

  bool _seSolapa(CitaDeAgenda cita, List<DateTime> dias, String? zona) {
    final inicio = DateTime.tryParse(cita.inicio);
    final fin = DateTime.tryParse(cita.fin);
    if (inicio == null || fin == null) return false;
    return dias.any((dia) {
      final desde = _instante(_rango(true, dia)!, zona);
      final hasta = _instante(_rango(false, dia)!, zona);
      return inicio.isBefore(hasta) && fin.isAfter(desde);
    });
  }

  /// Instante UTC de una hora de pared de la clínica.
  DateTime _instante(DateTime pared, String? zona) => DateTime.utc(
    pared.year,
    pared.month,
    pared.day,
    pared.hour,
    pared.minute,
  ).subtract(desfaseDeZona(zona, pared));

  @override
  Widget build(BuildContext context) {
    final destinos = _destinoTipo == 'veterinario'
        ? [
            for (final v in widget.veterinarios)
              (v.id, v.nombre ?? 'Veterinario #${v.id}'),
          ]
        : [for (final c in widget.consultorios) (c.id, c.nombre)];
    return AlertDialog(
      title: const Text('Nuevo bloqueo'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _destinoTipo,
                decoration: const InputDecoration(labelText: 'Bloquear'),
                items: [
                  if (widget.veterinarios.isNotEmpty)
                    const DropdownMenuItem(
                      value: 'veterinario',
                      child: Text('Veterinario'),
                    ),
                  if (widget.consultorios.isNotEmpty)
                    const DropdownMenuItem(
                      value: 'consultorio',
                      child: Text('Consultorio'),
                    ),
                ],
                onChanged: _ocupado
                    ? null
                    : (valor) => setState(() {
                        _destinoTipo = valor!;
                        _destinoId = _primeroDe(valor);
                      }),
              ),
              const SizedBox(height: VetcatEspaciado.s),
              if (destinos.isEmpty)
                const InputDecorator(
                  decoration: InputDecoration(labelText: 'Destino'),
                  child: Text('No hay destinos disponibles.'),
                )
              else
                DropdownButtonFormField<int>(
                  initialValue: _destinoId,
                  decoration: const InputDecoration(labelText: 'Destino'),
                  items: [
                    for (final (id, nombre) in destinos)
                      DropdownMenuItem(value: id, child: Text(nombre)),
                  ],
                  onChanged: _ocupado
                      ? null
                      : (valor) => setState(() => _destinoId = valor),
                ),
              const SizedBox(height: VetcatEspaciado.s),
              TextField(
                controller: _fecha,
                enabled: !_ocupado,
                decoration: const InputDecoration(
                  labelText: 'Fecha',
                  hintText: 'AAAA-MM-DD',
                ),
              ),
              TextField(
                controller: _repetirHasta,
                enabled: !_ocupado,
                decoration: const InputDecoration(
                  labelText: 'Repetir hasta (opcional)',
                  hintText: 'AAAA-MM-DD',
                  helperText:
                      'Se crea un bloqueo por cada día del rango, uno por uno.',
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Todo el día'),
                value: _todoElDia,
                onChanged: _ocupado
                    ? null
                    : (valor) => setState(() => _todoElDia = valor),
              ),
              if (!_todoElDia)
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _inicio,
                        enabled: !_ocupado,
                        decoration: const InputDecoration(
                          labelText: 'Desde',
                          hintText: '09:00',
                        ),
                      ),
                    ),
                    const SizedBox(width: VetcatEspaciado.s),
                    Expanded(
                      child: TextField(
                        controller: _fin,
                        enabled: !_ocupado,
                        decoration: const InputDecoration(
                          labelText: 'Hasta',
                          hintText: '10:00',
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: VetcatEspaciado.s),
              TextField(
                controller: _motivo,
                enabled: !_ocupado,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Motivo',
                  hintText: 'Ausencia, mantenimiento, festivo…',
                ),
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _ocupado ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _ocupado ? null : _revisarYGuardar,
          child: Text(_ocupado ? 'Revisando…' : 'Revisar y bloquear'),
        ),
      ],
    );
  }
}

class _ConfirmarBloqueo extends StatelessWidget {
  const _ConfirmarBloqueo({required this.citas, required this.motivo});

  final List<CitaDeAgenda> citas;
  final String motivo;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      citas.length == 1
          ? 'Se cancelará 1 cita'
          : 'Se cancelarán ${citas.length} citas',
    ),
    content: SizedBox(
      width: 520,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Estas citas caen dentro del bloqueo y se cancelarán con el '
            'motivo «$motivo». Se avisará a su propietario.',
          ),
          const SizedBox(height: VetcatEspaciado.s),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final cita in citas)
                  ListTile(
                    dense: true,
                    title: Text(cita.mascotaNombre),
                    subtitle: Text(
                      '${cita.propietarioNombre} · '
                      '${fechaHoraDePared(cita.inicio)} · ${cita.estado}',
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Dejar sin guardar'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, true),
        child: const Text('Confirmar bloqueo'),
      ),
    ],
  );
}
