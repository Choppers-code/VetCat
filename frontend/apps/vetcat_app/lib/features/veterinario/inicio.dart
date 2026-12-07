import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../navegacion/destinos.dart';

/// Una sección de la barra inferior de la vista profesional. [arboles] son las
/// rutas que la dejan resaltada: una consulta es de Pacientes y las bandejas
/// son de la Agenda.
class _Seccion {
  const _Seccion(
    this.ruta,
    this.etiqueta,
    this.icono,
    this.iconoActivo, {
    this.arboles = const [],
  });

  final String ruta;
  final String etiqueta;
  final IconData icono;
  final IconData iconoActivo;
  final List<String> arboles;

  bool contiene(String ubicacion) =>
      [ruta, ...arboles].any((a) => Rutas.pertenece(ubicacion, a));
}

const _secciones = [
  _Seccion(Rutas.veterinario, 'Hoy', Icons.today_outlined, Icons.today),
  _Seccion(
    Rutas.agenda,
    'Agenda',
    Icons.calendar_month_outlined,
    Icons.calendar_month,
    arboles: [Rutas.solicitudes, Rutas.cancelaciones],
  ),
  _Seccion(
    Rutas.propietarios,
    'Pacientes',
    Icons.pets_outlined,
    Icons.pets,
    arboles: ['${Rutas.veterinario}/consultas'],
  ),
  _Seccion(Rutas.vacunas, 'Vacunas', Icons.vaccines_outlined, Icons.vaccines),
];

/// Lo común a todas las pantallas de la vista: la barra inferior.
class MarcoDeVeterinario extends StatelessWidget {
  const MarcoDeVeterinario({required this.hijo, super.key});

  final Widget hijo;

  @override
  Widget build(BuildContext context) {
    final ubicacion = GoRouterState.of(context).uri.path;
    // Hoy es la raíz de todas: se prueba al final.
    final actual = _secciones.indexWhere(
      (s) => s.ruta != Rutas.veterinario && s.contiene(ubicacion),
    );
    // «Atrás» vuelve a la pantalla anterior si la hay; fuera de Hoy, sin
    // anterior, lleva a Hoy; en Hoy sale de la app.
    return PopScope(
      canPop: ubicacion == Rutas.veterinario,
      onPopInvokedWithResult: (salio, _) {
        if (salio) return;
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(Rutas.veterinario);
        }
      },
      child: Scaffold(
        body: hijo,
        bottomNavigationBar: NavigationBar(
          selectedIndex: actual < 0 ? 0 : actual,
          onDestinationSelected: (i) => context.go(_secciones[i].ruta),
          destinations: [
            for (final s in _secciones)
              NavigationDestination(
                icon: Icon(s.icono),
                selectedIcon: Icon(s.iconoActivo),
                label: s.etiqueta,
              ),
          ],
        ),
      ),
    );
  }
}
