import 'package:go_router/go_router.dart';

import '../../navegacion/destinos.dart';
import 'inicio.dart';

/// Árbol de la vista de veterinario (y del resto del personal). Los destinos de
/// cada módulo se añaden como rutas hijas del inicio.
final rutasDeVeterinario = ShellRoute(
  builder: (context, state, hijo) => MarcoDeVeterinario(hijo: hijo),
  routes: [
    GoRoute(
      path: Rutas.veterinario,
      builder: (context, state) => const InicioDeVeterinario(),
    ),
  ],
);
