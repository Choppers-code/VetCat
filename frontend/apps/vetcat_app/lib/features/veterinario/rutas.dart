import 'package:go_router/go_router.dart';

import '../../navegacion/destinos.dart';
import '../agenda/bandeja_de_cancelaciones.dart';
import '../agenda/bandeja_de_solicitudes.dart';
import '../agenda/formulario_de_cita.dart';
import '../agenda/pantalla_de_agenda.dart';
import '../expediente/pantalla_de_consulta.dart';
import '../mascotas/ficha_de_mascota.dart';
import '../notificaciones/pantalla_de_notificaciones.dart';
import '../propietarios/pantallas_de_propietarios.dart';
import '../vacunas/pantalla_de_vacunas.dart';
import 'inicio.dart';
import 'tablero_de_hoy.dart';

/// Árbol de la vista de veterinario (y del resto del personal). Los destinos de
/// cada módulo se añaden como rutas hijas del inicio.
final rutasDeVeterinario = ShellRoute(
  builder: (context, state, hijo) => MarcoDeVeterinario(hijo: hijo),
  routes: [
    GoRoute(
      path: Rutas.veterinario,
      builder: (context, state) => const TableroDeHoy(),
      routes: [
        GoRoute(
          path: 'propietarios',
          builder: (context, state) => const ModuloDePropietarios(),
          routes: [
            GoRoute(
              path: 'mascotas/:id',
              // Un id que no es número no existe: el backend responde 404.
              builder: (context, state) => FichaDeMascota(
                id: int.tryParse(state.pathParameters['id']!) ?? 0,
              ),
            ),
          ],
        ),
        GoRoute(
          path: 'agenda',
          builder: (context, state) => const PantallaDeAgenda(),
          routes: [
            GoRoute(
              path: 'nueva',
              builder: (context, state) => const FormularioDeCita(),
            ),
          ],
        ),
        GoRoute(
          path: 'vacunas',
          builder: (context, state) => const PantallaDeVacunas(),
        ),
        GoRoute(
          path: 'solicitudes',
          builder: (context, state) => const BandejaDeSolicitudes(),
        ),
        GoRoute(
          path: 'cancelaciones',
          builder: (context, state) => const BandejaDeCancelaciones(),
          routes: [
            GoRoute(
              path: ':id',
              // El aviso abre su solicitud: se destaca y se muestra primero.
              builder: (context, state) => BandejaDeCancelaciones(
                resaltarId: int.tryParse(state.pathParameters['id']!),
              ),
            ),
          ],
        ),
        GoRoute(
          path: 'notificaciones',
          builder: (context, state) => const PantallaDeNotificaciones(),
        ),
        GoRoute(
          path: 'consultas/:id',
          // Un id que no es número no existe: el backend responde 404.
          builder: (context, state) => PantallaDeConsulta(
            consultaId: int.tryParse(state.pathParameters['id']!) ?? 0,
          ),
        ),
      ],
    ),
  ],
);
