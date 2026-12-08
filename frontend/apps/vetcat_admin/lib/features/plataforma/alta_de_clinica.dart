import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_plataforma.dart';
import '../../datos/proveedores.dart';

final _correo = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Zona con la que arranca el formulario; la plataforma puede escribir
/// cualquier zona IANA y el backend la valida.
const zonaInicialDeClinica = 'America/Mexico_City';

/// Lo que devuelve el diálogo al crear: la clínica y a quién se avisó.
typedef AltaRealizada = ({ClinicaCreada clinica, String administrador});

/// Alta de una clínica con su primer administrador (CLI-001, CLI-002). El
/// backend crea el esquema, aplica el plan y registra al administrador en
/// Keycloak, que le manda el correo para fijar su contraseña.
class DialogoDeAltaDeClinica extends ConsumerStatefulWidget {
  const DialogoDeAltaDeClinica({required this.planes, super.key});

  final List<PlanDePlataforma> planes;

  @override
  ConsumerState<DialogoDeAltaDeClinica> createState() =>
      _DialogoDeAltaDeClinicaState();
}

class _DialogoDeAltaDeClinicaState
    extends ConsumerState<DialogoDeAltaDeClinica> {
  final _formulario = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _correoContacto = TextEditingController();
  final _telefono = TextEditingController();
  final _zona = TextEditingController(text: zonaInicialDeClinica);
  final _administrador = TextEditingController();
  final _correoAdministrador = TextEditingController();
  int? _planId;
  bool _guardando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final activos = widget.planes.where((plan) => plan.activo);
    _planId = (activos.firstOrNull ?? widget.planes.firstOrNull)?.id;
  }

  @override
  void dispose() {
    for (final control in [
      _nombre,
      _correoContacto,
      _telefono,
      _zona,
      _administrador,
      _correoAdministrador,
    ]) {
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

  String? _validarCorreo(String? valor, {required bool requerido}) {
    final texto = (valor ?? '').trim();
    if (texto.isEmpty) return requerido ? 'Obligatorio' : null;
    if (texto.length > 200 || !_correo.hasMatch(texto)) {
      return 'Correo no válido';
    }
    return null;
  }

  Future<void> _crear() async {
    final planId = _planId;
    if (!_formulario.currentState!.validate() || planId == null) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final administrador = _administrador.text.trim();
    String? opcional(TextEditingController control) {
      final texto = control.text.trim();
      return texto.isEmpty ? null : texto;
    }

    try {
      final clinica = await ref
          .read(repositorioDePlataformaProvider)
          .darDeAlta(
            AltaClinicaRequest(
              nombre: _nombre.text.trim(),
              correoContacto: opcional(_correoContacto),
              telefonoContacto: opcional(_telefono),
              zonaHoraria: _zona.text.trim(),
              nombreAdministrador: administrador,
              correoAdministrador: _correoAdministrador.text.trim(),
              planId: planId,
            ),
          );
      if (!mounted) return;
      Navigator.of(context)
          .pop<AltaRealizada>((clinica: clinica, administrador: administrador));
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
      title: const Text('Nueva clínica'),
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
                  validator: (valor) => _validarCorreo(valor, requerido: false),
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
                separacion,
                if (widget.planes.isEmpty)
                  const Text('Primero crea un plan en el catálogo.')
                else
                  DropdownButtonFormField<int>(
                    initialValue: _planId,
                    decoration: const InputDecoration(labelText: 'Plan'),
                    items: [
                      for (final plan in widget.planes)
                        DropdownMenuItem(
                          value: plan.id,
                          child: Text(
                            '${plan.nombre}'
                            '${plan.activo ? '' : ' (inactivo)'}',
                          ),
                        ),
                    ],
                    onChanged: (valor) => setState(() => _planId = valor),
                  ),
                const SizedBox(height: VetcatEspaciado.l),
                Text(
                  'Administrador de la clínica',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                separacion,
                TextFormField(
                  controller: _administrador,
                  decoration: const InputDecoration(
                    labelText: 'Nombre del administrador',
                  ),
                  validator: _obligatorio(120),
                ),
                separacion,
                TextFormField(
                  controller: _correoAdministrador,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Correo del administrador',
                    helperText: 'Le llega el correo para fijar su contraseña',
                  ),
                  validator: (valor) => _validarCorreo(valor, requerido: true),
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
            onPressed: _guardando || _planId == null ? null : _crear,
            child: Text(_guardando ? 'Creando…' : 'Crear'),
          ),
        ),
      ],
    );
  }
}
