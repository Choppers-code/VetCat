import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../navegacion/destinos.dart';
import '../propietarios/pantallas_de_propietarios.dart';

/// Lo común a todas las pantallas de la vista.
class MarcoDeVeterinario extends StatelessWidget {
  const MarcoDeVeterinario({required this.hijo, super.key});

  final Widget hijo;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.all(VetcatEspaciado.s),
        child: Row(
          children: [
            const Expanded(child: Text('Vista profesional')),
            TextButton(
              onPressed: () => context.go(Rutas.veterinario),
              child: const Text('Propietarios'),
            ),
            TextButton(
              onPressed: () => context.go(Rutas.agenda),
              child: const Text('Agenda'),
            ),
            TextButton(
              onPressed: () => context.go(Rutas.vacunas),
              child: const Text('Vacunas'),
            ),
          ],
        ),
      ),
      Expanded(child: hijo),
    ],
  );
}

/// Mientras no haya más módulos, el inicio es el de propietarios.
class InicioDeVeterinario extends StatelessWidget {
  const InicioDeVeterinario({super.key});

  @override
  Widget build(BuildContext context) => const ModuloDePropietarios();
}
