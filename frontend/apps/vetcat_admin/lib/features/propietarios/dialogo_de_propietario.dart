import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/repositorio_de_propietarios.dart';

final _correo = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Alta y edición de un propietario (PRO-001, PRO-009). Devuelve la ficha
/// guardada. La dirección solo se ofrece si el plan incluye visitas a
/// domicilio; el backend la rechaza igual si se fuerza.
class DialogoDePropietario extends ConsumerStatefulWidget {
  const DialogoDePropietario({
    required this.conDireccion,
    this.propietario,
    super.key,
  });

  /// `null` en el alta.
  final PropietarioResponse? propietario;
  final bool conDireccion;

  @override
  ConsumerState<DialogoDePropietario> createState() =>
      _DialogoDePropietarioState();
}

class _DialogoDePropietarioState extends ConsumerState<DialogoDePropietario> {
  final _formulario = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.propietario?.nombre);
  late final _telefono = TextEditingController(
    text: widget.propietario?.telefono,
  );
  late final _correoControl = TextEditingController(
    text: widget.propietario?.correo,
  );
  late final _direccion = TextEditingController(
    text: widget.propietario?.direccion,
  );
  bool _guardando = false;
  String? _error;

  bool get _alta => widget.propietario == null;

  @override
  void dispose() {
    for (final control in [_nombre, _telefono, _correoControl, _direccion]) {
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

  String? _validarTelefono(String? valor) {
    final error = _obligatorio(30)(valor);
    if (error != null) return error;
    return RegExp('[0-9]').hasMatch(valor!)
        ? null
        : 'Escribe al menos un número';
  }

  String? _validarCorreo(String? valor) {
    final texto = (valor ?? '').trim();
    if (texto.isEmpty) return null;
    return texto.length > 254 || !_correo.hasMatch(texto)
        ? 'Correo no válido'
        : null;
  }

  String? _opcional(TextEditingController control) {
    final texto = control.text.trim();
    return texto.isEmpty ? null : texto;
  }

  Future<void> _guardar({bool confirmarDuplicado = false}) async {
    if (!_formulario.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final datos = PropietarioRequest(
      nombre: _nombre.text.trim(),
      telefono: _telefono.text.trim(),
      correo: _opcional(_correoControl),
      direccion: !widget.conDireccion
          ? null
          : widget.propietario == null
          ? _opcional(_direccion)
          : _direccion.text.trim(),
      confirmarDuplicado: confirmarDuplicado,
    );
    final repositorio = ref.read(repositorioDePropietariosProvider);
    final original = widget.propietario;
    try {
      final guardado = original == null
          ? await repositorio.registrar(datos)
          : await repositorio.editar(original.id, datos);
      if (!mounted) return;
      Navigator.of(context).pop(guardado);
    } on Object catch (error) {
      if (!mounted) return;
      // El único 409 de alta y edición es el teléfono repetido: se pregunta
      // una vez y, si se acepta, se guarda confirmando el duplicado.
      if (error is ErrorDeApi &&
          error.tipo == TipoDeError.conflicto &&
          !confirmarDuplicado) {
        setState(() => _guardando = false);
        if (await _confirmarDuplicado(error.mensaje) && mounted) {
          await _guardar(confirmarDuplicado: true);
        }
        return;
      }
      setState(() {
        _guardando = false;
        _error = mensajeDeError(error);
      });
    }
  }

  Future<bool> _confirmarDuplicado(String mensaje) async {
    final acepta = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: const Text('Teléfono repetido'),
        content: Text(mensaje),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contexto, false),
            child: const Text('Revisar'),
          ),
          SizedBox(
            width: 220,
            child: FilledButton(
              onPressed: () => Navigator.pop(contexto, true),
              child: Text(
                _alta ? 'Registrar de todos modos' : 'Guardar de todos modos',
              ),
            ),
          ),
        ],
      ),
    );
    return acepta ?? false;
  }

  @override
  Widget build(BuildContext context) {
    const separacion = SizedBox(height: VetcatEspaciado.m);
    return AlertDialog(
      title: Text(_alta ? 'Nuevo propietario' : 'Editar propietario'),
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
                  validator: _obligatorio(150),
                ),
                separacion,
                TextFormField(
                  controller: _telefono,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Teléfono'),
                  validator: _validarTelefono,
                ),
                separacion,
                TextFormField(
                  controller: _correoControl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Correo (opcional)',
                  ),
                  validator: _validarCorreo,
                ),
                if (widget.conDireccion) ...[
                  separacion,
                  TextFormField(
                    controller: _direccion,
                    decoration: const InputDecoration(
                      labelText: 'Dirección (opcional)',
                      helperText: 'Para las visitas a domicilio',
                    ),
                    validator: (valor) => (valor ?? '').trim().length > 300
                        ? 'Máximo 300 caracteres'
                        : null,
                  ),
                ],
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
