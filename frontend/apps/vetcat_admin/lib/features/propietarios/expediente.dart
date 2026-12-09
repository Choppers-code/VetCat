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

/// Una consulta y la versión que se pide: `(consultaId, numero)`.
final versionesProvider = FutureProvider.autoDispose
    .family<List<ConsultaVersionResumenResponse>, int>((ref, id) {
      ref.watch(clinicaActivaProvider);
      return ref.watch(repositorioDeExpedienteProvider).versiones(id);
    });

final versionProvider = FutureProvider.autoDispose
    .family<ConsultaVersionResponse, (int, int)>((ref, clave) {
      ref.watch(clinicaActivaProvider);
      final (consultaId, numero) = clave;
      return ref
          .watch(repositorioDeExpedienteProvider)
          .version(consultaId, numero);
    });

/// Nombres de los veterinarios de la clínica, por identidad de Keycloak (las
/// consultas) y por `id` (el carnet). Si la lista falla, el expediente se
/// muestra igual, sin nombres: nunca se inventa uno.
typedef NombresDeVeterinarios = ({
  Map<String, String> porKeycloak,
  Map<int, String> porId,
});

final nombresDeVeterinariosProvider =
    FutureProvider.autoDispose<NombresDeVeterinarios>((ref) async {
      ref.watch(clinicaActivaProvider);
      try {
        final lista = await ref.watch(veterinariosProvider.future);
        final porKeycloak = <String, String>{};
        final porId = <int, String>{};
        for (final v in lista) {
          final nombre = v.nombre;
          if (nombre == null) continue;
          porId[v.id] = nombre;
          if (v.keycloakId.isNotEmpty) porKeycloak[v.keycloakId] = nombre;
        }
        return (porKeycloak: porKeycloak, porId: porId);
      } on Object {
        return (
          porKeycloak: const <String, String>{},
          porId: const <int, String>{},
        );
      }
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
    final nombres = ref.watch(nombresDeVeterinariosProvider).value;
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
                          ?nombres?.porKeycloak[consulta.veterinarioKeycloakId],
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

/// La consulta completa (EXP-008), solo lectura. Abre en la versión vigente y
/// deja ir a las anteriores (EXP-006, EXP-007).
class _DetalleDeConsulta extends ConsumerStatefulWidget {
  const _DetalleDeConsulta({required this.id});

  final int id;

  @override
  ConsumerState<_DetalleDeConsulta> createState() => _DetalleDeConsultaState();
}

class _DetalleDeConsultaState extends ConsumerState<_DetalleDeConsulta> {
  /// Versión elegida; nula es la vigente.
  int? _numero;

  @override
  Widget build(BuildContext context) {
    final consulta = ref.watch(consultaProvider(widget.id));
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
          data: (c) => SingleChildScrollView(child: _cuerpo(c)),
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

  Widget _cuerpo(ConsultaResponse c) {
    final vigente = c.version;
    final elegida = _numero != null && _numero != vigente?.numero
        ? ref.watch(versionProvider((widget.id, _numero!)))
        : null;
    final nombres = ref.watch(nombresDeVeterinariosProvider).value;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: VetcatEspaciado.s,
      children: [
        _Encabezado(consulta: c),
        _Versiones(
          consultaId: widget.id,
          elegida: _numero ?? vigente?.numero,
          alElegir: (n) => setState(() => _numero = n),
        ),
        if (elegida == null)
          _Contenido(version: vigente, nombres: nombres)
        else
          elegida.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(VetcatEspaciado.l),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => Text(mensajeDeError(error)),
            data: (v) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: VetcatEspaciado.s,
              children: [
                const Text(
                  'Versión anterior: ya no es la vigente.',
                  style: TextStyle(fontStyle: FontStyle.italic),
                ),
                _Contenido(version: v, nombres: nombres),
              ],
            ),
          ),
      ],
    );
  }
}

class _Encabezado extends StatelessWidget {
  const _Encabezado({required this.consulta});

  final ConsultaResponse consulta;

  @override
  Widget build(BuildContext context) {
    final cerrada = consulta.cerradaEn;
    return Text(
      [
        'Abierta el ${_momento(consulta.abiertaEn)}',
        if (consulta.estado == EstadoDeConsulta.cerrada)
          cerrada == null ? 'cerrada' : 'cerrada el ${_momento(cerrada)}'
        else
          'sigue abierta',
      ].join(' · '),
    );
  }
}

/// Las versiones de la consulta, de la más reciente a la más antigua. Si solo
/// hay una no se muestra nada; si no se pueden leer, la consulta sigue visible.
class _Versiones extends ConsumerWidget {
  const _Versiones({
    required this.consultaId,
    required this.elegida,
    required this.alElegir,
  });

  final int consultaId;
  final int? elegida;
  final ValueChanged<int> alElegir;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(versionesProvider(consultaId))
      .when(
        loading: () => const SizedBox.shrink(),
        error: (error, _) => const Text('No se pudieron leer las versiones.'),
        data: (versiones) {
          if (versiones.length < 2) return const SizedBox.shrink();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: VetcatEspaciado.xs,
            children: [
              Text('Versiones', style: Theme.of(context).textTheme.titleSmall),
              Wrap(
                spacing: VetcatEspaciado.s,
                children: [
                  for (final (i, v) in versiones.indexed)
                    ChoiceChip(
                      label: Text(
                        i == 0
                            ? 'Versión ${v.numero} (vigente)'
                            : 'Versión ${v.numero}',
                      ),
                      selected: v.numero == elegida,
                      onSelected: (_) => alElegir(v.numero),
                    ),
                ],
              ),
            ],
          );
        },
      );
}

class _Contenido extends StatelessWidget {
  const _Contenido({required this.version, required this.nombres});

  final ConsultaVersionResponse? version;
  final NombresDeVeterinarios? nombres;

  @override
  Widget build(BuildContext context) {
    final v = version;
    final titulo = Theme.of(context).textTheme.titleSmall;
    Widget seccion(String nombre, List<String> lineas) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(nombre, style: titulo),
        for (final linea in lineas) Text(linea),
      ],
    );
    if (v == null) return const Text('La consulta aún no tiene contenido.');
    final creada = v.creadaEn;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: VetcatEspaciado.s,
      children: [
        Text(
          [
            'Versión ${v.numero}',
            if (creada != null) _momento(creada),
            ?nombres?.porKeycloak[v.autorKeycloakId],
          ].join(' · '),
        ),
        if (v.motivo case final m?) seccion('Motivo', [m]),
        if (v.pesoKg != null || v.temperaturaC != null)
          seccion('Signos', [
            if (v.pesoKg case final p?) 'Peso: $p kg',
            if (v.temperaturaC case final t?) 'Temperatura: $t °C',
          ]),
        if (v.anamnesis case final a?) seccion('Anamnesis', [a]),
        if (v.exploracion case final e?) seccion('Exploración', [e]),
        if (v.diagnosticos.isNotEmpty) seccion('Diagnósticos', v.diagnosticos),
        if (v.tratamientos.isNotEmpty) seccion('Tratamientos', v.tratamientos),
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
    );
  }
}

class _Carnet extends ConsumerWidget {
  const _Carnet({required this.mascotaId});

  final int mascotaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nombres = ref.watch(nombresDeVeterinariosProvider).value;
    return ref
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
                          ?nombres?.porId[a.veterinarioId],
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
}
