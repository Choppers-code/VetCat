import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../agenda/repositorio_de_solicitudes.dart';
import '../expediente/repositorio_de_expediente.dart';
import 'formulario_de_vacuna.dart';
import 'repositorio_de_vacunas.dart';

/// Si el usuario puede crear y editar vacunas (VAC-001). El backend lo vuelve
/// a comprobar; esto solo decide qué botones se ven.
bool puedeMantenerVacunas(List<String> roles) =>
    roles.contains('veterinario') || roles.contains('clinica_admin');

String _dias(int n) => n == 1 ? 'cada día' : 'cada $n días';

/// Especie y, si el rol los recibe, el intervalo y la existencia.
String _detalle(VacunaDelCatalogo v) => [
  v.especie.etiqueta,
  if (v.intervaloDias != null) _dias(v.intervaloDias!),
  if (v.existencia != null) 'existencia ${v.existencia}',
].join(' · ');

/// Catálogo de vacunas de la clínica: nombre, especie e intervalo entre dosis.
class PantallaDeVacunas extends ConsumerWidget {
  const PantallaDeVacunas({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final puedeEditar = puedeMantenerVacunas(ref.watch(rolesProvider));
    return Scaffold(
      body: ref
          .watch(catalogoDeVacunasProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => VetcatMensaje(
              textoDeSolicitud(e),
              alReintentar: () => ref.invalidate(catalogoDeVacunasProvider),
            ),
            data: (vacunas) => vacunas.isEmpty
                ? const VetcatMensaje('Aún no hay vacunas en el catálogo.')
                : ListView(
                    padding: const EdgeInsets.all(VetcatEspaciado.m),
                    children: [
                      Text(
                        'Catálogo de vacunas',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: VetcatEspaciado.s),
                      for (final v in vacunas)
                        Card(
                          child: ListTile(
                            title: Text(v.nombre),
                            subtitle: Text(_detalle(v)),
                            trailing: puedeEditar && v.id != null
                                ? const Icon(Icons.edit_outlined)
                                : null,
                            onTap: puedeEditar && v.id != null
                                ? () => abrirFormularioDeVacuna(
                                    context,
                                    vacuna: v,
                                  )
                                : null,
                          ),
                        ),
                    ],
                  ),
          ),
      floatingActionButton: puedeEditar
          ? FloatingActionButton.extended(
              onPressed: () => abrirFormularioDeVacuna(context),
              icon: const Icon(Icons.add),
              label: const Text('Nueva vacuna'),
            )
          : null,
    );
  }
}
