import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'navegacion/router.dart';
import 'sesion/pantallas_de_sesion.dart';
import 'sesion/servidor.dart';

/// Reintenta solo cuando el error puede cambiar: no hubo respuesta o fue 5xx.
/// Un 403, 404 o 422 no cambia al repetir y la persona vería la rueda de más.
Duration? reintentar(int reintento, Object error) {
  if (error is! ErrorDeApi) return null;
  if (error.tipo != TipoDeError.sinConexion &&
      error.tipo != TipoDeError.servidor) {
    return null;
  }
  final espera = 200 * (1 << reintento);
  return Duration(milliseconds: espera > 6400 ? 6400 : espera);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Servidor? servidor;
  try {
    final guardado = await AlmacenDeServidorSeguro().leer();
    if (guardado != null) servidor = Servidor.desdeTexto(guardado);
  } on Object {
    // Sin lectura se arranca con las direcciones de compilación.
  }
  runApp(
    ProviderScope(
      retry: reintentar,
      overrides: [servidorInicialProvider.overrideWithValue(servidor)],
      child: const VetcatApp(),
    ),
  );
}

class VetcatApp extends StatefulWidget {
  const VetcatApp({super.key});

  @override
  State<VetcatApp> createState() => _VetcatAppState();
}

class _VetcatAppState extends State<VetcatApp> {
  final _router = crearRouter(
    marco: (context, state, hijo) =>
        RaizDeSesion(ubicacion: state.uri.path, vistas: hijo),
  );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: nombreProducto,
      theme: VetcatTema.claro,
      routerConfig: _router,
    );
  }
}
