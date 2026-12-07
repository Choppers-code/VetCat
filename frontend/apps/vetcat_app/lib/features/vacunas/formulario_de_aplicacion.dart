import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../agenda/repositorio_de_agenda.dart';
import '../agenda/repositorio_de_solicitudes.dart';
import 'cartilla_de_vacunas.dart';
import 'repositorio_de_aplicaciones.dart';
import 'repositorio_de_vacunas.dart';

/// Abre el formulario: sin [original] aplica una vacuna; con ella, la
/// corrige. [nombre] es el de la vacuna de [original], si el catálogo lo da.
Future<bool?> abrirFormularioDeAplicacion(
  BuildContext context, {
  required MascotaResponse mascota,
  VacunaAplicada? original,
  String? nombre,
}) => Navigator.of(context).push<bool>(
  MaterialPageRoute(
    builder: (_) => FormularioDeAplicacion(
      mascota: mascota,
      original: original,
      nombre: nombre,
    ),
  ),
);

/// Aplicar una vacuna (VAC-002) o corregir una aplicación con una versión
/// nueva. La próxima dosis la calcula el backend con el intervalo de la
/// vacuna (VAC-003); se puede ajustar a mano (VAC-004).
class FormularioDeAplicacion extends ConsumerStatefulWidget {
  const FormularioDeAplicacion({
    required this.mascota,
    this.original,
    this.nombre,
    super.key,
  });

  final MascotaResponse mascota;
  final VacunaAplicada? original;
  final String? nombre;

  @override
  ConsumerState<FormularioDeAplicacion> createState() => _Estado();
}

class _Estado extends ConsumerState<FormularioDeAplicacion> {
  late final DateTime _hoy = () {
    final a = ref.read(ahoraProvider);
    return DateTime(a.year, a.month, a.day);
  }();
  late final _lote = TextEditingController(text: widget.original?.lote);
  late final _observaciones = TextEditingController(
    text: widget.original?.observaciones,
  );
  late DateTime _fecha = widget.original?.fechaAplicacion ?? _hoy;
  late bool _ajusta = widget.original?.proximaDosisAjustada ?? false;
  // Solo un ajuste ya guardado; no depende de `_ajusta`, que cambia antes de
  // que este campo se lea por primera vez.
  late DateTime? _ajuste = widget.original?.proximaDosisAjustada ?? false
      ? widget.original!.proximaDosis
      : null;
  VacunaDelCatalogo? _vacuna;
  bool _guardando = false;
  String? _error;

  VacunaAplicada? get _original => widget.original;

  /// El de la vacuna elegida o, al corregir, el que tenía al aplicarse.
  int? get _intervalo => _original?.intervaloDias ?? _vacuna?.intervaloDias;

  @override
  void dispose() {
    _lote.dispose();
    _observaciones.dispose();
    super.dispose();
  }

  String? _texto(TextEditingController c) {
    final t = c.text.trim();
    return t.isEmpty ? null : t;
  }

  Future<DateTime?> _elegir(DateTime inicial, DateTime desde, DateTime hasta) =>
      showDatePicker(
        context: context,
        initialDate: inicial,
        firstDate: desde,
        lastDate: hasta,
      );

