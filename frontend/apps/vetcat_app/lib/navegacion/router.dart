import 'package:go_router/go_router.dart';

import '../features/cliente/rutas.dart';
import '../features/veterinario/rutas.dart';
import 'destinos.dart';

/// Router con los dos árboles de vista. [marco] envuelve a ambos (la sesión y
/// la clínica) y [redirect] es el sitio de las guardas por rol y plan (#148).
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
      routes: [rutasDeVeterinario, rutasDeCliente],
    ),
  ],
);
