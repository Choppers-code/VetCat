import 'package:flutter/material.dart';

import 'tokens.dart';

/// Un aviso centrado, con botón de reintento si hay qué reintentar.
class VetcatMensaje extends StatelessWidget {
  const VetcatMensaje(this.texto, {this.alReintentar, super.key});

  final String texto;
  final VoidCallback? alReintentar;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(texto, textAlign: TextAlign.center),
          if (alReintentar != null) ...[
            const SizedBox(height: VetcatEspaciado.m),
            OutlinedButton(
              onPressed: alReintentar,
              child: const Text('Reintentar'),
            ),
          ],
        ],
      ),
    ),
  );
}
