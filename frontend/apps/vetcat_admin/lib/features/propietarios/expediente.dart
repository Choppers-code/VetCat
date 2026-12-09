import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/proveedores.dart';
import '../../datos/repositorio_de_expediente.dart';
import '../../navegacion/destinos.dart';
import '../../sesion/controlador_de_sesion.dart';
import 'propietarios.dart';

/// Página del historial de una mascota: `(mascotaId, pagina)`.
final historialProvider = FutureProvider.autoDispose
    .family<Pagina<ConsultaResumenResponse>, (int, int)>((ref, clave) {
      ref.watch(clinicaActivaProvider);
      final (mascotaId, pagina) = clave;
      return ref
          .watch(repositorioDeExpedienteProvider)
          .historial(mascotaId, pagina);
    });

final consultaProvider = FutureProvider.autoDispose
    .family<ConsultaResponse, int>((ref, id) {
      ref.watch(clinicaActivaProvider);
      return ref.watch(repositorioDeExpedienteProvider).consulta(id);
    });

typedef Carnet = ({
  List<VacunaAplicada> aplicaciones,
  Map<int, String> nombres,
});

/// El carnet con los nombres del catálogo. Si el catálogo falla, el carnet se
/// muestra igual, con el número de cada vacuna.
final carnetProvider = FutureProvider.autoDispose.family<Carnet, int>((
  ref,
  mascotaId,
) async {
  ref.watch(clinicaActivaProvider);
  final repositorio = ref.watch(repositorioDeExpedienteProvider);
  final aplicaciones = await repositorio.carnet(mascotaId);
  var nombres = const <int, String>{};
  if (aplicaciones.isNotEmpty) {
    try {
      final estado = ref.read(sesionProvider);
      nombres = await repositorio.nombresDeVacunas(
        incluirInactivas: estado is ConSesion && estado.esAdminDeClinica,
      );
    } on Object {
      // Solo se pierden los nombres.
    }
  }
  return (aplicaciones: aplicaciones, nombres: nombres);
});

String _dosCifras(int n) => n.toString().padLeft(2, '0');

/// Instante del backend en la hora del navegador, como las citas.
String _momento(DateTime instante) {
  final d = instante.toLocal();
  return '${_dosCifras(d.day)}/${_dosCifras(d.month)}/${d.year} '
      '${_dosCifras(d.hour)}:${_dosCifras(d.minute)}';
}

/// Historial clínico y carnet de vacunas de una mascota (EXP-007, EXP-008,
/// VAC-005). Administrador y veterinario: la recepción no ve datos clínicos.
class PantallaDeExpediente extends ConsumerWidget {
  const PantallaDeExpediente({
    required this.propietarioId,
    required this.mascotaId,
    super.key,
  });

  final int propietarioId;
  final int mascotaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ficha = ref.watch(fichaDePropietarioProvider(propietarioId)).value;
    final mascota = ficha?.mascotas.where((m) => m.id == mascotaId).firstOrNull;
    return DefaultTabController(
      length: 2,
      child: Padding(
        padding: const EdgeInsets.all(VetcatEspaciado.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 240,
              child: TextButton.icon(
                onPressed: () => context.go(Rutas.propietario(propietarioId)),
                icon: const Icon(Icons.arrow_back),
                label: Text(ficha?.nombre ?? 'Propietario'),
              ),
            ),
            const SizedBox(height: VetcatEspaciado.s),
            Text(
              'Expediente de ${mascota?.nombre ?? 'la mascota $mascotaId'}',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: VetcatEspaciado.s),
            const TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                Tab(text: 'Historial clínico'),
                Tab(text: 'Carnet de vacunas'),
              ],
            ),
            const SizedBox(height: VetcatEspaciado.m),
            Expanded(
              child: TabBarView(
                children: [
                  _Historial(mascotaId: mascotaId),
                  _Carnet(mascotaId: mascotaId),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Historial extends ConsumerStatefulWidget {
  const _Historial({required this.mascotaId});

  final int mascotaId;

  @override
  ConsumerState<_Historial> createState() => _HistorialState();
}

class _HistorialState extends ConsumerState<_Historial> {
  int _pagina = 0;

  @override
  Widget build(BuildContext context) {
    final clave = (widget.mascotaId, _pagina);
    return ref
        .watch(historialProvider(clave))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => VetcatMensaje(
            mensajeDeError(error),
            alReintentar: () => ref.invalidate(historialProvider(clave)),
          ),
          data: (pagina) {
            if (pagina.total == 0) {
              return const VetcatMensaje('Sin consultas registradas.');
            }
            final paginas = (pagina.total / consultasPorPagina).ceil();
            return ListView(
              children: [
                const Text('La más reciente primero.'),
                const SizedBox(height: VetcatEspaciado.s),
                for (final consulta in pagina.contenido)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.medical_information_outlined),
                      title: Text(
                        consulta.motivo?.trim().isNotEmpty ?? false
                            ? consulta.motivo!
                            : 'Sin motivo registrado',
                      ),
                      subtitle: Text(
                        [
                          _momento(consulta.abiertaEn),
                          if (consulta.diagnostico case final d?
                              when d.trim().isNotEmpty)
                            'Diagnóstico: $d',
                        ].join(' · '),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (_) => _DetalleDeConsulta(id: consulta.id),
                      ),
                    ),
                  ),
                if (paginas > 1)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: VetcatEspaciado.m,
                    children: [
                      SizedBox(
                        width: 130,
                        child: TextButton(
                          onPressed: _pagina == 0
                              ? null
                              : () => setState(() => _pagina--),
                          child: const Text('Anteriores'),
                        ),
                      ),
                      Text('Página ${_pagina + 1} de $paginas'),
                      SizedBox(
                        width: 130,
                        child: TextButton(
                          onPressed: _pagina + 1 >= paginas
                              ? null
                              : () => setState(() => _pagina++),
                          child: const Text('Siguientes'),
                        ),
                      ),
                    ],
                  ),
              ],
            );
          },
        );
  }
}

