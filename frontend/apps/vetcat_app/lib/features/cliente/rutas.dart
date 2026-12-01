import 'package:go_router/go_router.dart';

import '../../navegacion/destinos.dart';
import 'inicio.dart';

/// Árbol de la vista de cliente.
final rutasDeCliente = ShellRoute(
  builder: (context, state, hijo) => MarcoDeCliente(hijo: hijo),
  routes: [
    GoRoute(
      path: Rutas.cliente,
      builder: (context, state) => const InicioDeCliente(),
    ),
  ],
);
