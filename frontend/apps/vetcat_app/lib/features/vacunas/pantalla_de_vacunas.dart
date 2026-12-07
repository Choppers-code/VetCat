import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../navegacion/destinos.dart';
import '../agenda/repositorio_de_solicitudes.dart';
import '../expediente/repositorio_de_expediente.dart';
import 'formulario_de_vacuna.dart';
import 'repositorio_de_alertas.dart';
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

String _dosCifras(int n) => n.toString().padLeft(2, '0');

/// Cuándo toca la dosis, en palabras: el estado se lee sin depender del color.
String cuandoToca(AlertaDeVacuna a) {
  final d = a.diasRestantes;
  if (a.vencida) {
    final atraso = -d;
    return atraso <= 1 ? 'Vencida hace 1 día' : 'Vencida hace $atraso días';
  }
  return switch (d) {
    <= 0 => 'Hoy',
    1 => 'Mañana',
    _ => 'En $d días',
  };
}

/// Alertas de dosis (VAC-007) para quien las recibe y, debajo, el catálogo de
/// vacunas de la clínica: nombre, especie e intervalo entre dosis.
class PantallaDeVacunas extends ConsumerWidget {
  const PantallaDeVacunas({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roles = ref.watch(rolesProvider);
    final puedeEditar = puedeMantenerVacunas(roles);
    final titulo = Theme.of(context).textTheme.titleLarge;
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          ref
            ..invalidate(alertasDeVacunasProvider)
            ..invalidate(catalogoDeVacunasProvider);
        },
        child: ListView(
          padding: const EdgeInsets.all(VetcatEspaciado.m),
          children: [
            if (leeAlertasDeVacunas(roles)) ...[
              Semantics(
                header: true,
                child: Text('Dosis por aplicar', style: titulo),
              ),
              const SizedBox(height: VetcatEspaciado.s),
              const _Alertas(),
              const SizedBox(height: VetcatEspaciado.l),
            ],
            Semantics(
              header: true,
              child: Text('Catálogo de vacunas', style: titulo),
            ),
            const SizedBox(height: VetcatEspaciado.s),
            _Catalogo(puedeEditar: puedeEditar),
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

class _Alertas extends ConsumerWidget {
  const _Alertas();

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(alertasDeVacunasProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => VetcatMensaje(
          textoDeSolicitud(e),
          alReintentar: () => ref.invalidate(alertasDeVacunasProvider),
        ),
        data: (alertas) => alertas.isEmpty
            ? const Text('No hay dosis vencidas ni próximas.')
            : Column(children: [for (final a in alertas) _Alerta(a)]),
      );
}

class _Alerta extends StatelessWidget {
  const _Alerta(this.a);

  final AlertaDeVacuna a;

  @override
  Widget build(BuildContext context) {
    final color = a.vencida ? VetcatColores.error : VetcatColores.aviso;
    final f = a.proximaDosis;
    return Card(
      child: ListTile(
        leading: Icon(
          a.vencida ? Icons.warning_amber_rounded : Icons.schedule,
          color: color,
        ),
        title: Text('${a.mascotaNombre} · ${a.vacunaNombre}'),
        subtitle: Text(
          '${a.propietarioNombre} · '
          '${_dosCifras(f.day)}/${_dosCifras(f.month)}/${f.year}',
        ),
        trailing: Text(
          cuandoToca(a),
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: color,
            fontWeight: VetcatTipografia.pesoEnfasis,
          ),
        ),
        onTap: () => context.push(Rutas.mascota(a.mascotaId)),
      ),
    );
  }
}

class _Catalogo extends ConsumerWidget {
  const _Catalogo({required this.puedeEditar});

  final bool puedeEditar;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(catalogoDeVacunasProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => VetcatMensaje(
          textoDeSolicitud(e),
          alReintentar: () => ref.invalidate(catalogoDeVacunasProvider),
        ),
        data: (vacunas) => vacunas.isEmpty
            ? const VetcatMensaje('Aún no hay vacunas en el catálogo.')
            : Column(
                children: [
                  for (final v in vacunas)
                    Card(
                      child: ListTile(
                        title: Text(v.nombre),
                        subtitle: Text(_detalle(v)),
                        trailing: puedeEditar && v.id != null
                            ? const Icon(Icons.edit_outlined)
                            : null,
                        onTap: puedeEditar && v.id != null
                            ? () => abrirFormularioDeVacuna(context, vacuna: v)
                            : null,
                      ),
                    ),
                ],
              ),
      );
}
