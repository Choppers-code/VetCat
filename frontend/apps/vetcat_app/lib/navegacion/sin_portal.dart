import 'package:flutter/material.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

/// Texto que ve el cliente cuando su clínica no tiene el portal del cliente
/// (POR-001): sin la función `portal_cliente` la vista no se abre. Ya está
/// vinculado, así que no se le manda a pedir un código: lo que falta es del
/// plan de la clínica (#439).
const mensajeSinPortal =
    'Tu clínica todavía no tiene el portal del cliente. Pregúntales por él.';

class PantallaSinPortal extends StatelessWidget {
  const PantallaSinPortal({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      child: Text(
        mensajeSinPortal,
        style: Theme.of(context).textTheme.titleMedium,
        textAlign: TextAlign.center,
      ),
    ),
  );
}
