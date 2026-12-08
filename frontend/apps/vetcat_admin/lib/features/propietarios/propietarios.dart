import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/proveedores.dart';
import '../../datos/repositorio_de_propietarios.dart';
import '../../navegacion/destinos.dart';
import '../../sesion/controlador_de_sesion.dart';
import '../comunes.dart';
import 'dialogo_de_mascota.dart';
import 'dialogo_de_propietario.dart';

const minimoDeLetras = 3;

/// Lo último que se buscó. Sobrevive a abrir una ficha y volver, pero se
/// vacía al cambiar de clínica o cerrar sesión: no se arrastra a otra.
final busquedaDePropietariosProvider =
    NotifierProvider<BusquedaDePropietarios, String>(
      BusquedaDePropietarios.new,
    );

class BusquedaDePropietarios extends Notifier<String> {
  @override
  String build() {
    ref.watch(clinicaActivaProvider);
    return '';
  }

  void buscar(String texto) => state = texto.trim();
}

/// `null` mientras la búsqueda es demasiado corta.
final resultadosDePropietariosProvider =
    FutureProvider.autoDispose<Pagina<ResultadoDeBusqueda>?>((ref) async {
      ref.watch(clinicaActivaProvider);
      final texto = ref.watch(busquedaDePropietariosProvider);
      if (texto.length < minimoDeLetras) return null;
      return ref.watch(repositorioDePropietariosProvider).buscar(texto);
    });

final fichaDePropietarioProvider = FutureProvider.autoDispose
    .family<PropietarioResponse, int>((ref, id) {
      ref.watch(clinicaActivaProvider);
      return ref.watch(repositorioDePropietariosProvider).ficha(id);
    });

/// Si el plan incluye `visitas_domicilio` (PLA-004), según la sesión.
bool _conDireccion(EstadoDeSesion estado) =>
    estado is ConSesion && estado.funciones.contains('visitas_domicilio');

/// Abre el alta o la edición; tras guardar refresca la búsqueda y la ficha.
Future<PropietarioResponse?> _abrirDialogo(
  BuildContext context,
  WidgetRef ref, {
  PropietarioResponse? propietario,
}) async {
  final guardado = await showDialog<PropietarioResponse>(
    context: context,
    barrierDismissible: false,
    builder: (_) => DialogoDePropietario(
      propietario: propietario,
      conDireccion: _conDireccion(ref.read(sesionProvider)),
    ),
  );
  if (guardado != null) {
    ref
      ..invalidate(resultadosDePropietariosProvider)
      ..invalidate(fichaDePropietarioProvider(guardado.id));
  }
  return guardado;
}

/// Búsqueda de propietarios y mascotas (PRO-002) para el administrador y la
/// recepción. No hay lista completa: el backend solo busca.
class PantallaDePropietarios extends ConsumerStatefulWidget {
  const PantallaDePropietarios({super.key});

  @override
  ConsumerState<PantallaDePropietarios> createState() =>
      _PantallaDePropietariosState();
}

class _PantallaDePropietariosState
    extends ConsumerState<PantallaDePropietarios> {
  late final _texto = TextEditingController(
    text: ref.read(busquedaDePropietariosProvider),
  );

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  void _buscar() =>
      ref.read(busquedaDePropietariosProvider.notifier).buscar(_texto.text);

  Future<void> _nuevo() async {
    final guardado = await _abrirDialogo(context, ref);
    if (guardado == null || !mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${guardado.nombre} registrado.')));
    context.go(Rutas.propietario(guardado.id));
  }

  @override
  Widget build(BuildContext context) {
    final resultados = ref.watch(resultadosDePropietariosProvider);
    return Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Propietarios',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              SizedBox(
                width: 200,
                child: FilledButton.icon(
                  onPressed: _nuevo,
                  icon: const Icon(Icons.person_add_alt_outlined),
                  label: const Text('Nuevo propietario'),
                ),
              ),
            ],
          ),
          const SizedBox(height: VetcatEspaciado.m),
          Row(
            children: [
              SizedBox(
                width: 420,
                child: TextField(
                  controller: _texto,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    labelText: 'Buscar propietario o mascota',
                    helperText: 'Nombre, teléfono o mascota',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onSubmitted: (_) => _buscar(),
                ),
              ),
              const SizedBox(width: VetcatEspaciado.m),
              SizedBox(
                width: 120,
                child: OutlinedButton(
                  onPressed: _buscar,
                  child: const Text('Buscar'),
                ),
              ),
            ],
          ),
          const SizedBox(height: VetcatEspaciado.m),
          Expanded(
            child: resultados.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => VetcatMensaje(
                mensajeDeError(error),
                alReintentar: () =>
                    ref.invalidate(resultadosDePropietariosProvider),
              ),
              data: (pagina) {
                if (pagina == null) {
                  return const VetcatMensaje(
                    'Escribe al menos $minimoDeLetras letras y busca.',
                  );
                }
                if (pagina.contenido.isEmpty) {
                  return const VetcatMensaje(
                    'Sin resultados. Revisa lo escrito o registra al '
                    'propietario.',
                  );
                }
                return ListView(
                  children: [
                    for (final resultado in pagina.contenido)
                      _Resultado(resultado: resultado),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Resultado extends StatelessWidget {
  const _Resultado({required this.resultado});

  final ResultadoDeBusqueda resultado;

  @override
  Widget build(BuildContext context) {
    final propietario = resultado.propietario;
    final mascota = resultado.mascota;
    return Card(
      child: ListTile(
        leading: const Icon(Icons.person_outline),
        title: Text(propietario.nombre),
        subtitle: Text(
          [
            propietario.telefono,
            if (mascota != null)
              'Mascota: ${mascota.nombre} (${mascota.especie.etiqueta})',
          ].join(' · '),
        ),
        trailing: propietario.activo
            ? const Icon(Icons.chevron_right)
            : const EtiquetaDeEstado('DADO DE BAJA'),
        onTap: () => context.go(Rutas.propietario(propietario.id)),
      ),
    );
  }
}

/// Ficha de un propietario con sus mascotas activas (PRO-002).
class PantallaDeFichaDePropietario extends ConsumerWidget {
  const PantallaDeFichaDePropietario({required this.propietarioId, super.key});

  final int propietarioId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ficha = ref.watch(fichaDePropietarioProvider(propietarioId));
    return ListView(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: 200,
            child: TextButton.icon(
              onPressed: () => context.go(Rutas.propietarios),
              icon: const Icon(Icons.arrow_back),
              label: const Text('Propietarios'),
            ),
          ),
        ),
        const SizedBox(height: VetcatEspaciado.s),
        ficha.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(VetcatEspaciado.xl),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => VetcatMensaje(
            mensajeDeError(error),
            alReintentar: () =>
                ref.invalidate(fichaDePropietarioProvider(propietarioId)),
          ),
          data: (propietario) => _Ficha(propietario: propietario),
        ),
      ],
    );
  }
}

