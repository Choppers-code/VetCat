import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/sesion/acceso.dart';
import '../features/agenda/agenda.dart';
import '../features/caja/caja.dart';
import '../features/clinica/configuracion.dart';
import '../features/clinica/mi_plan.dart';
import '../features/clinica/personal.dart';
import '../features/clinica/reportes.dart';
import '../features/inventario/inventario.dart';
import '../features/propietarios/expediente.dart';
import '../features/propietarios/propietarios.dart';
import '../features/sesion/elegir_clinica.dart';
import '../features/vacunas/vacunas.dart';
import '../features/sesion/espera.dart';
import '../features/inicio/inicio.dart';
import '../features/plataforma/clinicas.dart';
import '../features/plataforma/detalle_de_clinica.dart';
import '../features/plataforma/planes.dart';
import '../sesion/controlador_de_sesion.dart';
import 'destinos.dart';
import 'marco.dart';
import 'permisos.dart';
import 'sin_permiso.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final notificador = ref.watch(notificadorDeSesionProvider);
  final router = GoRouter(
    initialLocation: Rutas.inicio,
    refreshListenable: notificador,
    redirect: (context, state) =>
        redirigir(ref.read(sesionProvider), state.uri),
    routes: [
      GoRoute(path: Rutas.acceso, builder: (_, _) => const PantallaDeAcceso()),
      GoRoute(path: Rutas.espera, builder: (_, _) => const PantallaDeEspera()),
      GoRoute(
        path: Rutas.callback,
        builder: (_, _) => const PantallaDeEspera(),
      ),
      GoRoute(
        path: Rutas.sinPermiso,
        builder: (_, _) => const PantallaSinPermiso(),
      ),
      ShellRoute(
        builder: (context, state, hijo) =>
            MarcoDeConsola(ubicacion: state.uri.path, hijo: hijo),
        routes: [
          GoRoute(
            path: Rutas.inicio,
            builder: (_, _) => const PantallaDeInicio(),
          ),
          GoRoute(
            path: Rutas.clinicas,
            builder: (_, _) => const PantallaDeClinicas(),
          ),
          GoRoute(
            path: Rutas.plataformaClinicas,
            builder: (_, _) => const PantallaDeClinicasDePlataforma(),
            routes: [
              GoRoute(
                path: ':id',
                builder: (_, estado) => PantallaDeDetalleDeClinica(
                  clinicaId: int.tryParse(estado.pathParameters['id']!) ?? 0,
                ),
              ),
            ],
          ),
          GoRoute(
            path: Rutas.plataformaPlanes,
            builder: (_, _) => const PantallaDePlanes(),
          ),
          GoRoute(
            path: Rutas.miPlan,
            builder: (_, _) => const PantallaMiPlan(),
          ),
          GoRoute(
            path: Rutas.personal,
            builder: (_, _) => const PantallaDePersonal(),
          ),
          GoRoute(
            path: Rutas.reportes,
            builder: (_, _) => const PantallaDeReportes(),
          ),
          GoRoute(
            path: Rutas.inventario,
            builder: (_, _) => const PantallaDeInventario(),
          ),
          GoRoute(path: Rutas.caja, builder: (_, _) => const PantallaDeCaja()),
          GoRoute(
            path: Rutas.agenda,
            builder: (_, _) => const PantallaDeAgenda(),
          ),
          GoRoute(
            path: Rutas.configuracion,
            builder: (_, _) => const PantallaDeConfiguracion(),
          ),
          GoRoute(
            path: Rutas.propietarios,
            builder: (_, _) => const PantallaDePropietarios(),
            routes: [
              GoRoute(
                path: ':id',
                builder: (_, estado) => PantallaDeFichaDePropietario(
                  propietarioId:
                      int.tryParse(estado.pathParameters['id']!) ?? 0,
                ),
                routes: [
                  GoRoute(
                    path: 'mascotas/:mascota',
                    builder: (_, estado) => PantallaDeExpediente(
                      propietarioId:
                          int.tryParse(estado.pathParameters['id']!) ?? 0,
                      mascotaId:
                          int.tryParse(estado.pathParameters['mascota']!) ?? 0,
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: Rutas.vacunas,
            builder: (_, _) => const PantallaDeVacunas(),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
