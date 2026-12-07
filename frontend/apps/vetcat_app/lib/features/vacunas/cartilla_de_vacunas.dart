import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../agenda/repositorio_de_agenda.dart';
import '../agenda/repositorio_de_solicitudes.dart';
import '../expediente/repositorio_de_expediente.dart';
import 'formulario_de_aplicacion.dart';
import 'repositorio_de_aplicaciones.dart';
import 'repositorio_de_vacunas.dart';

String _dosCifras(int n) => n.toString().padLeft(2, '0');

String fechaCorta(DateTime d) =>
    '${_dosCifras(d.day)}/${_dosCifras(d.month)}/${d.year}';

/// Aplicar y corregir son solo del veterinario (VAC-002); el administrador
/// lee la cartilla. El backend lo vuelve a comprobar.
bool puedeAplicarVacunas(List<String> roles) => roles.contains('veterinario');

/// Si la dosis ya debía ponerse: anterior a hoy, contando solo la fecha.
bool vencida(DateTime proximaDosis, DateTime ahora) =>
    proximaDosis.isBefore(DateTime(ahora.year, ahora.month, ahora.day));

/// Agrupa por vacuna conservando el orden del backend: la aplicación más
/// reciente primero en cada grupo.
List<List<VacunaAplicada>> agruparPorVacuna(List<VacunaAplicada> cartilla) {
  final grupos = <int, List<VacunaAplicada>>{};
  for (final a in cartilla) {
    (grupos[a.vacunaId] ??= []).add(a);
  }
  return grupos.values.toList();
}

/// Cartilla de vacunación de una mascota (VAC-005), con el botón para aplicar
/// una vacuna si quien la ve es veterinario.
class CartillaDeVacunas extends ConsumerWidget {
  const CartillaDeVacunas({required this.mascota, super.key});

  final MascotaResponse mascota;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final aplica =
        puedeAplicarVacunas(ref.watch(rolesProvider)) && mascota.activo;
    final cartilla = ref.watch(cartillaProvider(mascota.id));
    return ListView(
      padding: const EdgeInsets.all(VetcatEspaciado.m),
      children: [
        if (aplica) ...[
          FilledButton.icon(
            onPressed: () =>
                abrirFormularioDeAplicacion(context, mascota: mascota),
            icon: const Icon(Icons.vaccines),
            label: const Text('Aplicar vacuna'),
          ),
          const SizedBox(height: VetcatEspaciado.m),
        ],
        ...cartilla.when(
          loading: () => const [Center(child: CircularProgressIndicator())],
          error: (e, _) => [
            VetcatMensaje(
              textoDeSolicitud(e),
              alReintentar: () => ref.invalidate(cartillaProvider(mascota.id)),
            ),
          ],
          data: (lista) => lista.isEmpty
              ? const [VetcatMensaje('Aún no tiene vacunas registradas.')]
              : [
                  for (final grupo in agruparPorVacuna(lista))
                    _Grupo(grupo, mascota: mascota, corrige: aplica),
                ],
        ),
      ],
    );
  }
}

class _Grupo extends ConsumerWidget {
  const _Grupo(
    this.aplicaciones, {
    required this.mascota,
    required this.corrige,
  });

  final List<VacunaAplicada> aplicaciones;
  final MascotaResponse mascota;
  final bool corrige;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vacunaId = aplicaciones.first.vacunaId;
    // Solo las activas vienen en el catálogo; sin nombre, no se inventa uno.
    final nombre = ref
        .watch(catalogoDeVacunasProvider)
        .value
        ?.where((v) => v.id == vacunaId)
        .firstOrNull
        ?.nombre;
    final ahora = ref.watch(ahoraProvider);
    final textos = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: VetcatEspaciado.s),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: VetcatEspaciado.s),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: VetcatEspaciado.m,
              ),
              child: Text(
                nombre ?? 'Vacuna sin nombre disponible',
                style: textos.titleMedium?.copyWith(
                  fontWeight: VetcatTipografia.pesoEnfasis,
                ),
              ),
            ),
            for (final (i, a) in aplicaciones.indexed)
              _Aplicacion(
                a,
                // Solo la más reciente marca la dosis que falta.
                vencida: i == 0 && vencida(a.proximaDosis, ahora),
                alTocar: corrige
                    ? () => abrirFormularioDeAplicacion(
                        context,
                        mascota: mascota,
                        original: a,
                        nombre: nombre,
                      )
                    : null,
              ),
          ],
        ),
      ),
    );
  }
}

class _Aplicacion extends StatelessWidget {
  const _Aplicacion(this.a, {required this.vencida, this.alTocar});

  final VacunaAplicada a;
  final bool vencida;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final detalle = [
      'Próxima dosis: ${fechaCorta(a.proximaDosis)}'
          '${a.proximaDosisAjustada ? ' (ajustada)' : ''}',
      if (a.lote != null) 'Lote ${a.lote}',
      ?a.observaciones,
    ];
    return ListTile(
      onTap: alTocar,
      title: Text('Aplicada el ${fechaCorta(a.fechaAplicacion)}'),
      subtitle: Text(detalle.join('\n')),
      isThreeLine: detalle.length > 1,
      trailing: vencida
          ? Text(
              'Vencida',
              style: textos.labelLarge?.copyWith(
                color: VetcatColores.error,
                fontWeight: VetcatTipografia.pesoEnfasis,
              ),
            )
          : alTocar == null
          ? null
          : const Icon(Icons.edit_outlined),
    );
  }
}
