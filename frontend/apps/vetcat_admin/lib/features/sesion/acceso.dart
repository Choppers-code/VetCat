import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../sesion/controlador_de_sesion.dart';
import '../../sesion/credencial.dart';

/// Claves de los campos, para las pruebas de widget.
const claveCorreo = Key('acceso-correo');
const claveContrasena = Key('acceso-contrasena');
const claveEntrar = Key('acceso-entrar');
const claveError = Key('acceso-error');

/// Única pantalla de credenciales: formulario propio de VetCat contra la API
/// (IDA-001, ADR-0013). No abre la página de Keycloak.
class PantallaDeAcceso extends ConsumerStatefulWidget {
  const PantallaDeAcceso({super.key});

  @override
  ConsumerState<PantallaDeAcceso> createState() => _PantallaDeAccesoState();
}

class _PantallaDeAccesoState extends ConsumerState<PantallaDeAcceso> {
  final _formulario = GlobalKey<FormState>();
  final _correo = TextEditingController();
  final _contrasena = TextEditingController();

  @override
  void dispose() {
    _correo.dispose();
    _contrasena.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (!(_formulario.currentState?.validate() ?? false)) return;
    await ref
        .read(sesionProvider.notifier)
        .iniciar(_correo.text, _contrasena.text);
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(sesionProvider);
    final cargando = estado is SesionCargando;
    final fallo = estado is SinSesion && estado.fallo;
    return Scaffold(
      body: VetcatFondoDeOndas(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(VetcatEspaciado.l),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(VetcatEspaciado.xl),
                  child: Form(
                    key: _formulario,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const VetcatLogo(ancho: 72),
                        const SizedBox(height: VetcatEspaciado.m),
                        Text(
                          '$nombreProducto Admin',
                          style: Theme.of(context).textTheme.headlineMedium,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: VetcatEspaciado.s),
                        Text(
                          'Consola de administración',
                          style: Theme.of(context).textTheme.bodyMedium,
                          textAlign: TextAlign.center,
                        ),
                        if (fallo) ...[
                          const SizedBox(height: VetcatEspaciado.m),
                          Text(
                            mensajeDeAccesoFallido,
                            key: claveError,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ],
                        const SizedBox(height: VetcatEspaciado.l),
                        TextFormField(
                          key: claveCorreo,
                          controller: _correo,
                          enabled: !cargando,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.username],
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Correo',
                          ),
                          validator: (valor) =>
                              valor == null || valor.trim().isEmpty
                              ? 'Escribe tu correo'
                              : null,
                        ),
                        const SizedBox(height: VetcatEspaciado.s),
                        TextFormField(
                          key: claveContrasena,
                          controller: _contrasena,
                          enabled: !cargando,
                          obscureText: true,
                          autofillHints: const [AutofillHints.password],
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) {
                            if (!cargando) _entrar();
                          },
                          decoration: const InputDecoration(
                            labelText: 'Contraseña',
                          ),
                          validator: (valor) => valor == null || valor.isEmpty
                              ? 'Escribe tu contraseña'
                              : null,
                        ),
                        const SizedBox(height: VetcatEspaciado.l),
                        FilledButton(
                          key: claveEntrar,
                          onPressed: cargando ? null : _entrar,
                          child: cargando
                              ? const SizedBox(
                                  width: VetcatEspaciado.l,
                                  height: VetcatEspaciado.l,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Entrar'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
