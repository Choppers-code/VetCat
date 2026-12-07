import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'navegacion/router.dart';

/// Consola web de administración: sesión de Keycloak en memoria, guardas por
/// rol y las áreas de plataforma y de clínica.
class VetcatAdmin extends ConsumerWidget {
  const VetcatAdmin({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: '$nombreProducto Admin',
      theme: VetcatTema.claro,
      routerConfig: router,
    );
  }
}
