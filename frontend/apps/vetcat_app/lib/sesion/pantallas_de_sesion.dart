import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../features/sesion/raiz_de_clinica.dart';
import 'campo_de_servidor.dart';
import 'controlador_de_sesion.dart';

/// Mismo texto para cualquier fallo: no distingue si el correo existe.
const mensajeDeAccesoFallido =
    'No pudimos iniciar sesión. Revisa tus datos e inténtalo de nuevo.';

/// Elige la pantalla según la sesión. Las [vistas] del router solo se montan
/// con sesión y clínica: al cerrar sesión no queda ninguna a la que volver.
class RaizDeSesion extends ConsumerWidget {
  const RaizDeSesion({
    required this.ubicacion,
    required this.vistas,
    super.key,
  });

  final String ubicacion;
  final Widget vistas;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(sesionProvider)) {
      Cargando() => const SinVistas(PantallaDeCarga()),
      SinSesion(:final fallo) => SinVistas(PantallaDeAcceso(fallo: fallo)),
      ConSesion() => RaizDeClinica(ubicacion: ubicacion, vistas: vistas),
    };
  }
}

/// Envuelve las pantallas que se muestran sin las vistas montadas. En ellas
/// «atrás» sale de la app: go_router fallaría al buscar un navegador que no
/// existe.
class SinVistas extends StatelessWidget {
  const SinVistas(this.pantalla, {super.key});

  final Widget pantalla;

  @override
  Widget build(BuildContext context) => BackButtonListener(
    onBackButtonPressed: () async {
      await SystemNavigator.pop();
      return true;
    },
    child: pantalla,
  );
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
                const CampoDeServidor(),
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
