import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_configuracion.dart';
import '../../datos/proveedores.dart';
import 'logo_de_clinica.dart';

/// Correo con forma mínima: algo, «@», algo, punto, algo. El backend lo
/// valida de nuevo.
final _correo = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String? _opcional(String texto) {
  final limpio = texto.trim();
  return limpio.isEmpty ? null : limpio;
}

String? Function(String?) _maximo(int largo) =>
    (texto) => (texto ?? '').trim().length > largo
    ? 'Máximo $largo caracteres.'
    : null;

/// Configuración de la clínica activa: datos generales (CON-001) y logo de los
/// documentos (CON-010). Solo la ve `clinica_admin`: la guarda del router y el
/// backend lo deciden. Cada sección carga y falla por su cuenta.
class PantallaDeConfiguracion extends ConsumerWidget {
  const PantallaDeConfiguracion({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      children: [
        Text('Configuración', style: tema.headlineMedium),
        const SizedBox(height: VetcatEspaciado.m),
        Semantics(
          header: true,
          child: Text('Datos generales', style: tema.titleMedium),
        ),
        const SizedBox(height: VetcatEspaciado.s),
        ref
            .watch(datosDeClinicaProvider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => VetcatMensaje(
                mensajeDeError(error),
                alReintentar: () => ref.invalidate(datosDeClinicaProvider),
              ),
              data: (datos) => _FormularioDeDatos(datos),
            ),
        const SizedBox(height: VetcatEspaciado.l),
        Semantics(
          header: true,
          child: Text('Logo en los documentos', style: tema.titleMedium),
        ),
        const SizedBox(height: VetcatEspaciado.s),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: const SeccionDeLogo(),
        ),
      ],
    );
  }
}

class _FormularioDeDatos extends ConsumerStatefulWidget {
  const _FormularioDeDatos(this.datos);

  final DatosDeClinica datos;

  @override
  ConsumerState<_FormularioDeDatos> createState() => _EstadoDelFormulario();
}

class _EstadoDelFormulario extends ConsumerState<_FormularioDeDatos> {
  final _clave = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.datos.nombre);
  late final _direccion = TextEditingController(text: widget.datos.direccion);
  late final _telefono = TextEditingController(text: widget.datos.telefono);
  late final _correoDeContacto = TextEditingController(
    text: widget.datos.correo,
  );
  late final _horario = TextEditingController(
    text: widget.datos.horarioAtencion,
  );
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _nombre.dispose();
    _direccion.dispose();
    _telefono.dispose();
    _correoDeContacto.dispose();
    _horario.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!(_clave.currentState?.validate() ?? false)) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final mensajero = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(repositorioDeConfiguracionProvider)
          .guardarDatos(
            DatosDeClinicaRequest(
              nombre: _nombre.text.trim(),
              direccion: _opcional(_direccion.text),
              telefono: _opcional(_telefono.text),
              correo: _opcional(_correoDeContacto.text),
              horarioAtencion: _opcional(_horario.text),
            ),
          );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = mensajeDeError(error);
      });
      return;
    }
    if (!mounted) return;
    setState(() => _guardando = false);
    mensajero.showSnackBar(
      const SnackBar(content: Text('Datos de la clínica guardados')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _clave,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _nombre,
                  enabled: !_guardando,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                  validator: (texto) => (texto ?? '').trim().isEmpty
                      ? 'Escribe el nombre de la clínica.'
                      : _maximo(100)(texto),
                ),
                const SizedBox(height: VetcatEspaciado.s),
                TextFormField(
                  controller: _direccion,
                  enabled: !_guardando,
                  decoration: const InputDecoration(
                    labelText: 'Dirección (opcional)',
                  ),
                  validator: _maximo(300),
                ),
                const SizedBox(height: VetcatEspaciado.s),
                TextFormField(
                  controller: _telefono,
                  enabled: !_guardando,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Teléfono (opcional)',
                  ),
                  validator: _maximo(30),
                ),
                const SizedBox(height: VetcatEspaciado.s),
                TextFormField(
                  controller: _correoDeContacto,
                  enabled: !_guardando,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Correo (opcional)',
                  ),
                  validator: (texto) {
                    final limpio = (texto ?? '').trim();
                    if (limpio.isEmpty) return null;
                    if (!_correo.hasMatch(limpio)) {
                      return 'Escribe un correo válido.';
                    }
                    return _maximo(200)(limpio);
                  },
                ),
                const SizedBox(height: VetcatEspaciado.s),
                TextFormField(
                  controller: _horario,
                  enabled: !_guardando,
                  decoration: const InputDecoration(
                    labelText: 'Horario de atención (opcional)',
                    hintText: 'Lunes a viernes de 9:00 a 18:00',
                  ),
                  validator: _maximo(200),
                ),
                const SizedBox(height: VetcatEspaciado.m),
                InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Zona horaria',
                    helperText: 'La cambia la plataforma.',
                  ),
                  child: Text(widget.datos.zonaHoraria),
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
                const SizedBox(height: VetcatEspaciado.m),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton(
                    onPressed: _guardando ? null : _guardar,
                    child: Text(_guardando ? 'Guardando…' : 'Guardar'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
