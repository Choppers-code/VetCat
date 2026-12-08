import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'repositorio_de_vacunas.dart';
import 'textos_de_vacunas.dart';

/// Abre el formulario de aplicación. Sin [aplicacion] registra una nueva
/// (VAC-002); con ella corrige la existente (VAC-002/EXP-006). Solo el
/// veterinario llega aquí; el backend lo vuelve a comprobar.
Future<bool?> abrirFormularioDeAplicacion(
  BuildContext context, {
  required int mascotaId,
  required Especie especie,
  VacunaAplicada? aplicacion,
}) => Navigator.of(context).push<bool>(
  MaterialPageRoute(
    builder: (_) => FormularioDeAplicacion(
      mascotaId: mascotaId,
      especie: especie,
      aplicacion: aplicacion,
    ),
  ),
);

DateTime _soloFecha(DateTime f) => DateTime(f.year, f.month, f.day);

String? _textoOpcional(String texto) {
  final limpio = texto.trim();
  return limpio.isEmpty ? null : limpio;
}

/// Alta y corrección de una aplicación de vacuna (VAC-002 a VAC-004). La
/// fecha no puede ser futura, la vacuna debe ser de la especie de la mascota
/// y la próxima dosis se calcula en el backend; aquí solo se ajusta.
class FormularioDeAplicacion extends ConsumerStatefulWidget {
  const FormularioDeAplicacion({
    required this.mascotaId,
    required this.especie,
    this.aplicacion,
    super.key,
  });

  final int mascotaId;
  final Especie especie;
  final VacunaAplicada? aplicacion;

  @override
  ConsumerState<FormularioDeAplicacion> createState() => _Estado();
}

class _Estado extends ConsumerState<FormularioDeAplicacion> {
  late final _lote = TextEditingController(text: widget.aplicacion?.lote);
  late final _observaciones = TextEditingController(
    text: widget.aplicacion?.observaciones,
  );
  late DateTime _fecha = widget.aplicacion?.fechaAplicacion ?? DateTime.now();
  late bool _ajustar = widget.aplicacion?.proximaDosisAjustada ?? false;
  late DateTime _proxima =
      widget.aplicacion?.proximaDosis ??
      DateTime.now().add(const Duration(days: 365));
  int? _vacunaId;
  bool _guardando = false;
  String? _error;

  bool get _corrige => widget.aplicacion != null;

  @override
  void dispose() {
    _lote.dispose();
    _observaciones.dispose();
    super.dispose();
  }

  Future<void> _elegirFecha() async {
    final hoy = _soloFecha(DateTime.now());
    final elegida = await showDatePicker(
      context: context,
      initialDate: _fecha.isAfter(hoy) ? hoy : _fecha,
      firstDate: DateTime(2000),
      lastDate: hoy,
    );
    if (elegida != null && mounted) setState(() => _fecha = elegida);
  }

  Future<void> _elegirProxima() async {
    final primera = _soloFecha(_fecha).add(const Duration(days: 1));
    final elegida = await showDatePicker(
      context: context,
      initialDate: _proxima.isAfter(primera) ? _proxima : primera,
      firstDate: primera,
      lastDate: DateTime(_fecha.year + 10, 12, 31),
    );
    if (elegida != null && mounted) setState(() => _proxima = elegida);
  }

  Future<void> _guardar() async {
    final fecha = _soloFecha(_fecha);
    if (fecha.isAfter(_soloFecha(DateTime.now()))) {
      setState(() => _error = 'La fecha de aplicación no puede ser futura.');
      return;
    }
    final ajuste = _ajustar ? _soloFecha(_proxima) : null;
    if (ajuste != null && !ajuste.isAfter(fecha)) {
      setState(
        () => _error =
            'La próxima dosis debe ser posterior a la fecha de aplicación.',
      );
      return;
    }
    final vacunaId = _vacunaId;
    if (!_corrige && vacunaId == null) {
      setState(() => _error = 'Elige la vacuna.');
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    final repositorio = ref.read(repositorioDeAplicacionesProvider);
    // Se capturan antes de los await: al volver de guardar el formulario
    // puede estar desmontado y ni context ni widget sirven.
    final contenedor = ProviderScope.containerOf(context, listen: false);
    final mascotaId = widget.mascotaId;
    try {
      final aplicacion = widget.aplicacion;
      if (aplicacion == null) {
        final creada = await repositorio.aplicar(
          mascotaId: mascotaId,
          vacunaId: vacunaId!,
          fechaAplicacion: fecha,
          lote: _textoOpcional(_lote.text),
          observaciones: _textoOpcional(_observaciones.text),
        );
        if (!mounted) {
          // La aplicación ya quedó registrada: la cartilla se refresca igual
          // aunque el formulario ya no exista, para no aplicarla dos veces.
          contenedor.invalidate(cartillaDeVacunasProvider(mascotaId));
          return;
        }
        setState(() => _guardando = false);
        await _mostrarProximaDosis(creada);
        contenedor.invalidate(cartillaDeVacunasProvider(mascotaId));
      } else {
        await repositorio.corregir(
          aplicacion.id,
          mascotaId: widget.mascotaId,
          vacunaId: aplicacion.vacunaId,
          versionBase: aplicacion.version,
          fechaAplicacion: fecha,
          lote: _textoOpcional(_lote.text),
          observaciones: _textoOpcional(_observaciones.text),
          proximaDosis: ajuste,
        );
        contenedor.invalidate(cartillaDeVacunasProvider(widget.mascotaId));
      }
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = textoDeErrorDeVacuna(e);
      });
      return;
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  /// Tras aplicar, muestra la próxima dosis que calculó el backend y deja
  /// ajustarla con una corrección versionada (VAC-003 y VAC-004).
  Future<void> _mostrarProximaDosis(VacunaAplicada creada) => showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DialogoDeProximaDosis(aplicacion: creada),
  );

