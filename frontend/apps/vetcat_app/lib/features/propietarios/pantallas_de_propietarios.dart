import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../navegacion/destinos.dart';
import 'estado_de_propietarios.dart';
import 'formulario_de_mascota.dart';
import 'formulario_de_propietario.dart';

/// Texto fijo por tipo de error: nunca el mensaje crudo del backend.
String textoDeError(Object error) => ErrorDeApi.mensajePorTipo(
  error is ErrorDeApi ? error.tipo : TipoDeError.desconocido,
);

/// Lista con búsqueda, ficha y formulario de propietarios (PRO-001, PRO-002,
/// PRO-009). Va dentro del área de la clínica, que ya trae su barra.
class ModuloDePropietarios extends ConsumerWidget {
  const ModuloDePropietarios({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paso = ref.watch(pasoProvider);
    // La consulta vive mientras viva el módulo: volver de la ficha no la borra.
    ref.watch(consultaProvider);
    return PopScope(
      canPop: paso is PasoLista,
      onPopInvokedWithResult: (volvio, _) {
        if (!volvio) ref.read(pasoProvider.notifier).atras();
      },
      child: switch (paso) {
        PasoLista() => const _Lista(),
        PasoFicha(:final id) => _Ficha(id: id),
        PasoFormulario(:final propietario) => FormularioDePropietario(
          propietario: propietario,
        ),
        PasoNuevaMascota(:final propietario) => FormularioDeMascota(
          propietario: propietario,
        ),
      },
    );
  }
}

class _Lista extends ConsumerWidget {
  const _Lista();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resultados = ref.watch(resultadosProvider);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            ref.read(pasoProvider.notifier).ir(const PasoFormulario()),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo propietario'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextFormField(
              initialValue: ref.read(consultaProvider),
              decoration: const InputDecoration(
                labelText: 'Buscar propietario o mascota',
                prefixIcon: Icon(Icons.search),
              ),
              textInputAction: TextInputAction.search,
              onFieldSubmitted: ref.read(consultaProvider.notifier).buscar,
            ),
          ),
          Expanded(
            child: resultados.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => VetcatMensaje(
                textoDeError(e),
                alReintentar: () => ref.invalidate(resultadosProvider),
              ),
              data: (pagina) {
                if (pagina == null) {
                  return const VetcatMensaje(
                    'Escribe al menos $minimoDeLetras letras y busca.',
                  );
                }
                if (pagina.contenido.isEmpty) {
                  return const VetcatMensaje('Sin resultados.');
                }
                return ListView(
                  children: [
                    for (final r in pagina.contenido)
                      ListTile(
                        title: Text(r.propietario.nombre),
                        subtitle: Text(
                          [
                            r.propietario.telefono,
                            if (r.mascota != null)
                              '${r.mascota!.nombre} (${r.mascota!.especie.etiqueta})',
                          ].join(' · '),
                        ),
                        onTap: () => ref
                            .read(pasoProvider.notifier)
                            .ir(PasoFicha(r.propietario.id)),
                      ),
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

class _Ficha extends ConsumerWidget {
  const _Ficha({required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(fichaProvider(id))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => VetcatMensaje(
            textoDeError(e),
            alReintentar: () => ref.invalidate(fichaProvider(id)),
          ),
          data: (p) => Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(p.nombre, style: Theme.of(context).textTheme.titleLarge),
                if (!p.activo) const Text('Dado de baja'),
                Text('Teléfono: ${p.telefono}'),
                if (p.correo != null) Text('Correo: ${p.correo}'),
                if (p.direccion != null) Text('Dirección: ${p.direccion}'),
                const SizedBox(height: 16),
                Text(
                  'Mascotas',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (p.mascotas.isEmpty) const Text('Sin mascotas activas.'),
                for (final m in p.mascotas)
                  ListTile(
                    title: Text(m.nombre),
                    subtitle: Text([m.especie.etiqueta, ?m.raza].join(' · ')),
                    onTap: () => context.go(Rutas.mascota(m.id)),
                  ),
                // El backend rechaza el alta para un propietario dado de baja.
                if (p.activo)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => ref
                          .read(pasoProvider.notifier)
                          .ir(PasoNuevaMascota(p)),
                      icon: const Icon(Icons.add),
                      label: const Text('Nueva mascota'),
                    ),
                  ),
              ],
            ),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () => ref
                  .read(pasoProvider.notifier)
                  .ir(PasoFormulario(propietario: p)),
              icon: const Icon(Icons.edit),
              label: const Text('Editar'),
            ),
          ),
        );
  }
}
