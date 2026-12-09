import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_configuracion.dart';
import '../../datos/proveedores.dart';
import '../../datos/repositorio_de_agenda.dart';
import 'agenda.dart';
import 'campos_de_agenda.dart';
import 'dialogo_de_cita.dart';

String _fechaIso(DateTime f) =>
    '${f.year.toString().padLeft(4, '0')}-'
    '${f.month.toString().padLeft(2, '0')}-${f.day.toString().padLeft(2, '0')}';

/// Lo elegido en la consulta para agendar en esa franja.
typedef FranjaParaAgendar = ({
  DateTime dia,
  int duracion,
  int consultorioId,
  int veterinarioId,
  FranjaDisponible franja,
});

/// Consulta de disponibilidad (AGE-013): franjas libres de un día para un
/// veterinario y un consultorio, tal como las calcula el backend. Cualquiera
/// que ve la agenda puede consultar la de otro veterinario; «Agendar aquí»
/// solo se ofrece en las agendas en que la persona puede agendar. Devuelve la
/// franja elegida para abrir con ella la nueva cita.
class DialogoDeDisponibilidad extends ConsumerStatefulWidget {
  const DialogoDeDisponibilidad({required this.diaInicial, super.key});

  final DateTime diaInicial;

  @override
  ConsumerState<DialogoDeDisponibilidad> createState() => _Estado();
}

class _Estado extends ConsumerState<DialogoDeDisponibilidad> {
  final _dia = TextEditingController();
  DateTime? _fecha;
  String? _errorDeDia;
  int _duracion = 30;
  late int? _consultorioId = ref.read(filtroDeAgendaProvider).consultorioId;
  late int? _veterinarioId = ref.read(filtroDeAgendaProvider).veterinarioId;
  List<FranjaDisponible>? _franjas;
  FranjaDisponible? _franja;
  bool _cargando = false;
  String? _error;
  int _consulta = 0;

  DateTime get _hoy {
    final ahora = horaDePared(ref.read(relojDeAgendaProvider)());
    return DateTime.utc(ahora.year, ahora.month, ahora.day);
  }

  @override
  void initState() {
    super.initState();
    _fecha = widget.diaInicial.isBefore(_hoy) ? _hoy : widget.diaInicial;
    _dia.text = _fechaIso(_fecha!);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _cargar();
    });
  }

  @override
  void dispose() {
    _dia.dispose();
    super.dispose();
  }

  void _cambiarDia(String texto) {
    final fecha = leerDia(texto);
    setState(() {
      _errorDeDia = fecha == null
          ? 'Usa AAAA-MM-DD.'
          : fecha.isBefore(_hoy)
          ? 'Elige hoy o un día posterior.'
          : null;
      _fecha = _errorDeDia == null ? fecha : null;
    });
    _cargar();
  }

  Future<void> _cargar() async {
    final numero = ++_consulta;
    setState(() {
      _franjas = null;
      _franja = null;
      _cargando = false;
      _error = null;
    });
    final fecha = _fecha;
    final consultorio = _consultorioId;
    final veterinario = _veterinarioId;
    if (fecha == null || consultorio == null || veterinario == null) return;
    setState(() => _cargando = true);
    try {
      final franjas = await ref
          .read(repositorioDeAgendaProvider)
          .franjas(
            fecha: _fechaIso(fecha),
            veterinarioId: veterinario,
            consultorioId: consultorio,
            duracionMinutos: _duracion,
          );
      if (!mounted || numero != _consulta) return;
      setState(() {
        _franjas = franjas;
        _cargando = false;
      });
    } on Object catch (e) {
      if (!mounted || numero != _consulta) return;
      setState(() {
        _cargando = false;
        _error = mensajeDeError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final permiso = ref.watch(permisoDeAgendarProvider);
    final veterinarios = ref.watch(veterinariosProvider);
    final puedeAgendar =
        veterinarios.value?.any(
          (v) => v.id == _veterinarioId && permiso.veterinario(v),
        ) ??
        false;
    final franja = _franja;
    return AlertDialog(
      title: const Text('Disponibilidad'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _dia,
                onChanged: _cambiarDia,
                decoration: InputDecoration(
                  labelText: 'Día',
                  hintText: 'AAAA-MM-DD',
                  errorText: _errorDeDia,
                ),
              ),
              const SizedBox(height: VetcatEspaciado.m),
              Text('Duración', style: Theme.of(context).textTheme.titleSmall),
              Wrap(
                spacing: VetcatEspaciado.s,
                children: [
                  for (final minutos in duracionesDeCita)
                    ChoiceChip(
                      label: Text('$minutos min'),
                      selected: _duracion == minutos,
                      onSelected: (_) {
                        setState(() => _duracion = minutos);
                        _cargar();
                      },
                    ),
                ],
              ),
              const SizedBox(height: VetcatEspaciado.m),
              SelectorDeAgenda<Consultorio>(
                etiqueta: 'Consultorio',
                datos: ref.watch(consultoriosProvider),
                visible: (c) => c.activo,
                valor: _consultorioId,
                id: (c) => c.id,
                nombre: (c) => c.nombre,
                alElegir: (id) {
                  setState(() => _consultorioId = id);
                  _cargar();
                },
              ),
              const SizedBox(height: VetcatEspaciado.m),
              SelectorDeAgenda<Veterinario>(
                etiqueta: 'Veterinario',
                datos: veterinarios,
                visible: (_) => true,
                valor: _veterinarioId,
                id: (v) => v.id,
                nombre: (v) => v.nombre ?? 'Veterinario ${v.id}',
                alElegir: (id) {
                  setState(() => _veterinarioId = id);
                  _cargar();
                },
              ),
              const SizedBox(height: VetcatEspaciado.m),
              SeccionDeFranjas(
                franjas: _franjas,
                cargando: _cargando,
                elegida: franja,
                alElegir: (f) => setState(() => _franja = f),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: VetcatEspaciado.s),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: VetcatColores.error),
                  ),
                ),
              if (!puedeAgendar && _franjas != null && _franjas!.isNotEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: VetcatEspaciado.s),
                  child: Text('Solo puedes agendar en tu propia agenda.'),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
        if (puedeAgendar)
          SizedBox(
            width: 170,
            child: FilledButton(
              onPressed: franja == null
                  ? null
                  : () => Navigator.of(context).pop<FranjaParaAgendar>((
                      dia: _fecha!,
                      duracion: _duracion,
                      consultorioId: _consultorioId!,
                      veterinarioId: _veterinarioId!,
                      franja: franja,
                    )),
              child: const Text('Agendar aquí'),
            ),
          ),
      ],
    );
  }
}
