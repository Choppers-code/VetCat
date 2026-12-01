import 'package:flutter/material.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../propietarios/pantallas_de_propietarios.dart';

/// Lo común a todas las pantallas de la vista.
class MarcoDeVeterinario extends StatelessWidget {
  const MarcoDeVeterinario({required this.hijo, super.key});

  final Widget hijo;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const Padding(
        padding: EdgeInsets.all(VetcatEspaciado.s),
        child: Text('Vista profesional'),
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
