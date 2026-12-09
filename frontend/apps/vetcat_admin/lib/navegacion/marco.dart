import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../datos/proveedores.dart';
import '../sesion/controlador_de_sesion.dart';
import 'destinos.dart';
import 'permisos.dart';

/// Marco de las pantallas con sesión: barra lateral con lo que cada rol
/// puede usar y salida de la sesión.
class MarcoDeConsola extends ConsumerWidget {
  const MarcoDeConsola({
    required this.ubicacion,
    required this.hijo,
    super.key,
  });

  final String ubicacion;
  final Widget hijo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(sesionProvider);
    final sesion = estado is ConSesion ? estado : null;
    final destinos = <_Destino>[
      const _Destino('Inicio', Icons.home_outlined, Rutas.inicio),
      if (sesion != null && sesion.clinicas.isNotEmpty)
        const _Destino(
          'Clínicas',
          Icons.local_hospital_outlined,
          Rutas.clinicas,
        ),
      if (sesion?.esSuperAdmin ?? false) ...[
        const _Destino(
          'Clínicas (plataforma)',
          Icons.business_outlined,
          Rutas.plataformaClinicas,
        ),
        const _Destino(
          'Planes',
          Icons.card_membership_outlined,
          Rutas.plataformaPlanes,
        ),
      ],
      if (sesion?.clinica?.roles.any(rolesDeAgenda.contains) ?? false)
        const _Destino('Agenda', Icons.calendar_month_outlined, Rutas.agenda),
      if (sesion != null && sesion.atiendeAPropietarios)
        const _Destino(
          'Propietarios',
          Icons.people_alt_outlined,
          Rutas.propietarios,
        ),
      if (sesion != null &&
          sesion.funciones.contains('inventario') &&
          (sesion.esAdminDeClinica || sesion.esRecepcionistaDeClinica))
        const _Destino(
          'Inventario',
          Icons.inventory_2_outlined,
          Rutas.inventario,
        ),
      if (sesion?.esAdminDeClinica ?? false) ...[
        const _Destino(
          'Mi plan',
          Icons.workspace_premium_outlined,
          Rutas.miPlan,
        ),
        const _Destino('Personal', Icons.groups_outlined, Rutas.personal),
        const _Destino('Vacunas', Icons.vaccines_outlined, Rutas.vacunas),
        if (ref.watch(miPlanProvider).value?.funciones.contains('reportes') ??
            false)
          const _Destino('Reportes', Icons.bar_chart_outlined, Rutas.reportes),
        const _Destino('Ajustes', Icons.settings_outlined, Rutas.configuracion),
      ],
      // La caja la usan el administrador y recepción; el plan la enciende y
      // la pantalla lo vuelve a verificar contra GET /clinica/plan (PLA-004).
      if (sesion != null &&
          sesion.clinica != null &&
          sesion.funciones.contains('ventas') &&
          (sesion.esAdminDeClinica ||
              sesion.clinica!.roles.contains('recepcionista')))
        const _Destino('Caja', Icons.point_of_sale_outlined, Rutas.caja),
    ];
    // Una subpantalla (p. ej. el detalle de una clínica) marca su sección.
    final encontrado = destinos.indexWhere(
      (destino) =>
          destino.ruta != Rutas.inicio &&
          Rutas.pertenece(ubicacion, destino.ruta),
    );
    final indice = encontrado < 0 ? 0 : encontrado;

    return Scaffold(
      appBar: AppBar(
        title: Text(sesion?.clinica?.nombre ?? '$nombreProducto Admin'),
        actions: [
          if (sesion?.clinica != null && sesion!.clinicas.length > 1)
            TextButton(
              onPressed: () {
                // Primero se sale de la pantalla y después se suelta la
                // clínica: al revés, la pantalla aún montada volvería a pedir
                // sus datos sin token (401 inútiles).
                context.go(Rutas.clinicas);
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => ref.read(sesionProvider.notifier).volverAlSelector(),
                );
              },
              child: const Text('Cambiar de clínica'),
            ),
          if (sesion != null)
            TextButton(
              onPressed: () => ref.read(sesionProvider.notifier).cerrar(),
              child: const Text('Cerrar sesión'),
            ),
          const SizedBox(width: VetcatEspaciado.s),
        ],
      ),
      body: Row(
        children: [
          // Con muchas secciones el menú no cabe en una ventana baja: se
          // desplaza en vez de desbordarse.
          LayoutBuilder(
            builder: (context, limites) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: limites.maxHeight),
                child: IntrinsicHeight(
                  child: NavigationRail(
                    selectedIndex: indice,
                    labelType: NavigationRailLabelType.all,
                    onDestinationSelected: (seleccionado) =>
                        context.go(destinos[seleccionado].ruta),
                    destinations: [
                      for (final destino in destinos)
                        NavigationRailDestination(
                          icon: Icon(destino.icono),
                          label: Text(destino.etiqueta),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: hijo),
        ],
      ),
    );
  }
}

class _Destino {
  const _Destino(this.etiqueta, this.icono, this.ruta);
  final String etiqueta;
  final IconData icono;
  final String ruta;
}
