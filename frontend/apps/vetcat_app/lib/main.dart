import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'navegacion/router.dart';
import 'sesion/pantallas_de_sesion.dart';

void main() => runApp(const ProviderScope(child: VetcatApp()));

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
