import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/repositorio_de_mascotas.dart';

String _dosCifras(int n) => n.toString().padLeft(2, '0');

String _fecha(DateTime f) =>
    '${f.year}-${_dosCifras(f.month)}-${_dosCifras(f.day)}';

final _formatoDeFecha = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// Fecha AAAA-MM-DD, como en el resto de la consola; `null` si no existe
/// (p. ej. 2021-02-30, que `DateTime` correría al 2 de marzo).
DateTime? leerFecha(String texto) {
  final limpio = texto.trim();
  if (!_formatoDeFecha.hasMatch(limpio)) return null;
  final fecha = DateTime.tryParse(limpio);
  return fecha == null || _fecha(fecha) != limpio ? null : fecha;
}

final _formatoDePeso = RegExp(r'^\d{1,4}([.,]\d{1,2})?$');

/// Peso en kg con punto o coma; `null` si no cabe en el contrato (mayor que
/// 0, hasta 9999.99 y con dos decimales como mucho).
num? leerPeso(String texto) {
  final limpio = texto.trim();
  if (!_formatoDePeso.hasMatch(limpio)) return null;
  final peso = num.parse(limpio.replaceAll(',', '.'));
  return peso <= 0 ? null : peso;
}

/// Alta de una mascota de [propietario] (PRO-005) o edición de [original]
/// (PRO-006). Devuelve la mascota guardada. La edición no ofrece cambiar el
/// propietario (PRO-008); el backend valida de nuevo fecha, peso y especie.
class DialogoDeMascota extends ConsumerStatefulWidget {
  const DialogoDeMascota.alta({
    required PropietarioResponse this.propietario,
    super.key,
  }) : original = null;

  const DialogoDeMascota.editar({
    required MascotaResponse this.original,
    super.key,
  }) : propietario = null;

  final PropietarioResponse? propietario;
  final MascotaResponse? original;

  @override
  ConsumerState<DialogoDeMascota> createState() => _DialogoDeMascotaState();
}

class _DialogoDeMascotaState extends ConsumerState<DialogoDeMascota> {
  final _formulario = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.original?.nombre);
  late final _raza = TextEditingController(text: widget.original?.raza);
  late final _peso = TextEditingController(
    text: widget.original?.pesoKg?.toString(),
  );
  late final _notas = TextEditingController(text: widget.original?.notas);
  late final _nacimiento = TextEditingController(
    text: switch (widget.original?.fechaNacimiento) {
      final fecha? => _fecha(fecha),
      null => '',
    },
  );
  late Especie? _especie = widget.original?.especie;
  late Sexo? _sexo = widget.original?.sexo;
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    for (final control in [_nombre, _raza, _peso, _notas, _nacimiento]) {
      control.dispose();
    }
    super.dispose();
  }

  String? _opcional(TextEditingController control) {
    final texto = control.text.trim();
    return texto.isEmpty ? null : texto;
  }

  String? _validarNacimiento(String? valor) {
    final texto = (valor ?? '').trim();
    if (texto.isEmpty) return null;
    final fecha = leerFecha(texto);
    if (fecha == null) return 'Escribe la fecha como AAAA-MM-DD';
    final ahora = DateTime.now();
    return fecha.isAfter(DateTime(ahora.year, ahora.month, ahora.day))
        ? 'No puede ser futura'
        : null;
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final peso = _opcional(_peso);
    final nacimiento = _opcional(_nacimiento);
    final datos = MascotaRequest(
      nombre: _nombre.text.trim(),
      especie: _especie!,
      raza: _opcional(_raza),
      sexo: _sexo,
      fechaNacimiento: nacimiento == null ? null : leerFecha(nacimiento),
      pesoKg: peso == null ? null : leerPeso(peso),
      notas: _opcional(_notas),
    );
    final repositorio = ref.read(repositorioDeMascotasProvider);
    final original = widget.original;
    try {
      final guardada = original == null
          ? await repositorio.registrar(widget.propietario!.id, datos)
          : await repositorio.editar(original.id, datos);
      if (!mounted) return;
      Navigator.of(context).pop(guardada);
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
    final propietario = widget.propietario;
    return AlertDialog(
      title: Text(
        propietario == null
            ? 'Editar mascota'
            : 'Nueva mascota de ${propietario.nombre}',
      ),
      content: SizedBox(
        width: 480,
        child: Form(
          key: _formulario,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _nombre,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                  validator: (valor) {
                    final texto = (valor ?? '').trim();
                    if (texto.isEmpty) return 'Obligatorio';
                    return texto.length > 100 ? 'Máximo 100 caracteres' : null;
                  },
                ),
                separacion,
                DropdownButtonFormField<Especie>(
                  initialValue: _especie,
                  decoration: const InputDecoration(labelText: 'Especie'),
                  items: [
                    for (final especie in Especie.values)
                      DropdownMenuItem(
                        value: especie,
                        child: Text(especie.etiqueta),
                      ),
                  ],
                  onChanged: (especie) => setState(() => _especie = especie),
                  validator: (especie) =>
                      especie == null ? 'Obligatorio' : null,
                ),
                separacion,
                TextFormField(
                  controller: _raza,
                  decoration: const InputDecoration(
                    labelText: 'Raza (opcional)',
                  ),
                  validator: (valor) => (valor ?? '').trim().length > 100
                      ? 'Máximo 100 caracteres'
                      : null,
                ),
                separacion,
                DropdownButtonFormField<Sexo>(
                  initialValue: _sexo,
                  decoration: const InputDecoration(
                    labelText: 'Sexo (opcional)',
                  ),
                  items: [
                    for (final sexo in Sexo.values)
                      DropdownMenuItem(value: sexo, child: Text(sexo.etiqueta)),
                  ],
                  onChanged: (sexo) => setState(() => _sexo = sexo),
                ),
                separacion,
                TextFormField(
                  controller: _nacimiento,
                  decoration: const InputDecoration(
                    labelText: 'Nacimiento (opcional)',
                    hintText: 'AAAA-MM-DD',
                  ),
                  validator: _validarNacimiento,
                ),
                separacion,
                TextFormField(
                  controller: _peso,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Peso en kg (opcional)',
                  ),
                  validator: (valor) =>
                      (valor ?? '').trim().isEmpty || leerPeso(valor!) != null
                      ? null
                      : 'Peso no válido',
                ),
                separacion,
                TextFormField(
                  controller: _notas,
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Notas (opcional)',
                  ),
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