  Future<void> _guardar() async {
    final vacuna = _vacuna;
    if (_original == null && vacuna?.id == null) {
      setState(() => _error = 'Elige la vacuna.');
      return;
    }
    final ajuste = _ajusta ? _ajuste : null;
    if (_ajusta && (ajuste == null || !ajuste.isAfter(_fecha))) {
      setState(
        () => _error =
            'La próxima dosis ajustada debe ser posterior a la aplicación.',
      );
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    final repositorio = ref.read(repositorioDeAplicacionesProvider);
    final contenedor = ProviderScope.containerOf(context, listen: false);
    final avisos = ScaffoldMessenger.of(context);
    final VacunaAplicada guardada;
    try {
      final original = _original;
      guardada = original == null
          ? await repositorio.aplicar(
              mascotaId: widget.mascota.id,
              vacunaId: vacuna!.id!,
              fechaAplicacion: _fecha,
              lote: _texto(_lote),
              observaciones: _texto(_observaciones),
              proximaDosis: ajuste,
            )
          : await repositorio.corregir(
              original,
              fechaAplicacion: _fecha,
              lote: _texto(_lote),
              observaciones: _texto(_observaciones),
              proximaDosis: ajuste,
            );
    } on Object catch (e) {
      if (!mounted) return;
      // Con un 409 la cartilla ya cambió: se recarga y lo escrito se queda.
      if (e is ErrorDeApi && e.tipo == TipoDeError.conflicto) {
        contenedor.invalidate(cartillaProvider(widget.mascota.id));
      }
      setState(() {
        _guardando = false;
        _error = textoDeSolicitud(e);
      });
      return;
    }
    contenedor.invalidate(cartillaProvider(widget.mascota.id));
    avisos.showSnackBar(
      SnackBar(
        content: Text(
          'Guardada. Próxima dosis: ${fechaCorta(guardada.proximaDosis)}',
        ),
      ),
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final corrige = _original != null;
    final intervalo = _intervalo;
    return Scaffold(
      appBar: AppBar(
        title: Text(corrige ? 'Corregir aplicación' : 'Aplicar vacuna'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(VetcatEspaciado.m),
        children: [
          Text(
            widget.mascota.nombre,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: VetcatEspaciado.s),
          if (corrige)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Vacuna'),
              subtitle: Text(widget.nombre ?? 'Vacuna sin nombre disponible'),
            )
          else
            _EleccionDeVacuna(
              especie: widget.mascota.especie,
              elegida: _vacuna,
              alElegir: (v) => setState(() => _vacuna = v),
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event),
            title: const Text('Fecha de aplicación'),
            subtitle: Text(fechaCorta(_fecha)),
            onTap: () async {
              final f = await _elegir(_fecha, DateTime(2000), _hoy);
              if (f != null) setState(() => _fecha = f);
            },
          ),
          TextField(
            controller: _lote,
            maxLength: 100,
            decoration: const InputDecoration(labelText: 'Lote (opcional)'),
          ),
          TextField(
            controller: _observaciones,
            maxLines: 3,
            minLines: 1,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Observaciones (opcional)',
            ),
          ),
          const SizedBox(height: VetcatEspaciado.s),
          if (intervalo != null)
            Text(
              'Próxima dosis calculada: '
              '${fechaCorta(_fecha.add(Duration(days: intervalo)))}',
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Ajustar la próxima dosis'),
            value: _ajusta,
            onChanged: (v) => setState(() => _ajusta = v),
          ),
          if (_ajusta)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.edit_calendar),
              title: const Text('Próxima dosis'),
              subtitle: Text(
                _ajuste == null ? 'Elige la fecha' : fechaCorta(_ajuste!),
              ),
              onTap: () async {
                final desde = _fecha.add(const Duration(days: 1));
                final inicial = _ajuste != null && _ajuste!.isAfter(_fecha)
                    ? _ajuste!
                    : desde;
                final f = await _elegir(
                  inicial,
                  desde,
                  DateTime(_fecha.year + 10, _fecha.month, _fecha.day),
                );
                if (f != null) setState(() => _ajuste = f);
              },
            ),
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

/// Las vacunas activas del catálogo para la especie de la mascota: el backend
/// rechaza las de otra especie.
class _EleccionDeVacuna extends ConsumerWidget {
  const _EleccionDeVacuna({
    required this.especie,
    required this.elegida,
    required this.alElegir,
  });

  final Especie especie;
  final VacunaDelCatalogo? elegida;
  final ValueChanged<VacunaDelCatalogo?> alElegir;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(catalogoDeVacunasProvider)
      .when(
        loading: () => const Padding(
          padding: EdgeInsets.all(VetcatEspaciado.m),
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (e, _) => VetcatMensaje(
          textoDeSolicitud(e),
          alReintentar: () => ref.invalidate(catalogoDeVacunasProvider),
        ),
        data: (catalogo) {
          final opciones = [
            for (final v in catalogo)
              if (v.especie == especie && v.id != null) v,
          ];
          if (opciones.isEmpty) {
            return Text(
              'No hay vacunas para ${especie.etiqueta.toLowerCase()} en el '
              'catálogo.',
            );
          }
          return DropdownButtonFormField<VacunaDelCatalogo>(
            initialValue: elegida,
            decoration: const InputDecoration(labelText: 'Vacuna'),
            items: [
              for (final v in opciones)
                DropdownMenuItem(value: v, child: Text(v.nombre)),
            ],
            onChanged: alElegir,
          );
        },
      );
}
