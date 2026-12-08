import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../expediente/repositorio_de_expediente.dart';
import 'repositorio_de_notificaciones.dart';

/// Campana con los avisos sin leer (NOT-009). El número lo da el backend: si
/// el contador carga o falla, se ve solo la campana; nunca un número inventado.
class CampanaDeNotificaciones extends ConsumerWidget {
  const CampanaDeNotificaciones({required this.ruta, super.key});

  /// Bandeja de la vista actual: la de cliente o la del personal.
  final String ruta;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!tieneNotificaciones(ref.watch(rolesProvider))) {
      return const SizedBox.shrink();
    }
    const campana = Icon(Icons.notifications_outlined);
    return IconButton(
      tooltip: 'Avisos',
      onPressed: () => context.push(ruta),
      icon: ref
          .watch(contadorDeNotificacionesProvider)
          .when(
            data: (noLeidas) => noLeidas > 0
                ? Badge.count(count: noLeidas, child: campana)
                : campana,
            loading: () => campana,
            error: (_, _) => campana,
          ),
    );
  }
}
