import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_inventario.dart';
import '../../datos/proveedores.dart';
import '../../datos/repositorio_de_vacunas.dart';
import '../../navegacion/destinos.dart';
import '../../sesion/controlador_de_sesion.dart';
import '../comunes.dart';

final catalogoDeVacunasProvider =
    FutureProvider.autoDispose<List<VacunaDelCatalogo>>((ref) {
      ref.watch(clinicaActivaProvider);
      return ref.watch(repositorioDeVacunasProvider).catalogo();
    });

final alertasDeVacunasProvider =
    FutureProvider.autoDispose<List<AlertaDeVacuna>>((ref) {
      ref.watch(clinicaActivaProvider);
      return ref.watch(repositorioDeVacunasProvider).alertas();
    });

/// Conceptos para cobrar una vacuna; vacío si el plan no incluye `ventas`.
final conceptosParaVacunasProvider =
    FutureProvider.autoDispose<List<ConceptoDeCaja>>((ref) {
      ref.watch(clinicaActivaProvider);
      final estado = ref.watch(sesionProvider);
      if (estado is! ConSesion || !estado.funciones.contains('ventas')) {
        return const [];
      }
      return ref.watch(repositorioDeVacunasProvider).conceptos();
    });

/// Catálogo de vacunas y alertas de dosis (VAC-001, VAC-007) para el
/// administrador de la clínica. El backend vuelve a decidir en cada petición.
class PantallaDeVacunas extends StatelessWidget {
  const PantallaDeVacunas({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Vacunas', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: VetcatEspaciado.s),
          const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Catálogo'),
              Tab(text: 'Alertas'),
            ],
          ),
          const SizedBox(height: VetcatEspaciado.m),
          const Expanded(
            child: TabBarView(children: [_Catalogo(), _Alertas()]),
          ),
        ],
      ),
    ),
  );
}

class _Catalogo extends ConsumerWidget {
  const _Catalogo();