class _Ficha extends ConsumerWidget {
  const _Ficha({required this.propietario});

  final PropietarioResponse propietario;

  Future<void> _editar(BuildContext context, WidgetRef ref) async {
    final guardado = await _abrirDialogo(
      context,
      ref,
      propietario: propietario,
    );
    if (guardado == null || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Datos de ${guardado.nombre} guardados.')),
    );
  }

  /// Alta si [original] es `null`; si no, su edición (PRO-005, PRO-006).
  Future<void> _mascota(
    BuildContext context,
    WidgetRef ref, {
    MascotaResponse? original,
  }) async {
    final guardada = await showDialog<MascotaResponse>(
      context: context,
      barrierDismissible: false,
      builder: (_) => original == null
          ? DialogoDeMascota.alta(propietario: propietario)
          : DialogoDeMascota.editar(original: original),
    );
    if (guardada == null || !context.mounted) return;
    ref
      ..invalidate(fichaDePropietarioProvider(propietario.id))
      ..invalidate(resultadosDePropietariosProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          original == null
              ? '${guardada.nombre} registrada.'
              : 'Datos de ${guardada.nombre} guardados.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textos = Theme.of(context).textTheme;
    final conDireccion = _conDireccion(ref.watch(sesionProvider));
    final direccion = propietario.direccion;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: VetcatEspaciado.s,
      children: [
        Row(
          spacing: VetcatEspaciado.m,
          children: [
            Flexible(
              child: Text(propietario.nombre, style: textos.headlineMedium),
            ),
            EtiquetaDeEstado(
              propietario.activo ? 'ACTIVO' : 'DADO DE BAJA',
              tono: propietario.activo
                  ? TonoDeEstado.bueno
                  : TonoDeEstado.neutro,
            ),
          ],
        ),
        Text('Teléfono: ${propietario.telefono}'),
        Text('Correo: ${propietario.correo ?? 'sin correo'}'),
        if (conDireccion || direccion != null)
          Text('Dirección: ${direccion ?? 'sin dirección'}'),
        if (propietario.activo)
          SizedBox(
            width: 160,
            child: OutlinedButton.icon(
              onPressed: () => _editar(context, ref),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Editar datos'),
            ),
          )
        else
          const Text(
            'El propietario está dado de baja: su ficha se conserva, pero no '
            'se edita.',
          ),
        const SizedBox(height: VetcatEspaciado.m),
        Row(
          children: [
            Expanded(child: Text('Mascotas', style: textos.titleLarge)),
            // El backend rechaza el alta para un propietario dado de baja.
            if (propietario.activo)
              SizedBox(
                width: 180,
                child: FilledButton.icon(
                  onPressed: () => _mascota(context, ref),
                  icon: const Icon(Icons.add),
                  label: const Text('Nueva mascota'),
                ),
              ),
          ],
        ),
        if (propietario.mascotas.isEmpty)
          const Text('Sin mascotas activas.')
        else
          for (final mascota in propietario.mascotas)
            Card(
              child: ListTile(
                leading: const Icon(Icons.pets_outlined),
                title: Text(mascota.nombre),
                subtitle: Text(_detalleDeMascota(mascota)),
                trailing: propietario.activo
                    ? SizedBox(
                        width: 110,
                        child: TextButton.icon(
                          onPressed: () =>
                              _mascota(context, ref, original: mascota),
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Editar'),
                        ),
                      )
                    : null,
              ),
            ),
      ],
    );
  }
}

String _detalleDeMascota(MascotaResponse mascota) => [
  mascota.especie.etiqueta,
  ?mascota.raza,
  ?mascota.sexo?.etiqueta,
  if (mascota.fechaNacimiento case final nacimiento?)
    'nació el ${fechaCorta(nacimiento.toIso8601String())}',
  if (mascota.pesoKg case final peso?) '$peso kg',
].join(' · ');