/// La consulta completa en su última versión (EXP-008), solo lectura.
class _DetalleDeConsulta extends ConsumerWidget {
  const _DetalleDeConsulta({required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final consulta = ref.watch(consultaProvider(id));
    return AlertDialog(
      title: const Text('Consulta'),
      content: SizedBox(
        width: 560,
        child: consulta.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(VetcatEspaciado.l),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => Text(mensajeDeError(error)),
          data: (c) => SingleChildScrollView(child: _Contenido(consulta: c)),
        ),
      ),
      actions: [
        SizedBox(
          width: 120,
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cerrar'),
          ),
        ),
      ],
    );
  }
}

class _Contenido extends StatelessWidget {
  const _Contenido({required this.consulta});

  final ConsultaResponse consulta;

  @override
  Widget build(BuildContext context) {
    final v = consulta.version;
    final titulo = Theme.of(context).textTheme.titleSmall;
    Widget seccion(String nombre, List<String> lineas) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(nombre, style: titulo),
        for (final linea in lineas) Text(linea),
      ],
    );
    final cerrada = consulta.cerradaEn;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: VetcatEspaciado.s,
      children: [
        Text(
          [
            'Abierta el ${_momento(consulta.abiertaEn)}',
            if (consulta.estado == EstadoDeConsulta.cerrada)
              cerrada == null ? 'cerrada' : 'cerrada el ${_momento(cerrada)}'
            else
              'sigue abierta',
          ].join(' · '),
        ),
        if (v == null)
          const Text('La consulta aún no tiene contenido.')
        else ...[
          Text('Versión ${v.numero}'),
          if (v.motivo case final m?) seccion('Motivo', [m]),
          if (v.pesoKg != null || v.temperaturaC != null)
            seccion('Signos', [
              if (v.pesoKg case final p?) 'Peso: $p kg',
              if (v.temperaturaC case final t?) 'Temperatura: $t °C',
            ]),
          if (v.anamnesis case final a?) seccion('Anamnesis', [a]),
          if (v.exploracion case final e?) seccion('Exploración', [e]),
          if (v.diagnosticos.isNotEmpty)
            seccion('Diagnósticos', v.diagnosticos),
          if (v.tratamientos.isNotEmpty)
            seccion('Tratamientos', v.tratamientos),
          if (v.medicamentos.isNotEmpty)
            seccion('Medicamentos', [
              for (final m in v.medicamentos)
                [
                  m.nombre,
                  m.dosis,
                  m.frecuencia,
                  m.duracion,
                  ?m.indicaciones,
                ].join(' · '),
            ]),
          if (v.notas.isNotEmpty) seccion('Notas', v.notas),
        ],
      ],
    );
  }
}

class _Carnet extends ConsumerWidget {
  const _Carnet({required this.mascotaId});

  final int mascotaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(carnetProvider(mascotaId))
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => VetcatMensaje(
          mensajeDeError(error),
          alReintentar: () => ref.invalidate(carnetProvider(mascotaId)),
        ),
        data: (carnet) {
          if (carnet.aplicaciones.isEmpty) {
            return const VetcatMensaje('Sin vacunas aplicadas.');
          }
          return ListView(
            children: [
              for (final a in carnet.aplicaciones)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.vaccines_outlined),
                    title: Text(
                      carnet.nombres[a.vacunaId] ?? 'Vacuna ${a.vacunaId}',
                    ),
                    subtitle: Text(
                      [
                        'Aplicada el ${fechaCorta(a.fechaAplicacion)}',
                        if (a.proximaDosis case final p?)
                          'próxima dosis ${fechaCorta(p)}'
                              '${a.proximaDosisAjustada ? ' (ajustada)' : ''}',
                        if (a.lote case final l? when l.trim().isNotEmpty)
                          'lote $l',
                        if (a.observaciones case final o?
                            when o.trim().isNotEmpty)
                          o,
                      ].join(' · '),
                    ),
                  ),
                ),
            ],
          );
        },
      );
}
