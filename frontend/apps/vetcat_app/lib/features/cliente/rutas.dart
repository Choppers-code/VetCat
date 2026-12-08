import 'package:go_router/go_router.dart';

import '../../navegacion/destinos.dart';
import '../notificaciones/pantalla_de_notificaciones.dart';
import '../sesion/vista.dart';
import 'ficha_de_mi_cita.dart';
import 'inicio.dart';
import 'mis_citas.dart';
import 'mis_mascotas.dart';
import 'perfil.dart';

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
      builder: (context, state) => const PantallaMisMascotas(),
      routes: [
        GoRoute(
          path: ':id',
          // Un id que no es número no existe: el backend responde 404.
          builder: (context, state) => FichaDeMiMascota(
            id: int.tryParse(state.pathParameters['id']!) ?? 0,
          ),
        ),
      ],
    ),
    GoRoute(
      path: Rutas.clienteCitas,
      builder: (context, state) => const PantallaMisCitas(),
      routes: [
        GoRoute(
          path: ':id',
          // Un id que no es número no existe: la ficha lo dice.
          builder: (context, state) =>
              FichaDeMiCita(id: int.tryParse(state.pathParameters['id']!) ?? 0),
        ),
      ],
    ),
    GoRoute(
      path: Rutas.clientePerfil,
      builder: (context, state) => const PerfilDeCliente(),
    ),
    GoRoute(
      path: Rutas.clienteNotificaciones,
      builder: (context, state) =>
          const PantallaDeNotificaciones(vista: Vista.cliente),
    ),
  ],
);
