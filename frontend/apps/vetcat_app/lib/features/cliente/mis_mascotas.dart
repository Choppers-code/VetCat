import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../navegacion/destinos.dart';
import '../propietarios/pantallas_de_propietarios.dart';
import 'consultas_de_mi_mascota.dart';
import 'repositorio_del_portal.dart';

/// En 422 el mensaje del sobre es del dominio (por ejemplo, el plan sin
/// portal) y se muestra; el resto lleva el texto fijo de su tipo.
String _texto(Object error) => switch (error) {
  ErrorDeApi(tipo: TipoDeError.entradaInvalida, :final mensaje) => mensaje,
  _ => textoDeError(error),
};

String _fecha(DateTime f) =>
    '${f.day.toString().padLeft(2, '0')}/'
    '${f.month.toString().padLeft(2, '0')}/${f.year}';

/// Dibujo de la especie: perro y gato tienen ilustración propia; el resto usa
/// un icono genérico.
class RetratoDeMascota extends StatelessWidget {
  const RetratoDeMascota(this.especie, {required this.tamano, super.key});

  final Especie especie;
  final double tamano;

  @override
  Widget build(BuildContext context) => switch (especie) {
    Especie.perro => VetcatPerro(tamano: tamano),
    Especie.gato => VetcatGato(tamano: tamano),
    _ => Icon(Icons.pets, size: tamano * 0.6),
  };
}

/// «Mis mascotas» del cliente (POR-001): solo las suyas, sin datos clínicos.
class PantallaMisMascotas extends ConsumerWidget {
  const PantallaMisMascotas({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(misMascotasProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => VetcatMensaje(
          _texto(e),
          alReintentar: () => ref.invalidate(misMascotasProvider),
        ),
        data: (mascotas) => mascotas.isEmpty
            ? const VetcatMensaje(
                'Aún no tienes mascotas vinculadas. '
                'Pídele a tu clínica un código de vinculación.',
              )
            : ListView(
                padding: const EdgeInsets.all(VetcatEspaciado.m),
                children: [
                  Text(
                    'Mis mascotas',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: VetcatEspaciado.s),
                  for (final m in mascotas)
                    Card(
                      child: ListTile(
                        leading: RetratoDeMascota(m.especie, tamano: 48),
                        title: Text(m.nombre),
                        subtitle: Text(
                          [m.especie.etiqueta, ?m.raza].join(' · '),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(Rutas.clienteMascota(m.id)),
                      ),
                    ),
                ],
              ),
      );
}

/// Datos de una mascota propia. Una ajena o inexistente da el mismo 404.
class FichaDeMiMascota extends ConsumerWidget {
  const FichaDeMiMascota({required this.id, super.key});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(miMascotaProvider(id))
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => VetcatMensaje(
          _texto(e),
          alReintentar: () => ref.invalidate(miMascotaProvider(id)),
        ),
        data: (m) => ListView(
          padding: const EdgeInsets.all(VetcatEspaciado.m),
          children: [
            const Align(alignment: Alignment.centerLeft, child: BackButton()),
            Center(child: RetratoDeMascota(m.especie, tamano: 120)),
            const SizedBox(height: VetcatEspaciado.m),
            Text(m.nombre, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: VetcatEspaciado.s),
            Text('Especie: ${m.especie.etiqueta}'),
            if (m.raza != null) Text('Raza: ${m.raza}'),
            if (m.fechaNacimiento != null)
              Text('Nacimiento: ${_fecha(m.fechaNacimiento!)}'),
            if (m.pesoKg != null) Text('Peso: ${m.pesoKg} kg'),
            const SizedBox(height: VetcatEspaciado.l),
            ConsultasDeMiMascota(mascotaId: m.id),
          ],
        ),
      );
}
