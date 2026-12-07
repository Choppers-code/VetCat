import 'package:flutter/material.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

enum TonoDeEstado { bueno, aviso, malo, neutro }

/// Etiqueta corta de estado, con los colores del design system.
class EtiquetaDeEstado extends StatelessWidget {
  const EtiquetaDeEstado(
    this.texto, {
    this.tono = TonoDeEstado.neutro,
    super.key,
  });

  final String texto;
  final TonoDeEstado tono;

  @override
  Widget build(BuildContext context) {
    final (fondo, color) = switch (tono) {
      TonoDeEstado.bueno => (
        VetcatColores.suave,
        VetcatColores.principalOscuro,
      ),
      TonoDeEstado.aviso => (VetcatColores.durazno, VetcatColores.aviso),
      TonoDeEstado.malo => (VetcatColores.error, VetcatColores.sobreEstado),
      TonoDeEstado.neutro => (
        VetcatColores.superficie,
        VetcatColores.textoSecundario,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: VetcatEspaciado.s,
        vertical: VetcatEspaciado.xs,
      ),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(VetcatRadios.s),
        border: tono == TonoDeEstado.neutro
            ? Border.all(color: VetcatColores.borde)
            : null,
      ),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: VetcatTipografia.etiqueta,
          fontWeight: VetcatTipografia.pesoEnfasis,
          color: color,
        ),
      ),
    );
  }
}

/// Aviso con color de estado: gracia, vencimiento o error de una sección.
class AvisoDeEstado extends StatelessWidget {
  const AvisoDeEstado(
    this.texto, {
    required this.fondo,
    required this.color,
    super.key,
  });

  final String texto;
  final Color fondo;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(VetcatEspaciado.m),
    decoration: BoxDecoration(
      color: fondo,
      borderRadius: BorderRadius.circular(VetcatRadios.m),
    ),
    child: Text(texto, style: TextStyle(color: color)),
  );
}
