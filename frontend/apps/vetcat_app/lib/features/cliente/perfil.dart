import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../navegacion/permisos.dart';
import '../../sesion/controlador_de_sesion.dart';
import '../sesion/controlador_de_clinica.dart';
import '../sesion/funciones.dart';
import '../sesion/menu_de_sesion.dart';
import '../sesion/vista.dart';

/// Nombre que la persona reconoce de cada función del plan.
const _nombresDeFuncion = <String, String>{
  'portal_cliente': 'Portal del cliente',
  'recordatorios': 'Recordatorios',
  'ventas': 'Ventas',
  'turno_caja': 'Turno de caja',
  'inventario': 'Inventario',
  'visitas_domicilio': 'Visitas a domicilio',
  'reportes': 'Reportes',
};

/// Perfil del cliente: la clínica activa, sus roles, las funciones del plan y
/// las acciones de la sesión. Sin datos clínicos.
class PerfilDeCliente extends ConsumerWidget {
  const PerfilDeCliente({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(clinicaProvider);
    // La ruta vive dentro del área de la clínica; esto solo cubre el instante
    // en que la clínica se está cambiando.
    if (estado is! EnClinica) {
      return const Center(child: CircularProgressIndicator());
    }
    final clinica = clinicaDeLaSesion(estado);
    final funciones = ref.watch(funcionesProvider);
    final nombresDelPlan = [
      for (final entrada in _nombresDeFuncion.entries)
        if (funciones.contains(entrada.key)) entrada.value,
    ];
    final tema = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(VetcatEspaciado.m),
      children: [
        const Center(child: VetcatMarca()),
        const SizedBox(height: VetcatEspaciado.m),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(VetcatEspaciado.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tu clínica', style: tema.textTheme.labelLarge),
                const SizedBox(height: VetcatEspaciado.xs),
                Text(estado.sesion.nombre, style: tema.textTheme.titleMedium),
                const SizedBox(height: VetcatEspaciado.s),
                Wrap(
                  spacing: VetcatEspaciado.s,
                  runSpacing: VetcatEspaciado.s,
                  children: [
                    for (final rol in estado.sesion.roles)
                      Chip(label: Text(etiquetaDeRol(rol))),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (nombresDelPlan.isNotEmpty) ...[
          const SizedBox(height: VetcatEspaciado.m),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(VetcatEspaciado.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Funciones del plan', style: tema.textTheme.labelLarge),
                  const SizedBox(height: VetcatEspaciado.s),
                  Wrap(
                    spacing: VetcatEspaciado.s,
                    runSpacing: VetcatEspaciado.s,
                    children: [
                      for (final nombre in nombresDelPlan)
                        Chip(label: Text(nombre)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: VetcatEspaciado.l),
        Card(
          child: Column(
            children: [
              if (estado.puedeCambiarDeClinica)
                ListTile(
                  leading: const Icon(Icons.swap_horiz),
                  title: const Text('Cambiar de clínica'),
                  onTap: () =>
                      ref.read(clinicaProvider.notifier).cambiarDeClinica(),
                ),
              if (clinica.puedeCambiarDeVista && portalDisponible(funciones))
                ListTile(
                  leading: const Icon(Icons.swap_vert),
                  title: const Text('Cambiar de vista'),
                  onTap: () => ref.read(vistaProvider.notifier).alternar(),
                ),
              ListTile(
                leading: Icon(Icons.logout, color: tema.colorScheme.error),
                title: Text(
                  'Cerrar sesión',
                  style: TextStyle(color: tema.colorScheme.error),
                ),
                onTap: () => _confirmarCierre(context, ref),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Cerrar sesión no se deshace: se pregunta antes.
  Future<void> _confirmarCierre(BuildContext context, WidgetRef ref) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text('¿Quieres salir de tu cuenta?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contexto, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(contexto, true),
            child: const Text('Salir'),
          ),
        ],
      ),
    );
    if (confirmado == true) {
      await ref.read(sesionProvider.notifier).cerrar();
    }
  }
}
