import 'package:flutter/material.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

/// Lo que se ve en una ruta no permitida o que no existe.
class PantallaSinPermiso extends StatelessWidget {
  const PantallaSinPermiso({required this.alVolver, super.key});

  final VoidCallback alVolver;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'No tienes permiso',
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: VetcatEspaciado.m),
          FilledButton(onPressed: alVolver, child: const Text('Ir al inicio')),
        ],
      ),
    ),
  );
}
