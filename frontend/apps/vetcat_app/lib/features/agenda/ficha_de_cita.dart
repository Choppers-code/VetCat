import 'package:flutter/material.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'acciones_de_cita.dart';
import 'estilo_de_cita.dart';

String _dosCifras(int n) => n.toString().padLeft(2, '0');

String _hora(DateTime d) => '${_dosCifras(d.hour)}:${_dosCifras(d.minute)}';

String _fecha(DateTime d) =>
    '${_dosCifras(d.day)}/${_dosCifras(d.month)}/${d.year}';

/// Ficha de una cita. El veterinario de la cita puede confirmarla o marcar la
/// inasistencia; marcarla atendida llega con la consulta cerrada.
///
/// La hoja crece lo que pida su contenido, y si ni así cabe (teléfono chico,
/// letra grande) se desplaza: los botones nunca quedan fuera (#437).
Future<void> abrirFichaDeCita(BuildContext context, CitaResponse cita) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => FichaDeCita(cita: cita),
    );

class FichaDeCita extends StatelessWidget {
  const FichaDeCita({required this.cita, super.key});

  final CitaResponse cita;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          VetcatEspaciado.m,
          0,
          VetcatEspaciado.m,
          VetcatEspaciado.m,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_fecha(cita.inicio)} · ${_hora(cita.inicio)} – ${_hora(cita.fin)}',
              style: tema.titleMedium,
            ),
            const SizedBox(height: VetcatEspaciado.s),
            EtiquetaDeEstado(cita.estado),
            const SizedBox(height: VetcatEspaciado.s),
            Text(
              cita.tipo == TipoDeCita.domicilio
                  ? 'A domicilio'
                  : cita.consultorioNombre ?? 'En consultorio',
            ),
            if (cita.tipo == TipoDeCita.domicilio &&
                cita.direccion != null &&
                cita.direccion!.isNotEmpty)
              Text('Dirección: ${cita.direccion}'),
            Text(cita.mascotaEtiqueta),
            if (cita.propietarioNombre != null) Text(cita.propietarioNombre!),
            Text(nombreDeVeterinario(cita.veterinarioId)),
            if (cita.motivo != null && cita.motivo!.isNotEmpty)
              Text('Motivo: ${cita.motivo}'),
            if (cita.estado == EstadoDeCita.cancelada)
              const Text('Esta cita se canceló y su franja quedó libre.'),
            AccionesDeCita(
              cita: cita,
              alTerminar: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