  @override
  Widget build(BuildContext context) {
    final catalogo = ref.watch(catalogoDeVacunasProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(_corrige ? 'Corregir aplicación' : 'Aplicar vacuna'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(VetcatEspaciado.m),
        children: [
          catalogo.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => VetcatMensaje(
              textoDeErrorDeVacuna(e),
              alReintentar: () => ref.invalidate(catalogoDeVacunasProvider),
            ),
            data: (lista) {
              final vacunas = [
                for (final v in lista)
                  if (v.especie == widget.especie && v.id != null) v,
              ];
              if (widget.aplicacion case final a?) {
                return Text(
                  'Vacuna: ${nombreDeVacuna(a.vacunaId, lista)}',
                  style: Theme.of(context).textTheme.titleMedium,
                );
              }
              if (vacunas.isEmpty) {
                return const Text(
                  'No hay vacunas de la especie de la mascota en el catálogo.',
                );
              }
              return DropdownButtonFormField<int>(
                initialValue: vacunas.any((v) => v.id == _vacunaId)
                    ? _vacunaId
                    : null,
                decoration: const InputDecoration(labelText: 'Vacuna'),
                items: [
                  for (final v in vacunas)
                    DropdownMenuItem(value: v.id, child: Text(v.nombre)),
                ],
                onChanged: _guardando
                    ? null
                    : (id) => setState(() => _vacunaId = id),
              );
            },
          ),
          const SizedBox(height: VetcatEspaciado.m),
          InkWell(
            onTap: _guardando ? null : _elegirFecha,
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Fecha de aplicación',
              ),
              child: Text(fechaCorta(_fecha)),
            ),
          ),
          const SizedBox(height: VetcatEspaciado.m),
          TextField(
            controller: _lote,
            maxLength: 100,
            decoration: const InputDecoration(labelText: 'Lote (opcional)'),
          ),
          const SizedBox(height: VetcatEspaciado.s),
          TextField(
            controller: _observaciones,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Observaciones (opcional)',
            ),
          ),
          if (widget.aplicacion case final a?) ...[
            const SizedBox(height: VetcatEspaciado.s),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ajustar la próxima dosis'),
              subtitle: Text(
                'Calculada por el backend: '
                '${fechaCorta(a.proximaDosisCalculada)}',
              ),
              value: _ajustar,
              onChanged: _guardando
                  ? null
                  : (v) => setState(() => _ajustar = v),
            ),
            if (_ajustar)
              InkWell(
                onTap: _guardando ? null : _elegirProxima,
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Próxima dosis'),
                  child: Text(fechaCorta(_proxima)),
                ),
              ),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: VetcatEspaciado.s),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: VetcatEspaciado.m),
          FilledButton(
            onPressed: _guardando ? null : _guardar,
            child: Text(_guardando ? 'Guardando…' : 'Guardar'),
          ),
        ],
      ),
    );
  }
}

/// Próxima dosis calculada tras aplicar. Si el veterinario elige otra fecha,
/// se guarda con una corrección que conserva la versión anterior.
class _DialogoDeProximaDosis extends ConsumerStatefulWidget {
  const _DialogoDeProximaDosis({required this.aplicacion});

  final VacunaAplicada aplicacion;

  @override
  ConsumerState<_DialogoDeProximaDosis> createState() => _EstadoDelDialogo();
}

class _EstadoDelDialogo extends ConsumerState<_DialogoDeProximaDosis> {
  DateTime? _fecha;
  bool _guardando = false;
  String? _error;

  Future<void> _elegir() async {
    final a = widget.aplicacion;
    final primera = _soloFecha(a.fechaAplicacion).add(const Duration(days: 1));
    final inicial = _fecha ?? a.proximaDosisCalculada;
    final elegida = await showDatePicker(
      context: context,
      initialDate: inicial.isAfter(primera) ? inicial : primera,
      firstDate: primera,
      lastDate: DateTime(a.fechaAplicacion.year + 10, 12, 31),
    );
    if (elegida != null && mounted) setState(() => _fecha = elegida);
  }

  Future<void> _guardarAjuste() async {
    final fecha = _fecha;
    if (fecha == null) return;
    final a = widget.aplicacion;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await ref
          .read(repositorioDeAplicacionesProvider)
          .corregir(
            a.id,
            mascotaId: a.mascotaId,
            vacunaId: a.vacunaId,
            versionBase: a.version,
            fechaAplicacion: a.fechaAplicacion,
            lote: a.lote,
            observaciones: a.observaciones,
            proximaDosis: fecha,
          );
      if (mounted) Navigator.of(context).pop();
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = textoDeErrorDeVacuna(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Vacuna aplicada'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Próxima dosis calculada: '
          '${fechaCorta(widget.aplicacion.proximaDosisCalculada)}',
        ),
        if (_fecha != null) Text('Ajustada a: ${fechaCorta(_fecha!)}'),
        TextButton.icon(
          onPressed: _guardando ? null : _elegir,
          icon: const Icon(Icons.calendar_month_outlined),
          label: Text(_fecha == null ? 'Ajustar la fecha' : 'Cambiar la fecha'),
        ),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: _guardando ? null : () => Navigator.of(context).pop(),
        child: const Text('Dejar la calculada'),
      ),
      FilledButton(
        onPressed: _fecha == null || _guardando ? null : _guardarAjuste,
        child: Text(_guardando ? 'Guardando…' : 'Guardar ajuste'),
      ),
    ],
  );
}
