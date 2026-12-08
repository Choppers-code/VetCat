import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../agenda/repositorio_de_agenda.dart';
import '../mascotas/repositorio_de_mascotas.dart';
import 'estado_de_propietarios.dart';
import 'formulario_de_propietario.dart';

String _fecha(DateTime f) =>
    '${f.day.toString().padLeft(2, '0')}/'
    '${f.month.toString().padLeft(2, '0')}/${f.year}';

/// Peso en kg con punto o coma; `null` si no es un número del contrato
/// (mayor que 0 y hasta 9999.99).
num? leerPeso(String texto) {
  final peso = num.tryParse(texto.trim().replaceAll(',', '.'));
  return peso == null || peso <= 0 || peso > 9999.99 ? null : peso;
}

/// Alta de una mascota de [propietario] (PRO-005) o edición de [original]
/// (PRO-006). El backend vuelve a validar la fecha, el peso y la especie, y en
/// el alta que el propietario sea de la clínica y esté activo. La edición no
/// ofrece cambiar el propietario (PRO-008).
class FormularioDeMascota extends ConsumerStatefulWidget {
  const FormularioDeMascota({
    required PropietarioResponse this.propietario,
    super.key,
  }) : original = null;

  /// Edición: se abre con los datos actuales y al guardar vuelve a la ficha.
  const FormularioDeMascota.editar({
    required MascotaResponse this.original,
    super.key,
  }) : propietario = null;

  final PropietarioResponse? propietario;
  final MascotaResponse? original;

  @override
  ConsumerState<FormularioDeMascota> createState() => _Estado();
}

class _Estado extends ConsumerState<FormularioDeMascota> {
  final _clave = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _raza = TextEditingController();
  final _peso = TextEditingController();
  final _notas = TextEditingController();
  Especie? _especie;
  Sexo? _sexo;
  DateTime? _nacimiento;
  bool _guardando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final m = widget.original;
    if (m == null) return;
    _nombre.text = m.nombre;
    _raza.text = m.raza ?? '';
    _peso.text = m.pesoKg?.toString() ?? '';
    _notas.text = m.notas ?? '';
    _especie = m.especie;
    _sexo = m.sexo;
    _nacimiento = m.fechaNacimiento;
  }

  @override
  void dispose() {
    for (final c in [_nombre, _raza, _peso, _notas]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _vacioA(String texto) => texto.trim().isEmpty ? null : texto.trim();

  Future<void> _elegirNacimiento() async {
    final ahora = ref.read(ahoraProvider);
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    final elegida = await showDatePicker(
      context: context,
      initialDate: _nacimiento ?? hoy,
      firstDate: DateTime(hoy.year - 40),
      lastDate: hoy, // no puede ser futura
    );
    if (elegida == null || !mounted) return;
    setState(() => _nacimiento = elegida);
  }

  Future<void> _guardar() async {
    if (!_clave.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final nombre = _nombre.text.trim();
    final raza = _vacioA(_raza.text);
    final peso = _vacioA(_peso.text) == null ? null : leerPeso(_peso.text);
    final notas = _vacioA(_notas.text);
    final repositorio = ref.read(repositorioDeMascotasProvider);
    try {
      final original = widget.original;
      final MascotaResponse guardada;
      if (original == null) {
        guardada = await repositorio.registrar(
          MascotaRequest(
            propietarioId: widget.propietario!.id,
            nombre: nombre,
            especie: _especie!,
            raza: raza,
            sexo: _sexo,
            fechaNacimiento: _nacimiento,
            pesoKg: peso,
            notas: notas,
          ),
        );
      } else {
        guardada = await repositorio.editar(
          original.id,
          MascotaActualizacionRequest(
            nombre: nombre,
            especie: _especie!,
            raza: raza,
            sexo: _sexo,
            fechaNacimiento: _nacimiento,
            pesoKg: peso,
            notas: notas,
          ),
        );
      }
      if (!mounted) return;
      final propietarioId = guardada.propietarioId;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${guardada.nombre} ${original == null ? 'registrada' : 'guardada'}',
          ),
        ),
      );
      ref
        ..invalidate(fichaProvider(propietarioId))
        ..invalidate(resultadosProvider);
      if (original == null) {
        ref.read(pasoProvider.notifier).ir(PasoFicha(propietarioId));
      } else {
        ref.invalidate(mascotaProvider(original.id));
        Navigator.of(context).pop();
      }
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = textoDelFormulario(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final nacimiento = _nacimiento;
    final propietario = widget.propietario;
    return Scaffold(
      appBar: propietario == null
          ? AppBar(title: const Text('Editar mascota'))
          : null,
      body: Form(
        key: _clave,
        child: ListView(
          padding: const EdgeInsets.all(VetcatEspaciado.m),
          children: [
            if (propietario != null) ...[
              Text(
                'Nueva mascota de ${propietario.nombre}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: VetcatEspaciado.m),
            ],
            TextFormField(
              controller: _nombre,
              decoration: const InputDecoration(labelText: 'Nombre'),
              maxLength: 100,
              validator: (v) => (v ?? '').trim().isEmpty ? 'Obligatorio' : null,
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
              validator: (e) => e == null ? 'Obligatorio' : null,
            ),
            const SizedBox(height: VetcatEspaciado.m),
            TextFormField(
              controller: _raza,
              decoration: const InputDecoration(labelText: 'Raza (opcional)'),
              maxLength: 100,
            ),
            const SizedBox(height: VetcatEspaciado.s),
            DropdownButtonFormField<Sexo>(
              initialValue: _sexo,
              decoration: const InputDecoration(labelText: 'Sexo (opcional)'),
              items: [
                for (final s in Sexo.values)
                  DropdownMenuItem(value: s, child: Text(s.etiqueta)),
              ],
              onChanged: (s) => setState(() => _sexo = s),
            ),
            const SizedBox(height: VetcatEspaciado.m),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.cake_outlined),
              title: const Text('Nacimiento (opcional)'),
              subtitle: Text(
                nacimiento == null ? 'Sin fecha' : _fecha(nacimiento),
              ),
              trailing: nacimiento == null
                  ? null
                  : IconButton(
                      tooltip: 'Quitar fecha',
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() => _nacimiento = null),
                    ),
              onTap: _elegirNacimiento,
            ),
            const SizedBox(height: VetcatEspaciado.s),
            TextFormField(
              controller: _peso,
              decoration: const InputDecoration(
                labelText: 'Peso en kg (opcional)',
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              validator: (v) => (v ?? '').trim().isEmpty || leerPeso(v!) != null
                  ? null
                  : 'Peso no válido',
            ),
            const SizedBox(height: VetcatEspaciado.m),
            TextFormField(
              controller: _notas,
              decoration: const InputDecoration(labelText: 'Notas (opcional)'),
              maxLines: 3,
              minLines: 1,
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
      ),
    );
  }
}
