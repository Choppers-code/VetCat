import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/proveedores.dart';
import '../../sesion/controlador_de_sesion.dart';
import 'cargos_pendientes.dart';
import 'conceptos.dart';
import 'tickets.dart';
import 'turnos.dart';

/// Caja de la clínica (FAC-001 a FAC-010). El módulo solo existe si el plan
/// incluye `ventas`; el turno, si incluye `turno_caja` (PLA-004). El backend
/// lo vuelve a verificar en cada petición.
class PantallaDeCaja extends ConsumerWidget {
  const PantallaDeCaja({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sesion = ref.watch(sesionProvider);
    final esAdmin = sesion is ConSesion && sesion.esAdminDeClinica;
    // GET /clinica/plan es solo del administrador: recepción no lo llama y usa
    // las funciones que ya trae su sesión; el backend decide el resto.
    final plan = esAdmin ? ref.watch(miPlanProvider) : null;
    if (plan == null) {
      final funciones = sesion is ConSesion
          ? sesion.funciones
          : const <String>[];
      return _ContenidoDeCaja(
        funciones: funciones,
        funcionesConocidas: funciones.isNotEmpty,
      );
    }
    return Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      child: plan.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => VetcatMensaje(
          mensajeDeError(error),
          alReintentar: () => ref.invalidate(miPlanProvider),
        ),
        data: (ficha) => _ContenidoDeCaja(
          funciones: ficha.funciones,
          funcionesConocidas: true,
        ),
      ),
    );
  }
}

class _ContenidoDeCaja extends StatelessWidget {
  const _ContenidoDeCaja({
    required this.funciones,
    required this.funcionesConocidas,
  });

  final List<String> funciones;

  /// `false` cuando la sesión no trae funciones (token viejo): se muestra la
  /// caja y el backend autoriza.
  final bool funcionesConocidas;

  @override
  Widget build(BuildContext context) {
    if (funcionesConocidas && !funciones.contains('ventas')) {
      return const Padding(
        padding: EdgeInsets.all(VetcatEspaciado.l),
        child: VetcatMensaje(
          'La caja no está incluida en el plan de tu clínica.',
        ),
      );
    }
    final conTurno = funciones.contains('turno_caja');
    return Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      child: DefaultTabController(
        length: conTurno ? 4 : 3,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Caja',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
                Text(
                  'Efectivo · comprobante interno',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: VetcatEspaciado.s),
            TabBar(
              isScrollable: true,
              tabs: [
                const Tab(text: 'Tickets'),
                const Tab(text: 'Cargos pendientes'),
                const Tab(text: 'Conceptos'),
                if (conTurno) const Tab(text: 'Turno de caja'),
              ],
            ),
            const SizedBox(height: VetcatEspaciado.m),
            Expanded(
              child: TabBarView(
                children: [
                  const PestanaDeTickets(),
                  const PestanaDeCargosPendientes(),
                  const PestanaDeConceptos(),
                  if (conTurno) const PestanaDeTurnos(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
