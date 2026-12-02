import 'package:go_router/go_router.dart';

import '../features/cliente/rutas.dart';
import '../features/veterinario/rutas.dart';
import 'destinos.dart';
import 'sin_permiso.dart';

/// Router con los dos árboles de vista. [marco] envuelve a ambos (la sesión y
/// la clínica) y es quien aplica las guardas por rol (#148).
///
/// La ruta inicial es la vista de veterinario; el marco lleva a la que
/// corresponde a los roles de la clínica elegida (selector, #153).
GoRouter crearRouter({
  String rutaInicial = Rutas.veterinario,
  GoRouterRedirect? redirect,
  ShellRouteBuilder? marco,
}) => GoRouter(
  initialLocation: rutaInicial,
  redirect: redirect,
  routes: [
    ShellRoute(
      builder: marco ?? (context, state, hijo) => hijo,
      routes: [rutasDeVeterinario, rutasDeCliente, _rutaDesconocida],
    ),
  ],
);

/// Va al final: recoge lo que no es de ningún árbol, para no mostrar el error
/// técnico de go_router.
final _rutaDesconocida = GoRoute(
  path: '/:resto(.*)',
  builder: (context, state) => PantallaSinPermiso(
    alVolver: () => context.go(
      Rutas.pertenece(state.uri.path, Rutas.cliente)
          ? Rutas.cliente
          : Rutas.veterinario,
    ),
  ),
);
