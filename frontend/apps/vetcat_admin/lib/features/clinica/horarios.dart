import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_configuracion.dart';
import '../../datos/modelos_de_personal.dart';
import '../../datos/proveedores.dart';
import '../comunes.dart';

const _dias = [
  '',
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
  'Domingo',
];

String _hora(String? hora) =>
    hora == null ? '' : (hora.length >= 5 ? hora.substring(0, 5) : hora);

String _descripcion(Horario horario) {
  final dia = horario.fecha != null
      ? 'Excepción ${fechaCorta(horario.fecha)}'
      : _dias[horario.diaSemana ?? 0];
  if (horario.esCierre) return 'Cierre · $dia';
  return '$dia · ${_hora(horario.horaInicio)} a ${_hora(horario.horaFin)}';
}

/// Horarios y cierres por consultorio (CON-006). Al cambiar uno se listan las
/// citas futuras que podrían quedar fuera, sin cancelarlas.
class SeccionHorarios extends ConsumerWidget {
  const SeccionHorarios({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final consultorios = ref.watch(consultoriosProvider).value ?? const [];
    return Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      child: ref
          .watch(horariosProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => VetcatMensaje(
              mensajeDeError(error),
              alReintentar: () => ref.invalidate(horariosProvider),
            ),
            data: (horarios) => _ListaDeHorarios(
              consultorios: consultorios,
              horarios: horarios,
            ),
          ),
    );
  }
}

class _ListaDeHorarios extends ConsumerWidget {
  const _ListaDeHorarios({required this.consultorios, required this.horarios});

  final List<Consultorio> consultorios;
  final List<Horario> horarios;

  Future<void> _abrir(
    BuildContext context,
    WidgetRef ref, [
    Horario? horario,
  ]) async {
    if (consultorios.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Primero crea un consultorio en Configuración.'),
        ),
      );
      return;
    }
    final mensaje = await showDialog<String>(
      context: context,
      builder: (_) =>
          _DialogoDeHorario(horario: horario, consultorios: consultorios),
    );
    if (mensaje == null || !context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mensaje)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListView(
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              'Horarios de atención',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
          SizedBox(
            width: 230,
            child: FilledButton.icon(
              onPressed: () => _abrir(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Nuevo horario'),
            ),
          ),
        ],
      ),
      const SizedBox(height: VetcatEspaciado.s),
      Text(
        'Define las franjas semanales, las excepciones por fecha y los cierres '
        'de cada consultorio.',
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      const SizedBox(height: VetcatEspaciado.m),
      for (final consultorio in consultorios) ...[
        Text(
          consultorio.nombre,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: VetcatEspaciado.xs),
        if (horarios.every((h) => h.consultorioId != consultorio.id))
          const Padding(
            padding: EdgeInsets.only(bottom: VetcatEspaciado.m),
            child: Text('Sin horarios definidos.'),
          )
        else
          for (final horario in horarios.where(
            (h) => h.consultorioId == consultorio.id,
          ))
            Card(
              child: ListTile(
                title: Text(_descripcion(horario)),
                subtitle: Text(horario.activo ? 'Activo' : 'Inactivo'),
                trailing: IconButton(
                  tooltip: 'Editar',
                  onPressed: () => _abrir(context, ref, horario),
                  icon: const Icon(Icons.edit_outlined),
                ),
              ),
            ),
        const SizedBox(height: VetcatEspaciado.m),
      ],
      _HorariosDeVeterinarios(),
    ],
  );
}

class _DialogoDeHorario extends ConsumerStatefulWidget {
  const _DialogoDeHorario({required this.consultorios, this.horario});

  final List<Consultorio> consultorios;
  final Horario? horario;

  @override
  ConsumerState<_DialogoDeHorario> createState() => _EstadoDelHorario();
}

