import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../propietarios/pantallas_de_propietarios.dart';
import 'repositorio_del_portal.dart';

String _fecha(DateTime f) =>
    '${f.day.toString().padLeft(2, '0')}/'
    '${f.month.toString().padLeft(2, '0')}/${f.year}';

String _medicamento(MedicamentoResponse m) =>
    '${m.nombre}: ${m.dosis}, ${m.frecuencia}, ${m.duracion}';

/// Consultas cerradas de una mascota propia (POR-004): fecha, motivo,
/// diagnósticos, tratamientos y receta. Va dentro de la ficha de la mascota.
class ConsultasDeMiMascota extends ConsumerWidget {
  const ConsultasDeMiMascota({required this.mascotaId, super.key});

  final int mascotaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Consultas', style: tema.titleMedium),
        const SizedBox(height: VetcatEspaciado.s),
        ref
            .watch(consultasDeMiMascotaProvider(mascotaId))
            .when(
              loading: () => const Padding(
                padding: EdgeInsets.all(VetcatEspaciado.m),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => VetcatMensaje(
                textoDeError(e),
                alReintentar: () =>
                    ref.invalidate(consultasDeMiMascotaProvider(mascotaId)),
              ),
              data: (consultas) => consultas.isEmpty
                  ? const Text('Todavía no hay consultas cerradas.')
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final c in consultas) _TarjetaDeConsulta(c),
                      ],
                    ),
            ),
      ],
    );
  }
}

class _TarjetaDeConsulta extends StatelessWidget {
  const _TarjetaDeConsulta(this.consulta);

  final ConsultaPortalResponse consulta;

  @override
  Widget build(BuildContext context) {
    final c = consulta;
    final motivo = c.motivo?.trim();
    return Card(
      child: ExpansionTile(
        title: Text(_fecha(c.fecha)),
        subtitle: Text(
          motivo == null || motivo.isEmpty ? 'Sin motivo anotado' : motivo,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(
          VetcatEspaciado.m,
          0,
          VetcatEspaciado.m,
          VetcatEspaciado.m,
        ),
        expandedAlignment: Alignment.centerLeft,
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Lista(titulo: 'Diagnósticos', lineas: c.diagnosticos),
          _Lista(titulo: 'Tratamientos', lineas: c.tratamientos),
          _Lista(
            titulo: 'Receta',
            lineas: [
              for (final m in c.medicamentos) ...[
                _medicamento(m),
                if (m.indicaciones case final i? when i.trim().isNotEmpty)
                  '  $i',
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Un apartado con sus líneas; sin líneas no se muestra.
class _Lista extends StatelessWidget {
  const _Lista({required this.titulo, required this.lineas});

  final String titulo;
  final List<String> lineas;

  @override
  Widget build(BuildContext context) {
    if (lineas.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: VetcatEspaciado.s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: Theme.of(context).textTheme.labelLarge),
          for (final l in lineas) Text(l),
        ],
      ),
    );
  }
}
