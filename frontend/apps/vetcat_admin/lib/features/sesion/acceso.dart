import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../sesion/controlador_de_sesion.dart';

const mensajeDeAccesoFallido = 'No se pudo iniciar sesión. Inténtalo de nuevo.';

/// Única pantalla de credenciales: la contraseña se escribe en Keycloak
/// (IDA-001), no aquí.
class PantallaDeAcceso extends ConsumerWidget {
  const PantallaDeAcceso({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: VetcatEspaciado.l),
                      FilledButton(
                        onPressed: cargando
                            ? null
                            : () => ref.read(sesionProvider.notifier).iniciar(),
                        child: cargando
                            ? const SizedBox(
                                width: VetcatEspaciado.l,
                                height: VetcatEspaciado.l,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Entrar con Keycloak'),
                      ),
                    ],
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
