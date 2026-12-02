import 'package:flutter/material.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

/// Texto que ve el cliente cuando su clínica no tiene el portal del cliente
/// (POR-001): sin la función `portal_cliente` la vista no se abre.
const mensajeSinPortal = 'Pídele a tu clínica un código de vinculación';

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
