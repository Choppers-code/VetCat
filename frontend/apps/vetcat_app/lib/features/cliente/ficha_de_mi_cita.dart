import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../navegacion/destinos.dart';
import 'repositorio_del_portal.dart';
import 'textos_del_portal.dart';

/// Cita del cliente abierta desde un aviso (NOT-005). El portal no tiene
/// lectura por id: se busca en su lista completa, que el backend ya limita a
/// las citas de la cuenta. Si ya no está, se dice y no se inventa una pantalla.
class FichaDeMiCita extends ConsumerWidget {
  const FichaDeMiCita({required this.id, super.key});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final citas = ref.watch(misCitasProvider(false));
    return Scaffold(
      appBar: AppBar(title: const Text('Mi cita')),
      body: citas.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => VetcatMensaje(
          textoDelPortal(e),
          alReintentar: () => ref.invalidate(misCitasProvider(false)),
        ),
        data: (lista) {
          CitaPortalResponse? cita;
          for (final c in lista) {
            if (c.id == id) {
              cita = c;
              break;
            }
          }
          return cita == null ? const _NoDisponible() : _Detalle(cita: cita);
        },
      ),
    );
  }
}

class _Detalle extends StatelessWidget {
  const _Detalle({required this.cita});

  final CitaPortalResponse cita;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(VetcatEspaciado.m),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(VetcatEspaciado.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(cuando(cita.inicio), style: textos.titleMedium),
                Text(cita.mascotaNombre),
                if (cita.tipo == 'DOMICILIO') const Text('A domicilio'),
                if (cita.motivo != null && cita.motivo!.isNotEmpty)
                  Text(cita.motivo!),
                const SizedBox(height: VetcatEspaciado.xs),
                // El estado va con texto; el color solo refuerza en la lista.
                Text(estadoDeCita(cita.estado), style: textos.labelLarge),
              ],
            ),
          ),
        ),
        const SizedBox(height: VetcatEspaciado.m),
        OutlinedButton(
          onPressed: () => context.go(Rutas.clienteCitas),
          child: const Text('Ver todas mis citas'),
        ),
      ],
    );
  }
}

/// El id del aviso no está entre las citas vigentes de la cuenta: pudo
/// cancelarse o resolverse la solicitud. Se ofrece la lista, no una pantalla
/// inventada.
class _NoDisponible extends StatelessWidget {
  const _NoDisponible();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'El elemento de este aviso ya no está disponible. '
            'Puede que se haya cancelado o que ya no pertenezca a tu cuenta.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: VetcatEspaciado.m),
          FilledButton(
            onPressed: () => context.go(Rutas.clienteCitas),
            child: const Text('Ir a Mis citas'),
          ),
        ],
      ),
    ),
  );
}