  Future<void> _abrir(
    BuildContext context,
    WidgetRef ref, {
    VacunaDelCatalogo? original,
  }) async {
    final guardada = await showDialog<VacunaDelCatalogo>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DialogoDeVacuna(original: original),
    );
    if (guardada == null || !context.mounted) return;
    ref.invalidate(catalogoDeVacunasProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          original == null
              ? '${guardada.nombre} agregada al catálogo.'
              : 'Datos de ${guardada.nombre} guardados.',
        ),
      ),
    );
  }

  /// Activa o desactiva conservando el resto, concepto incluido.
  Future<void> _cambiarActivo(
    BuildContext context,
    WidgetRef ref,
    VacunaDelCatalogo vacuna,
  ) async {
    final mensajero = ScaffoldMessenger.of(context);
    final (id, intervalo) = (vacuna.id, vacuna.intervaloDias);
    if (id == null || intervalo == null) return;
    if (vacuna.activo && !await _confirmarDesactivar(context, vacuna)) return;
    try {
      final guardada = await ref
          .read(repositorioDeVacunasProvider)
          .editar(
            id,
            VacunaCatalogoRequest(
              nombre: vacuna.nombre,
              especie: vacuna.especie,
              intervaloDias: intervalo,
              activo: !vacuna.activo,
              conceptoId: vacuna.conceptoId,
            ),
          );
      ref.invalidate(catalogoDeVacunasProvider);
      mensajero.showSnackBar(
        SnackBar(
          content: Text(
            '${guardada.nombre} ${guardada.activo ? 'activada' : 'desactivada'}.',
          ),
        ),
      );
    } on Object catch (error) {
      mensajero.showSnackBar(SnackBar(content: Text(mensajeDeError(error))));
    }
  }

  /// Hoy el backend solo lista las vacunas activas: una desactivada sale del
  /// catálogo y ya no se puede reactivar desde aquí. Se avisa antes.
  Future<bool> _confirmarDesactivar(
    BuildContext context,
    VacunaDelCatalogo vacuna,
  ) async {
    final acepta = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: Text('¿Desactivar ${vacuna.nombre}?'),
        content: const SizedBox(
          width: 420,
          child: Text(
            'Dejará de ofrecerse al aplicar vacunas y saldrá de esta lista. '
            'Las dosis ya registradas se conservan. Por ahora no se puede '
            'volver a activar desde la consola.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contexto, false),
            child: const Text('Cancelar'),
          ),
          SizedBox(
            width: 140,
            child: FilledButton(
              onPressed: () => Navigator.pop(contexto, true),
              child: const Text('Desactivar'),
            ),
          ),
        ],
      ),
    );
    return acepta ?? false;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogo = ref.watch(catalogoDeVacunasProvider);
    final conceptos = {
      for (final concepto
          in ref.watch(conceptosParaVacunasProvider).value ??
              const <ConceptoDeCaja>[])
        concepto.id: concepto.nombre,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Las vacunas inactivas no se ofrecen al aplicar, pero sus '
                'dosis ya registradas se conservan.',
              ),
            ),
            SizedBox(
              width: 180,
              child: FilledButton.icon(
                onPressed: () => _abrir(context, ref),
                icon: const Icon(Icons.add),
                label: const Text('Nueva vacuna'),
              ),
            ),
          ],
        ),
        const SizedBox(height: VetcatEspaciado.m),
        Expanded(
          child: catalogo.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => VetcatMensaje(
              mensajeDeError(error),
              alReintentar: () => ref.invalidate(catalogoDeVacunasProvider),
            ),
            data: (vacunas) {
              if (vacunas.isEmpty) {
                return const VetcatMensaje(
                  'El catálogo está vacío. Agrega la primera vacuna.',
                );
              }
              return ListView(
                children: [
                  for (final vacuna in vacunas)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.vaccines_outlined),
                        title: Row(
                          spacing: VetcatEspaciado.s,
                          children: [
                            Flexible(child: Text(vacuna.nombre)),
                            EtiquetaDeEstado(
                              vacuna.activo ? 'ACTIVA' : 'INACTIVA',
                              tono: vacuna.activo
                                  ? TonoDeEstado.bueno
                                  : TonoDeEstado.neutro,
                            ),
                          ],
                        ),
                        subtitle: Text(
                          [
                            vacuna.especie.etiqueta,
                            if (vacuna.intervaloDias case final dias?)
                              'cada $dias días',
                            if (vacuna.conceptoId case final id?)
                              'se cobra como ${conceptos[id] ?? 'concepto $id'}',
                          ].join(' · '),
                        ),
                        // Sin `id` (respuesta de recepción) no se edita.
                        trailing: vacuna.id == null
                            ? null
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 110,
                                    child: TextButton(
                                      onPressed: () => _abrir(
                                        context,
                                        ref,
                                        original: vacuna,
                                      ),
                                      child: const Text('Editar'),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 120,
                                    child: TextButton(
                                      onPressed: () =>
                                          _cambiarActivo(context, ref, vacuna),
                                      child: Text(
                                        vacuna.activo
                                            ? 'Desactivar'
                                            : 'Activar',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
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
        error: (error, _) => VetcatMensaje(
          mensajeDeError(error),
          alReintentar: () => ref.invalidate(alertasDeVacunasProvider),
        ),
        data: (alertas) {
          if (alertas.isEmpty) {
            return const VetcatMensaje('No hay dosis vencidas ni por vencer.');
          }
          // El backend ya las ordena: se separan sin reordenar (VAC-007).
          final vencidas = [
            for (final a in alertas)
              if (a.estado == EstadoDeAlerta.vencida) a,
          ];
          final proximas = [
            for (final a in alertas)
              if (a.estado == EstadoDeAlerta.proxima) a,
          ];
          final titulo = Theme.of(context).textTheme.titleMedium;
          return ListView(
            children: [
              const Text('La más antigua primero.'),
              for (final (nombre, grupo) in [
                ('Vencidas', vencidas),
                ('Próximas', proximas),
              ])
                if (grupo.isNotEmpty) ...[
                  const SizedBox(height: VetcatEspaciado.m),
                  Text('$nombre (${grupo.length})', style: titulo),
                  const SizedBox(height: VetcatEspaciado.s),
                  for (final alerta in grupo) _TarjetaDeAlerta(alerta),
                ],
            ],
          );
        },
      );
}

class _TarjetaDeAlerta extends StatelessWidget {
  const _TarjetaDeAlerta(this.alerta);

  final AlertaDeVacuna alerta;

  String get _cuando {
    final dias = alerta.diasRestantes;
    if (dias == 0) return 'hoy';
    if (dias < 0) return 'hace ${-dias} ${-dias == 1 ? 'día' : 'días'}';
    return 'en $dias ${dias == 1 ? 'día' : 'días'}';
  }

  @override
  Widget build(BuildContext context) {
    final vencida = alerta.estado == EstadoDeAlerta.vencida;
    return Card(
      child: ListTile(
        onTap: () => context.go(Rutas.propietario(alerta.propietarioId)),
        leading: const Icon(Icons.pets_outlined),
        title: Text('${alerta.mascotaNombre} · ${alerta.vacunaNombre}'),
        subtitle: Text(
          'Propietario: ${alerta.propietarioNombre} · próxima dosis '
          '${fechaCorta(alerta.proximaDosis)} ($_cuando)',
        ),
        trailing: EtiquetaDeEstado(
          vencida ? 'VENCIDA' : 'PRÓXIMA',
          tono: vencida ? TonoDeEstado.malo : TonoDeEstado.aviso,
        ),
      ),
    );
  }
}

/// Alta y edición de una vacuna del catálogo (VAC-001).
class DialogoDeVacuna extends ConsumerStatefulWidget {
  const DialogoDeVacuna({this.original, super.key});

  /// `null` en el alta.
  final VacunaDelCatalogo? original;

  @override
  ConsumerState<DialogoDeVacuna> createState() => _DialogoDeVacunaState();
}

class _DialogoDeVacunaState extends ConsumerState<DialogoDeVacuna> {
  final _formulario = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.original?.nombre);
  late final _intervalo = TextEditingController(
    text: widget.original?.intervaloDias?.toString(),
  );
  late Especie? _especie = widget.original?.especie;
  late int? _conceptoId = widget.original?.conceptoId;
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _nombre.dispose();
    _intervalo.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final original = widget.original;
    final datos = VacunaCatalogoRequest(
      nombre: _nombre.text.trim(),
      especie: _especie!,
      intervaloDias: int.parse(_intervalo.text.trim()),
      activo: original?.activo ?? true,
      conceptoId: _conceptoId,
    );
    final repositorio = ref.read(repositorioDeVacunasProvider);
    try {
      final guardada = original == null
          ? await repositorio.crear(datos)
          // Solo se abre para editar una vacuna con `id`.
          : await repositorio.editar(original.id!, datos);
      if (!mounted) return;
      Navigator.of(context).pop(guardada);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = mensajeDeError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const separacion = SizedBox(height: VetcatEspaciado.m);
    final conceptos =
        ref.watch(conceptosParaVacunasProvider).value ??
        const <ConceptoDeCaja>[];
    // El concepto actual se conserva aunque ya no esté activo.
    final conceptoActual = _conceptoId;
    final ofrecidos = [
      ...conceptos,
      if (conceptoActual != null &&
          conceptos.every((concepto) => concepto.id != conceptoActual))
        ConceptoDeCaja(
          id: conceptoActual,
          nombre: 'Concepto $conceptoActual',
          tipo: '',
          activo: false,
        ),
    ];
    return AlertDialog(
      title: Text(widget.original == null ? 'Nueva vacuna' : 'Editar vacuna'),
      content: SizedBox(
        width: 480,
        child: Form(
          key: _formulario,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _nombre,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                  validator: (valor) {
                    final texto = (valor ?? '').trim();
                    if (texto.isEmpty) return 'Obligatorio';
                    return texto.length > 120 ? 'Máximo 120 caracteres' : null;
                  },
                ),
                separacion,
                DropdownButtonFormField<Especie>(
                  initialValue: _especie,
                  decoration: const InputDecoration(labelText: 'Especie'),
                  items: [
                    for (final especie in Especie.values)
                      DropdownMenuItem(
                        value: especie,
                        child: Text(especie.etiqueta),
                      ),
                  ],
                  onChanged: (especie) => setState(() => _especie = especie),
                  validator: (especie) =>
                      especie == null ? 'Obligatorio' : null,
                ),
                separacion,
                TextFormField(
                  controller: _intervalo,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Intervalo en días',
                    helperText: 'Días hasta la siguiente dosis',
                  ),
                  validator: (valor) {
                    final dias = int.tryParse((valor ?? '').trim());
                    return dias == null || dias <= 0
                        ? 'Escribe un entero mayor que cero'
                        : null;
                  },
                ),
                if (ofrecidos.isNotEmpty) ...[
                  separacion,
                  DropdownButtonFormField<int?>(
                    initialValue: _conceptoId,
                    decoration: const InputDecoration(
                      labelText: 'Concepto de caja (opcional)',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Sin concepto'),
                      ),
                      for (final concepto in ofrecidos)
                        DropdownMenuItem(
                          value: concepto.id,
                          child: Text(concepto.nombre),
                        ),
                    ],
                    onChanged: (id) => setState(() => _conceptoId = id),
                  ),
                ],
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: VetcatEspaciado.s),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        SizedBox(
          width: 140,
          child: FilledButton(
            onPressed: _guardando ? null : _guardar,
            child: Text(_guardando ? 'Guardando…' : 'Guardar'),
          ),
        ),
      ],
    );
  }
}
