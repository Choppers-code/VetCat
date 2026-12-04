import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../navegacion/destinos.dart';

/// Una sección de la barra inferior de la vista de cliente.
class _Seccion {
  const _Seccion(this.ruta, this.etiqueta, this.icono, this.iconoActivo);

  final String ruta;
  final String etiqueta;
  final IconData icono;
  final IconData iconoActivo;
}

const _secciones = [
  _Seccion(Rutas.cliente, 'Inicio', Icons.home_outlined, Icons.home),
  _Seccion(Rutas.clienteMascotas, 'Mascotas', Icons.pets_outlined, Icons.pets),
  _Seccion(Rutas.clienteCitas, 'Citas', Icons.event_outlined, Icons.event),
  _Seccion(Rutas.clientePerfil, 'Perfil', Icons.person_outline, Icons.person),
];

/// Lo común a todas las pantallas de la vista: la barra inferior.
class MarcoDeCliente extends StatelessWidget {
  const MarcoDeCliente({required this.hijo, super.key});

  final Widget hijo;

  @override
  Widget build(BuildContext context) {
    final ubicacion = GoRouterState.of(context).uri.path;
    // Una pantalla dentro de una sección (la ficha de una mascota) deja
    // resaltada su sección. Inicio es la raíz de todas: se prueba al final.
    final actual = _secciones.indexWhere(
      (s) => s.ruta != Rutas.cliente && Rutas.pertenece(ubicacion, s.ruta),
    );
    // «Atrás» vuelve a la pantalla anterior si la hay; fuera de Inicio, sin
    // anterior, lleva a Inicio; en Inicio sale de la app. Si hay un menú
    // abierto, solo lo cierra.
    return PopScope(
      canPop: ubicacion == Rutas.cliente,
      onPopInvokedWithResult: (salio, _) {
        if (salio) return;
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(Rutas.cliente);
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

/// Relleno hasta que exista el portal del cliente.
class InicioDeCliente extends StatelessWidget {
  const InicioDeCliente({super.key});

  @override
  Widget build(BuildContext context) =>
      const Center(child: Text('Vista de cliente'));
}

/// Sección que aún no tiene backend: nunca muestra datos inventados.
class SeccionProximamente extends StatelessWidget {
  const SeccionProximamente({required this.titulo, super.key});

  final String titulo;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(titulo, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        const Text('Próximamente'),
      ],
    ),
  );
}
