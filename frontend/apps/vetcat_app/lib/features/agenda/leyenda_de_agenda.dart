import 'package:flutter/material.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'estilo_de_cita.dart';

/// Leyenda de colores de la agenda. Tocar un veterinario deja solo sus citas;
/// tocarlo otra vez las vuelve a mostrar. Filtra lo que ya está cargado.
class LeyendaDeAgenda extends StatelessWidget {
  const LeyendaDeAgenda({
    required this.veterinarios,
    required this.elegido,
    required this.alElegir,
    super.key,
  });

  final List<int> veterinarios;
  final int? elegido;
  final ValueChanged<int?> alElegir;

  @override
  Widget build(BuildContext context) {
    if (veterinarios.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: VetcatEspaciado.m),
      child: Wrap(
        spacing: VetcatEspaciado.s,
        children: [
          for (final id in veterinarios)
            FilterChip(
              showCheckmark: false,
              avatar: CircleAvatar(backgroundColor: colorDeVeterinario(id)),
              label: Text(nombreDeVeterinario(id)),
              selected: elegido == id,
              onSelected: (marcado) => alElegir(marcado ? id : null),
            ),
        ],
      ),
    );
  }
}
