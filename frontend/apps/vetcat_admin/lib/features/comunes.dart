import 'package:flutter/material.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../datos/errores.dart';
import '../datos/modelos_de_configuracion.dart';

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

/// Lista de citas futuras antes de un cambio que las afecta (CON-005, CON-006).
class DialogoDeCitasAfectadas extends StatelessWidget {
  const DialogoDeCitasAfectadas({
    required this.titulo,
    required this.citas,
    required this.textoBoton,
    this.aviso = 'No se cancelan: revísalas y reasígnalas si hace falta.',
    super.key,
  });

  final String titulo;
  final List<CitaAfectada> citas;
  final String textoBoton;
  final String aviso;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(titulo),
    content: SizedBox(
      width: 520,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(aviso),
          const SizedBox(height: VetcatEspaciado.s),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final cita in citas)
                  ListTile(
                    dense: true,
                    title: Text('Mascota #${cita.mascotaId}'),
                    subtitle: Text(
                      '${fechaHoraDePared(cita.inicio)} · ${cita.estado}',
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, true),
        child: Text(textoBoton),
      ),
    ],
  );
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
