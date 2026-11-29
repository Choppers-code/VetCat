import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../features/sesion/raiz_de_clinica.dart';
import 'controlador_de_sesion.dart';

/// Mismo texto para cualquier fallo: no distingue si el correo existe.
const mensajeDeAccesoFallido =
    'No pudimos iniciar sesión. Revisa tus datos e inténtalo de nuevo.';

/// Elige la pantalla según la sesión. No apila rutas: al cerrar sesión no hay
/// pantalla anterior a la que volver con el botón «atrás».
class RaizDeSesion extends ConsumerWidget {
  const RaizDeSesion({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(sesionProvider)) {
      Cargando() => const PantallaDeCarga(),
      SinSesion(:final fallo) => PantallaDeAcceso(fallo: fallo),
      ConSesion() => const RaizDeClinica(),
    };
  }
}

class PantallaDeCarga extends StatelessWidget {
  const PantallaDeCarga({super.key});

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

/// Bienvenida: marca e ilustraciones arriba y, siempre a la vista, el botón.
/// La contraseña se escribe en la página de Keycloak, nunca aquí (IDA-001).
class PantallaDeAcceso extends ConsumerWidget {
  const PantallaDeAcceso({required this.fallo, super.key});

  final bool fallo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    return Scaffold(
      body: VetcatFondoDeOndas(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(VetcatEspaciado.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Expanded(child: _Presentacion()),
                if (fallo) ...[
                  Text(
                    mensajeDeAccesoFallido,
                    style: TextStyle(color: tema.colorScheme.error),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: VetcatEspaciado.m),
                ],
                FilledButton.icon(
                  onPressed: () => ref.read(sesionProvider.notifier).iniciar(),
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text('Iniciar sesión'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Se encoge para caber en pantallas bajas.
class _Presentacion extends StatelessWidget {
  const _Presentacion();

  @override
  Widget build(BuildContext context) => const Center(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          VetcatLogo(ancho: 96),
          VetcatMarca(),
          SizedBox(height: VetcatEspaciado.s),
          Text(
            'Salud y bienestar\npara tus mascotas',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: VetcatTipografia.cuerpo,
              color: VetcatColores.textoSecundario,
            ),
          ),
          SizedBox(height: VetcatEspaciado.xl),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [VetcatPerro(tamano: 160), VetcatGato(tamano: 140)],
          ),
        ],
      ),
    ),
  );
}