class _EstadoDelHorario extends ConsumerState<_DialogoDeHorario> {
  late int _consultorioId =
      widget.horario?.consultorioId ?? widget.consultorios.first.id;
  late String _tipo = widget.horario?.esCierre == true
      ? 'cierre'
      : widget.horario?.fecha != null
      ? 'excepcion'
      : 'semanal';
  late int _dia = widget.horario?.diaSemana ?? 1;
  late final _fecha = TextEditingController(text: widget.horario?.fecha);
  late final _inicio = TextEditingController(
    text: _hora(widget.horario?.horaInicio),
  );
  late final _fin = TextEditingController(text: _hora(widget.horario?.horaFin));
  late bool _activo = widget.horario?.activo ?? true;
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _fecha.dispose();
    _inicio.dispose();
    _fin.dispose();
    super.dispose();
  }

  String? _validar() {
    if (_tipo == 'excepcion' && DateTime.tryParse(_fecha.text.trim()) == null) {
      return 'Escribe la fecha como AAAA-MM-DD.';
    }
    if (_tipo != 'cierre') {
      final inicio = _inicio.text.trim();
      final fin = _fin.text.trim();
      final formato = RegExp(r'^\d{2}:\d{2}$');
      if (!formato.hasMatch(inicio) || !formato.hasMatch(fin)) {
        return 'Escribe las horas como HH:MM.';
      }
      if (fin.compareTo(inicio) <= 0) return 'La hora final debe ser mayor.';
    }
    return null;
  }

  Future<void> _guardar() async {
    final problema = _validar();
    if (problema != null) {
      setState(() => _error = problema);
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    final mensajero = ScaffoldMessenger.of(context);
    final navegador = Navigator.of(context);
    try {
      final original = widget.horario;
      if (original != null) {
        final afectadas = await ref
            .read(repositorioDeConfiguracionProvider)
            .citasAfectadasDeConsultorio(_consultorioId);
        if (afectadas.isNotEmpty && mounted) {
          final seguir = await showDialog<bool>(
            context: context,
            builder: (_) => DialogoDeCitasAfectadas(
              titulo: 'Citas futuras del consultorio',
              citas: afectadas,
              textoBoton: 'Guardar de todos modos',
              aviso:
                  'Cambiar el horario no cancela citas, pero estas pueden '
                  'quedar fuera del nuevo horario. Revísalas.',
            ),
          );
          if (seguir != true) {
            if (mounted) setState(() => _guardando = false);
            return;
          }
        }
      }
      final peticion = HorarioRequest(
        consultorioId: _consultorioId,
        esCierre: _tipo == 'cierre',
        activo: original == null ? null : _activo,
        diaSemana: _tipo == 'excepcion' ? null : _dia,
        fecha: _tipo == 'excepcion' ? _fecha.text.trim() : null,
        horaInicio: _tipo == 'cierre' ? null : _inicio.text.trim(),
        horaFin: _tipo == 'cierre' ? null : _fin.text.trim(),
      );
      final repositorio = ref.read(repositorioDeConfiguracionProvider);
      if (original == null) {
        await repositorio.crearHorario(peticion);
      } else {
        await repositorio.editarHorario(original.id, peticion);
      }
      ref.invalidate(horariosProvider);
      navegador.pop('Horario guardado');
      mensajero.showSnackBar(const SnackBar(content: Text('Horario guardado')));
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _guardando = false;
          _error = mensajeDeError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final titulo = widget.horario == null ? 'Nuevo horario' : 'Editar horario';
    return AlertDialog(
      title: Text(titulo),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: _consultorioId,
                decoration: const InputDecoration(labelText: 'Consultorio'),
                items: [
                  for (final consultorio in widget.consultorios)
                    DropdownMenuItem(
                      value: consultorio.id,
                      child: Text(consultorio.nombre),
                    ),
                ],
                onChanged: _guardando
                    ? null
                    : (valor) => setState(() => _consultorioId = valor!),
              ),
              const SizedBox(height: VetcatEspaciado.s),
              DropdownButtonFormField<String>(
                initialValue: _tipo,
                decoration: const InputDecoration(labelText: 'Tipo'),
                items: const [
                  DropdownMenuItem(value: 'semanal', child: Text('Semanal')),
                  DropdownMenuItem(
                    value: 'excepcion',
                    child: Text('Excepción'),
                  ),
                  DropdownMenuItem(value: 'cierre', child: Text('Cierre')),
                ],
                onChanged: _guardando
                    ? null
                    : (valor) => setState(() => _tipo = valor!),
              ),
              const SizedBox(height: VetcatEspaciado.s),
              if (_tipo == 'excepcion')
                TextField(
                  controller: _fecha,
                  enabled: !_guardando,
                  decoration: const InputDecoration(
                    labelText: 'Fecha',
                    hintText: 'AAAA-MM-DD',
                  ),
                )
              else
                DropdownButtonFormField<int>(
                  initialValue: _dia,
                  decoration: const InputDecoration(labelText: 'Día'),
                  items: [
                    for (var dia = 1; dia <= 7; dia++)
                      DropdownMenuItem(value: dia, child: Text(_dias[dia])),
                  ],
                  onChanged: _guardando
                      ? null
                      : (valor) => setState(() => _dia = valor!),
                ),
              if (_tipo != 'cierre') ...[
                const SizedBox(height: VetcatEspaciado.s),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _inicio,
                        enabled: !_guardando,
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
                        enabled: !_guardando,
                        decoration: const InputDecoration(
                          labelText: 'Hasta',
                          hintText: '18:00',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (widget.horario != null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Activo'),
                  value: _activo,
                  onChanged: _guardando
                      ? null
                      : (valor) => setState(() => _activo = valor),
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
          onPressed: _guardando ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _guardando ? null : _guardar,
          child: Text(_guardando ? 'Guardando…' : 'Guardar'),
        ),
      ],
    );
  }
}


String _nombreDeVeterinario(
  int id,
  List<Veterinario> veterinarios,
  List<MiembroDelPersonal> personal,
) {
  for (final veterinario in veterinarios) {
    if (veterinario.id != id) continue;
    final propio = veterinario.nombre?.trim();
    if (propio != null && propio.isNotEmpty) return propio;
    for (final miembro in personal) {
      final nombre = miembro.nombre?.trim();
      if (miembro.keycloakId == veterinario.keycloakId &&
          nombre != null &&
          nombre.isNotEmpty) {
        return nombre;
      }
    }
    return 'Veterinario #$id';
  }
  return 'Veterinario #$id';
}

/// Horario semanal de cada veterinario (`/horarios-veterinario`, CON-006).
/// Un veterinario sin horario no aparece disponible.
class _HorariosDeVeterinarios extends ConsumerWidget {
  const _HorariosDeVeterinarios();

  Future<void> _abrir(
    BuildContext context,
    WidgetRef ref,
    List<Veterinario> veterinarios, [
    HorarioVeterinario? horario,
  ]) async {
    final mensaje = await showDialog<String>(
      context: context,
      builder: (_) => _DialogoDeHorarioVeterinario(
        veterinarios: veterinarios,
        horario: horario,
      ),
    );
    if (mensaje == null || !context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mensaje)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final veterinarios = ref.watch(veterinariosProvider).value ?? const [];
    final personal = ref.watch(personalProvider).value ?? const [];
    return ref
        .watch(horariosVeterinarioProvider)
        .when(
          loading: () => const Padding(
            padding: EdgeInsets.all(VetcatEspaciado.m),
            child: CircularProgressIndicator(),
          ),
          error: (error, _) => VetcatMensaje(
            mensajeDeError(error),
            alReintentar: () => ref.invalidate(horariosVeterinarioProvider),
          ),
          data: (horarios) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Horario de los veterinarios',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  SizedBox(
                    width: 230,
                    child: FilledButton.icon(
                      onPressed: veterinarios.isEmpty
                          ? null
                          : () => _abrir(context, ref, veterinarios),
                      icon: const Icon(Icons.add),
                      label: const Text('Nuevo horario médico'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: VetcatEspaciado.xs),
              if (horarios.isEmpty)
                const Text(
                  'Ningún veterinario tiene horario: no aparecen como '
                  'disponibles.',
                )
              else
                for (final horario in horarios)
                  Card(
                    child: ListTile(
                      title: Text(
                        '${_dias[horario.diaSemana]} · '
                        '${_hora(horario.horaInicio)} a '
                        '${_hora(horario.horaFin)}',
                      ),
                      subtitle: Text(
                        '${_nombreDeVeterinario(horario.veterinarioId, veterinarios, personal)}'
                        '${horario.activo ? '' : ' · Inactivo'}',
                      ),
                      trailing: IconButton(
                        tooltip: 'Editar',
                        onPressed: () =>
                            _abrir(context, ref, veterinarios, horario),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                    ),
                  ),
            ],
          ),
        );
  }
}

class _DialogoDeHorarioVeterinario extends ConsumerStatefulWidget {
  const _DialogoDeHorarioVeterinario({
    required this.veterinarios,
    this.horario,
  });

  final List<Veterinario> veterinarios;
  final HorarioVeterinario? horario;

  @override
  ConsumerState<_DialogoDeHorarioVeterinario> createState() =>
      _EstadoDelHorarioVeterinario();
}

class _EstadoDelHorarioVeterinario
    extends ConsumerState<_DialogoDeHorarioVeterinario> {
  late int _veterinarioId =
      widget.horario?.veterinarioId ?? widget.veterinarios.first.id;
  late int _dia = widget.horario?.diaSemana ?? 1;
  late final _inicio = TextEditingController(
    text: _hora(widget.horario?.horaInicio),
  );
  late final _fin = TextEditingController(
    text: _hora(widget.horario?.horaFin),
  );
  late bool _activo = widget.horario?.activo ?? true;
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _inicio.dispose();
    _fin.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final formato = RegExp(r'^\d{2}:\d{2}$');
    if (!formato.hasMatch(_inicio.text.trim()) ||
        !formato.hasMatch(_fin.text.trim()) ||
        _fin.text.trim().compareTo(_inicio.text.trim()) <= 0) {
      setState(() => _error = 'Escribe un rango HH:MM válido.');
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    final mensajero = ScaffoldMessenger.of(context);
    final navegador = Navigator.of(context);
    try {
      if (widget.horario != null) {
        final afectadas = await ref
            .read(repositorioDeConfiguracionProvider)
            .citasAfectadasDeVeterinario(_veterinarioId);
        if (afectadas.isNotEmpty && mounted) {
          final seguir = await showDialog<bool>(
            context: context,
            builder: (_) => DialogoDeCitasAfectadas(
              titulo: 'Citas futuras del veterinario',
              citas: afectadas,
              textoBoton: 'Guardar de todos modos',
              aviso:
                  'Cambiar el horario no cancela citas, pero estas pueden '
                  'quedar fuera del nuevo horario. Revísalas.',
            ),
          );
          if (seguir != true) {
            if (mounted) setState(() => _guardando = false);
            return;
          }
        }
      }
      final peticion = HorarioVeterinarioRequest(
        veterinarioId: _veterinarioId,
        diaSemana: _dia,
        horaInicio: _inicio.text.trim(),
        horaFin: _fin.text.trim(),
        activo: widget.horario == null ? null : _activo,
      );
      final repositorio = ref.read(repositorioDeConfiguracionProvider);
      if (widget.horario == null) {
        await repositorio.crearHorarioVeterinario(peticion);
      } else {
        await repositorio.editarHorarioVeterinario(widget.horario!.id, peticion);
      }
      ref.invalidate(horariosVeterinarioProvider);
      navegador.pop('Horario del veterinario guardado');
      mensajero.showSnackBar(
        const SnackBar(content: Text('Horario del veterinario guardado')),
      );
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _guardando = false;
          _error = mensajeDeError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.horario == null ? 'Nuevo horario médico' : 'Editar horario médico',
    ),
    content: SizedBox(
      width: 480,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<int>(
            initialValue: _veterinarioId,
            decoration: const InputDecoration(labelText: 'Veterinario'),
            items: [
              for (final veterinario in widget.veterinarios)
                DropdownMenuItem(
                  value: veterinario.id,
                  child: Text(
                    veterinario.nombre ?? 'Veterinario #${veterinario.id}',
                  ),
                ),
            ],
            onChanged: _guardando
                ? null
                : (valor) => setState(() => _veterinarioId = valor!),
          ),
          const SizedBox(height: VetcatEspaciado.s),
          DropdownButtonFormField<int>(
            initialValue: _dia,
            decoration: const InputDecoration(labelText: 'Día'),
            items: [
              for (var dia = 1; dia <= 7; dia++)
                DropdownMenuItem(value: dia, child: Text(_dias[dia])),
            ],
            onChanged: _guardando
                ? null
                : (valor) => setState(() => _dia = valor!),
          ),
          const SizedBox(height: VetcatEspaciado.s),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _inicio,
                  enabled: !_guardando,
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
                  enabled: !_guardando,
                  decoration: const InputDecoration(
                    labelText: 'Hasta',
                    hintText: '18:00',
                  ),
                ),
              ),
            ],
          ),
          if (widget.horario != null)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Activo'),
              value: _activo,
              onChanged: _guardando
                  ? null
                  : (valor) => setState(() => _activo = valor),
            ),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _guardando ? null : () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: _guardando ? null : _guardar,
        child: Text(_guardando ? 'Guardando…' : 'Guardar'),
      ),
    ],
  );
}
