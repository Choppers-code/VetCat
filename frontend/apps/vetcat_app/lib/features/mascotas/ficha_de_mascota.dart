import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../expediente/historial_clinico.dart';
import '../expediente/repositorio_de_expediente.dart';
import '../propietarios/estado_de_propietarios.dart';
import '../propietarios/pantallas_de_propietarios.dart';
import '../vacunas/cartilla_de_vacunas.dart';
import 'repositorio_de_mascotas.dart';

/// Lo que dice el backend cuando rechaza los datos; para el resto, el texto
/// fijo de cada tipo de error.
String _texto(Object error) => switch (error) {
  ErrorDeApi(
    tipo: TipoDeError.conflicto || TipoDeError.entradaInvalida,
    :final mensaje,
  ) =>
    mensaje,
  _ => textoDeError(error),
};

/// Datos generales de una mascota y de su propietario (PRO-005). Sin datos
/// clínicos.
class FichaDeMascota extends ConsumerWidget {
  const FichaDeMascota({required this.id, super.key});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BackButton(),
        Expanded(
          child: ref
              .watch(mascotaProvider(id))
              .when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => VetcatMensaje(
                  _texto(e),
                  alReintentar: () => ref.invalidate(mascotaProvider(id)),
                ),
                data: (m) => _Contenido(m),
              ),
        ),
      ],
    ),
  );
}

/// Datos generales y, si el rol puede leer datos clínicos, la pestaña de
/// vacunas (VAC-005). La recepción solo ve los datos generales.
class _Contenido extends ConsumerWidget {
  const _Contenido(this.mascota);

  final MascotaResponse mascota;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final verVacunas = ref
        .watch(rolesProvider)
        .any(rolesQueLeenLaCartilla.contains);
    if (!verVacunas) return _Datos(mascota);
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(text: 'Datos'),
              Tab(text: 'Vacunas'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _Datos(mascota),
                CartillaDeVacunas(
                  mascotaId: mascota.id,
                  especie: mascota.especie,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Datos extends StatelessWidget {
  const _Datos(this.mascota);

  final MascotaResponse mascota;

  static String _fecha(DateTime f) =>
      '${f.day.toString().padLeft(2, '0')}/'
      '${f.month.toString().padLeft(2, '0')}/${f.year}';

  @override
  Widget build(BuildContext context) {
    final m = mascota;
    final textos = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(VetcatEspaciado.m),
      children: [
        Text(m.nombre, style: textos.titleLarge),
        if (!m.activo) const Text('Dada de baja'),
        Text('Especie: ${m.especie.etiqueta}'),
        if (m.raza != null) Text('Raza: ${m.raza}'),
        if (m.sexo != null) Text('Sexo: ${m.sexo!.etiqueta}'),
        if (m.fechaNacimiento != null)
          Text('Nacimiento: ${_fecha(m.fechaNacimiento!)}'),
        if (m.pesoKg != null) Text('Peso: ${m.pesoKg} kg'),
        if (m.notas != null) Text('Notas: ${m.notas}'),
        const SizedBox(height: VetcatEspaciado.m),
        Text('Propietario', style: textos.titleMedium),
        _Propietario(m.propietarioId),
        const SizedBox(height: VetcatEspaciado.l),
        HistorialClinico(mascotaId: m.id),
      ],
    );
  }
}

class _Propietario extends ConsumerWidget {
  const _Propietario(this.id);

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(fichaProvider(id))
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => VetcatMensaje(
          _texto(e),
          alReintentar: () => ref.invalidate(fichaProvider(id)),
        ),
        data: (p) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(p.nombre),
            Text('Teléfono: ${p.telefono}'),
            if (p.correo != null) Text('Correo: ${p.correo}'),
          ],
        ),
      );
}
