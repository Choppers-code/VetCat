import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'destinos.dart';

/// Lo que se ve en una ruta que el rol no permite.
class PantallaSinPermiso extends StatelessWidget {
  const PantallaSinPermiso({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(VetcatEspaciado.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'No tienes permiso',
              style: Theme.of(context).textTheme.headlineMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: VetcatEspaciado.m),
            FilledButton(
              onPressed: () => context.go(Rutas.inicio),
              child: const Text('Ir al inicio'),
            ),
          ],
        ),
      ),
    ),
  );
}
