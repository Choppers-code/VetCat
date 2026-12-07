import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../agenda/repositorio_de_solicitudes.dart';
import 'repositorio_de_vacunas.dart';

/// Abre el formulario: sin [vacuna] crea una; con ella, la edita.
Future<bool?> abrirFormularioDeVacuna(
  BuildContext context, {
  VacunaDelCatalogo? vacuna,
}) => Navigator.of(context).push<bool>(
  MaterialPageRoute(builder: (_) => FormularioDeVacuna(vacuna: vacuna)),
);

/// Alta y edición de una vacuna del catálogo (VAC-001). Nombre, especie e
/// intervalo son obligatorios y el intervalo es mayor que cero; el backend
/// vuelve a validar. Editar el intervalo no recalcula las próximas dosis ya
/// registradas.
class FormularioDeVacuna extends ConsumerStatefulWidget {
  const FormularioDeVacuna({this.vacuna, super.key});

  final VacunaDelCatalogo? vacuna;

  @override
  ConsumerState<FormularioDeVacuna> createState() => _Estado();
}

class _Estado extends ConsumerState<FormularioDeVacuna> {
  late final _nombre = TextEditingController(text: widget.vacuna?.nombre);
  late final _intervalo = TextEditingController(
    text: widget.vacuna?.intervaloDias?.toString(),
  );
  late Especie? _especie = widget.vacuna?.especie;
  late bool _activa = widget.vacuna?.activo ?? true;
  bool _guardando = false;
  String? _error;

  bool get _edita => widget.vacuna != null;

  @override
  void dispose() {
    _nombre.dispose();
    _intervalo.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final nombre = _nombre.text.trim();
    final intervalo = int.tryParse(_intervalo.text.trim());
    final especie = _especie;
    if (nombre.isEmpty || especie == null) {
      setState(() => _error = 'Escribe el nombre y elige la especie.');
      return;
    }
    if (intervalo == null || intervalo < 1) {
      setState(() => _error = 'El intervalo debe ser de al menos 1 día.');
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    final repositorio = ref.read(repositorioDeVacunasProvider);
    final contenedor = ProviderScope.containerOf(context, listen: false);
    try {
      final vacuna = widget.vacuna;
      final id = vacuna?.id;
      if (vacuna == null || id == null) {
        await repositorio.crear(
          nombre: nombre,
          especie: especie,
          intervaloDias: intervalo,
        );
      } else {
        await repositorio.editar(
          id,
          nombre: nombre,
          especie: especie,
          intervaloDias: intervalo,
          activo: _activa,
        );
      }
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = textoDeSolicitud(e);
      });
      return;
    }
    contenedor.invalidate(catalogoDeVacunasProvider);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_edita ? 'Editar vacuna' : 'Nueva vacuna')),
    body: ListView(
      padding: const EdgeInsets.all(VetcatEspaciado.m),
      children: [
        TextField(
          controller: _nombre,
          maxLength: 100,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Nombre'),
        ),
        const SizedBox(height: VetcatEspaciado.s),
        DropdownButtonFormField<Especie>(
          initialValue: _especie,
          decoration: const InputDecoration(labelText: 'Especie'),
          items: [
            for (final e in Especie.values)
              DropdownMenuItem(value: e, child: Text(e.etiqueta)),
          ],
          onChanged: (e) => setState(() => _especie = e),
        ),
        const SizedBox(height: VetcatEspaciado.m),
        TextField(
          controller: _intervalo,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Intervalo entre dosis (días)',
          ),
        ),
        if (_edita) ...[
          const SizedBox(height: VetcatEspaciado.s),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Activa'),
            subtitle: const Text(
              'Una vacuna desactivada deja de ofrecerse; sus aplicaciones '
              'se conservan.',
            ),
            value: _activa,
            onChanged: (v) => setState(() => _activa = v),
          ),
          const Text(
            'Cambiar el intervalo no recalcula las próximas dosis ya '
            'registradas.',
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
