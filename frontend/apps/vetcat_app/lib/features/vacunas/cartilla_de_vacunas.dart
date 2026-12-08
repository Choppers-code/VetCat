import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../expediente/repositorio_de_expediente.dart';
import 'formulario_de_aplicacion.dart';
import 'repositorio_de_vacunas.dart';
import 'textos_de_vacunas.dart';

/// Roles que leen la cartilla (VAC-005). La recepción no ve datos clínicos.
const rolesQueLeenLaCartilla = {'veterinario', 'clinica_admin'};

/// Solo el veterinario aplica y corrige (VAC-002 a VAC-004).
const rolQueAplicaVacunas = 'veterinario';

/// Aplicaciones de una misma vacuna, la más reciente primero.
class GrupoDeVacunas {
  const GrupoDeVacunas(this.vacunaId, this.aplicaciones);

  final int vacunaId;
  final List<VacunaAplicada> aplicaciones;

  VacunaAplicada get ultima => aplicaciones.first;
}

/// Agrupa por vacuna (VAC-005): dentro de cada grupo, de la más reciente a la
/// más antigua, y los grupos por su aplicación más reciente.
List<GrupoDeVacunas> agruparPorVacuna(Iterable<VacunaAplicada> aplicaciones) {
  final porVacuna = <int, List<VacunaAplicada>>{};
  for (final a in aplicaciones) {
    porVacuna.putIfAbsent(a.vacunaId, () => []).add(a);
  }
  final grupos = [
    for (final e in porVacuna.entries)
      GrupoDeVacunas(e.key, e.value..sort(_laMasRecientePrimero)),
  ];
  grupos.sort((a, b) => _laMasRecientePrimero(a.ultima, b.ultima));
  return grupos;
}

int _laMasRecientePrimero(VacunaAplicada a, VacunaAplicada b) {
  final porFecha = b.fechaAplicacion.compareTo(a.fechaAplicacion);
  return porFecha != 0 ? porFecha : b.id.compareTo(a.id);
}

DateTime _soloFecha(DateTime f) => DateTime(f.year, f.month, f.day);

/// `true` si la próxima dosis ya pasó; se compara por día, en hora local.
bool estaVencida(VacunaAplicada a, DateTime hoy) =>
    _soloFecha(a.proximaDosis).isBefore(_soloFecha(hoy));

/// Cartilla de vacunación de una mascota (VAC-005) con el alta y la
/// corrección para el veterinario. `clinica_admin` solo lee y la recepción
/// no llega aquí: el backend rechaza igual lo que no toca.
class CartillaDeVacunas extends ConsumerWidget {
  const CartillaDeVacunas({
    required this.mascotaId,
    required this.especie,
    this.hoy,
    super.key,
  });

  final int mascotaId;
  final Especie especie;

  /// Fecha de referencia para marcar vencidas; las pruebas la fijan.
  final DateTime? hoy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roles = ref.watch(rolesProvider);
    final puedeAplicar = roles.contains(rolQueAplicaVacunas);
    // Sin catálogo no hay nombres: un fallo se dice, no se pinta «Vacuna #id».
    final estadoDelCatalogo = ref.watch(catalogoDeVacunasProvider);
    final catalogo = estadoDelCatalogo.value ?? const <VacunaDelCatalogo>[];
    final referencia = hoy ?? DateTime.now();
    return Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: VetcatEspaciado.s,
            runSpacing: VetcatEspaciado.s,
            children: [
              Text(
                'Cartilla de vacunación',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (puedeAplicar)
                FilledButton.icon(
                  onPressed: () => abrirFormularioDeAplicacion(
                    context,
                    mascotaId: mascotaId,
                    especie: especie,
                  ),
                  icon: const Icon(Icons.vaccines_outlined),
                  label: const Text('Aplicar vacuna'),
                ),
            ],
          ),
          const SizedBox(height: VetcatEspaciado.s),
          Expanded(
            child: switch (estadoDelCatalogo) {
              AsyncValue(hasValue: false, hasError: true) => VetcatMensaje(
                mensajeSinCatalogo,
                alReintentar: () => ref.invalidate(catalogoDeVacunasProvider),
              ),
              AsyncValue(hasValue: false) => const Center(
                child: CircularProgressIndicator(),
              ),
              _ =>
                ref
                    .watch(cartillaDeVacunasProvider(mascotaId))
                    .when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (e, _) => VetcatMensaje(
                        textoDeErrorDeVacuna(e),
                        alReintentar: () => ref.invalidate(
                          cartillaDeVacunasProvider(mascotaId),
                        ),
                      ),
                      data: (aplicaciones) => aplicaciones.isEmpty
                          ? const VetcatMensaje('Aún no hay vacunas aplicadas.')
                          : ListView(
                              children: [
                                for (final grupo in agruparPorVacuna(
                                  aplicaciones,
                                ))
                                  _Grupo(
                                    grupo: grupo,
                                    especie: especie,
                                    catalogo: catalogo,
                                    puedeCorregir: puedeAplicar,
                                    hoy: referencia,
                                  ),
                              ],
                            ),
                    ),
            },
          ),
        ],
      ),
    );
  }
}

class _Grupo extends StatelessWidget {
  const _Grupo({
    required this.grupo,
    required this.especie,
    required this.catalogo,
    required this.puedeCorregir,
    required this.hoy,
  });

  final GrupoDeVacunas grupo;
  final Especie especie;
  final List<VacunaDelCatalogo> catalogo;
  final bool puedeCorregir;
  final DateTime hoy;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            nombreDeVacuna(grupo.vacunaId, catalogo),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          for (final a in grupo.aplicaciones)
            _Aplicacion(
              aplicacion: a,
              especie: especie,
              puedeCorregir: puedeCorregir,
              hoy: hoy,
            ),
        ],
      ),
    ),
  );
}

class _Aplicacion extends StatelessWidget {
  const _Aplicacion({
    required this.aplicacion,
    required this.especie,
    required this.puedeCorregir,
    required this.hoy,
  });

  final VacunaAplicada aplicacion;
  final Especie especie;
  final bool puedeCorregir;
  final DateTime hoy;

  @override
  Widget build(BuildContext context) {
    final a = aplicacion;
    final vencida = estaVencida(a, hoy);
    return Padding(
      padding: const EdgeInsets.only(top: VetcatEspaciado.s),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Aplicada: ${fechaCorta(a.fechaAplicacion)}'),
                if (a.lote != null) Text('Lote: ${a.lote}'),
                if (a.observaciones != null) Text(a.observaciones!),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: VetcatEspaciado.s,
                  children: [
                    Text('Próxima dosis: ${fechaCorta(a.proximaDosis)}'),
                    if (a.proximaDosisAjustada) const Text('(ajustada a mano)'),
                    if (vencida)
                      Text(
                        'Vencida',
                        style: TextStyle(
                          color: VetcatColores.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (puedeCorregir)
            IconButton(
              tooltip: 'Corregir aplicación',
              onPressed: () => abrirFormularioDeAplicacion(
                context,
                mascotaId: a.mascotaId,
                especie: especie,
                aplicacion: a,
              ),
              icon: const Icon(Icons.edit_outlined),
            ),
        ],
      ),
    );
  }
}
