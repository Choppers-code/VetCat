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
    GoRoute(
      path: Rutas.clienteMascotas,
      builder: (context, state) =>
          const SeccionProximamente(titulo: 'Mis mascotas'),
    ),
    GoRoute(
      path: Rutas.clienteCitas,
      builder: (context, state) =>
          const SeccionProximamente(titulo: 'Mis citas'),
    ),
    GoRoute(
      path: Rutas.clientePerfil,
      builder: (context, state) => const SeccionProximamente(titulo: 'Perfil'),
    ),
  ],
);
