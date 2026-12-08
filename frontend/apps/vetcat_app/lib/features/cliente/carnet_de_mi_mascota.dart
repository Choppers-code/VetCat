import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'repositorio_del_portal.dart';
import 'textos_del_portal.dart';

String _fecha(DateTime f) =>
    '${f.day.toString().padLeft(2, '0')}/'
    '${f.month.toString().padLeft(2, '0')}/${f.year}';

/// Carnet de vacunación de una mascota propia (POR-003): por cada dosis, la
/// vacuna, su fecha de aplicación y la próxima dosis. Sin lote ni aplicador.
class CarnetDeMiMascota extends ConsumerWidget {
  const CarnetDeMiMascota({required this.mascotaId, super.key});

  final int mascotaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Carnet de vacunación', style: tema.titleMedium),
        const SizedBox(height: VetcatEspaciado.s),
        ref
            .watch(carnetDeMiMascotaProvider(mascotaId))
            .when(
              loading: () => const Padding(
                padding: EdgeInsets.all(VetcatEspaciado.m),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => VetcatMensaje(
                textoDelPortal(e),
                alReintentar: () =>
                    ref.invalidate(carnetDeMiMascotaProvider(mascotaId)),
              ),
              data: (dosis) {
                if (dosis.isEmpty) {
                  return const Text('Aún no hay vacunas registradas');
                }
                // El backend entrega el carnet agrupado por vacuna y, dentro de
                // cada grupo, de la aplicación más reciente a la más antigua
                // (fecha e id descendentes), así que la primera fila de cada
                // vacunaId es la dosis vigente (POR-003).
                final vigentes = <int>{};
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final d in dosis)
                      _TarjetaDeDosis(d, vigente: vigentes.add(d.vacunaId)),
                  ],
                );
              },
            ),
      ],
    );
  }
}

class _TarjetaDeDosis extends StatelessWidget {
  const _TarjetaDeDosis(this.dosis, {required this.vigente});

  final CarnetVacunaResponse dosis;

  /// La aplicación más reciente de su vacuna: solo ella lleva etiqueta y
  /// muestra su próxima dosis; las anteriores ya fueron superadas.
  final bool vigente;

  @override
  Widget build(BuildContext context) {
    final d = dosis;
    final tema = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(VetcatEspaciado.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(d.vacunaNombre, style: tema.titleSmall)),
                const SizedBox(width: VetcatEspaciado.s),
                if (vigente)
                  d.vencida
                      ? const _Etiqueta(
                          'Vencida',
                          fondo: VetcatColores.error,
                          colorDelTexto: VetcatColores.sobreEstado,
                        )
                      : const _Etiqueta(
                          'Próxima',
                          fondo: VetcatColores.suave,
                          colorDelTexto: VetcatColores.principalOscuro,
                        ),
              ],
            ),
            const SizedBox(height: VetcatEspaciado.s),
            Text('Aplicada: ${_fecha(d.fechaAplicacion)}'),
            if (vigente) Text('Próxima dosis: ${_fecha(d.proximaDosis)}'),
          ],
        ),
      ),
    );
  }
}

/// Etiqueta corta de estado; los colores llegan de los tokens, nunca escritos.
class _Etiqueta extends StatelessWidget {
  const _Etiqueta(
    this.texto, {
    required this.fondo,
    required this.colorDelTexto,
  });

  final String texto;
  final Color fondo;
  final Color colorDelTexto;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: VetcatEspaciado.s,
      vertical: VetcatEspaciado.xs,
    ),
    decoration: BoxDecoration(
      color: fondo,
      borderRadius: BorderRadius.circular(VetcatRadios.pildora),
    ),
    child: Text(
      texto,
      style: Theme.of(context).textTheme.labelMedium
          ?.copyWith(color: colorDelTexto),
    ),
  );
}
