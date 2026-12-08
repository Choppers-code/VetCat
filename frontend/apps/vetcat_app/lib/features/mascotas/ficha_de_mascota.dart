import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../agenda/repositorio_de_agenda.dart';
import '../expediente/historial_clinico.dart';
import '../expediente/repositorio_de_expediente.dart';
import '../propietarios/estado_de_propietarios.dart';
import '../propietarios/formulario_de_mascota.dart';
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

String _fecha(DateTime f) =>
    '${f.day.toString().padLeft(2, '0')}/'
    '${f.month.toString().padLeft(2, '0')}/${f.year}';

/// Edad en años, o en meses si aún no cumple uno. `null` si la fecha es
/// futura (un dato mal capturado no se maquilla).
String? edadDe(DateTime nacimiento, DateTime hoy) {
  var meses = (hoy.year - nacimiento.year) * 12 + hoy.month - nacimiento.month;
  if (hoy.day < nacimiento.day) meses--;
  if (meses < 0) return null;
  if (meses < 12) return meses == 1 ? '1 mes' : '$meses meses';
  final anios = meses ~/ 12;
  return anios == 1 ? '1 año' : '$anios años';
}

/// Ficha de una mascota (PRO-005): cabecera con su retrato y lo esencial a la
/// vista; debajo, su historial clínico (EXP-007) y su cartilla de vacunas
/// (VAC-005) para quien puede leerlos, y sus datos generales. Recepción solo
/// ve los datos.
class FichaDeMascota extends ConsumerWidget {
  const FichaDeMascota({required this.id, super.key});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: ref
        .watch(mascotaProvider(id))
        .when(
          loading: () =>
              const _ConVolver(Center(child: CircularProgressIndicator())),
          error: (e, _) => _ConVolver(
            VetcatMensaje(
              _texto(e),
              alReintentar: () => ref.invalidate(mascotaProvider(id)),
            ),
          ),
          data: (m) => _Ficha(m),
        ),
  );
}

/// Mientras no hay ficha, solo el botón de volver y el contenido.
class _ConVolver extends StatelessWidget {
  const _ConVolver(this.hijo);

  final Widget hijo;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const BackButton(),
      Expanded(child: hijo),
    ],
  );
}

class _Ficha extends ConsumerWidget {
  const _Ficha(this.mascota);

  final MascotaResponse mascota;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roles = ref.watch(rolesProvider);
    final leeHistorial = roles.any(rolesQueLeenElHistorial.contains);
    final leeCartilla = roles.any(rolesQueLeenLaCartilla.contains);
    final datos = _Datos(mascota);
    if (!leeHistorial && !leeCartilla) {
      return Column(
        children: [
          _Cabecera(mascota),
          Expanded(child: datos),
        ],
      );
    }
    final pestanas = [
      if (leeHistorial)
        (
          'Historial',
          ListView(
            padding: const EdgeInsets.all(VetcatEspaciado.m),
            children: [HistorialClinico(mascotaId: mascota.id)],
          ),
        ),
      if (leeCartilla)
        (
          'Vacunas',
          CartillaDeVacunas(mascotaId: mascota.id, especie: mascota.especie),
        ),
      ('Datos', datos),
    ];
    return DefaultTabController(
      length: pestanas.length,
      child: Column(
        children: [
          _Cabecera(mascota),
          TabBar(tabs: [for (final (titulo, _) in pestanas) Tab(text: titulo)]),
          Expanded(
            child: TabBarView(
              children: [for (final (_, vista) in pestanas) vista],
            ),
          ),
        ],
      ),
    );
  }
}

class _Cabecera extends ConsumerWidget {
  const _Cabecera(this.mascota);

  final MascotaResponse mascota;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = mascota;
    final textos = Theme.of(context).textTheme;
    final duenio = ref.watch(fichaProvider(m.propietarioId)).value?.nombre;
    final edad = m.fechaNacimiento == null
        ? null
        : edadDe(m.fechaNacimiento!, ref.watch(ahoraProvider));
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(bottom: VetcatEspaciado.m),
      decoration: const BoxDecoration(
        color: VetcatColores.durazno,
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(VetcatRadios.xl),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const BackButton(),
              const Spacer(),
              // Todo el personal que abre la ficha puede editar sus datos
              // generales (PRO-006); el backend vuelve a exigir el rol.
              IconButton(
                tooltip: 'Editar mascota',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => FormularioDeMascota.editar(original: m),
                  ),
                ),
              ),
            ],
          ),
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: VetcatColores.superficie,
              shape: BoxShape.circle,
              border: Border.all(color: VetcatColores.acento, width: 3),
            ),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.bottomCenter,
            child: _Retrato(m.especie, tamano: 84),
          ),
          const SizedBox(height: VetcatEspaciado.s),
          Text(
            m.nombre,
            style: textos.headlineSmall?.copyWith(
              fontWeight: VetcatTipografia.pesoEnfasis,
            ),
          ),
          Text(
            [
              [m.especie.etiqueta, ?m.raza].join(' · '),
              if (duenio != null) 'de $duenio',
            ].join(' · '),
            textAlign: TextAlign.center,
            style: textos.bodyMedium?.copyWith(
              color: VetcatColores.textoSecundario,
            ),
          ),
          const SizedBox(height: VetcatEspaciado.s),
          Wrap(
            spacing: VetcatEspaciado.xs,
            runSpacing: VetcatEspaciado.xs,
            alignment: WrapAlignment.center,
            children: [
              if (!m.activo)
                const _Etiqueta('Dada de baja', color: VetcatColores.error),
              if (edad != null) _Etiqueta(edad),
              if (m.pesoKg != null) _Etiqueta('${m.pesoKg} kg'),
              if (m.sexo != null && m.sexo != Sexo.desconocido)
                _Etiqueta(m.sexo!.etiqueta),
            ],
          ),
        ],
      ),
    );
  }
}

class _Etiqueta extends StatelessWidget {
  const _Etiqueta(this.texto, {this.color = VetcatColores.texto});

  final String texto;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: VetcatEspaciado.s + 2,
      vertical: VetcatEspaciado.xs,
    ),
    decoration: BoxDecoration(
      color: VetcatColores.superficie,
      borderRadius: BorderRadius.circular(VetcatRadios.pildora),
    ),
    child: Text(
      texto,
      style: Theme.of(context).textTheme.labelMedium
          ?.copyWith(color: color, fontWeight: VetcatTipografia.pesoEnfasis),
    ),
  );
}

/// Dibujo de la especie: perro y gato tienen ilustración propia; el resto usa
/// un icono genérico.
class _Retrato extends StatelessWidget {
  const _Retrato(this.especie, {required this.tamano});

  final Especie especie;
  final double tamano;

  @override
  Widget build(BuildContext context) => switch (especie) {
    Especie.perro => VetcatPerro(tamano: tamano),
    Especie.gato => VetcatGato(tamano: tamano),
    _ => Center(
      child: Icon(
        Icons.pets,
        size: tamano * 0.5,
        color: VetcatColores.principal,
      ),
    ),
  };
}

/// Datos generales y propietario, sin nada clínico.
class _Datos extends StatelessWidget {
  const _Datos(this.mascota);

  final MascotaResponse mascota;

  @override
  Widget build(BuildContext context) {
    final m = mascota;
    return ListView(
      padding: const EdgeInsets.all(VetcatEspaciado.m),
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: VetcatEspaciado.s),
            child: Column(
              children: [
                _Dato(Icons.category_outlined, 'Especie', m.especie.etiqueta),
                if (m.raza != null) _Dato(Icons.pets, 'Raza', m.raza!),
                if (m.sexo != null)
                  _Dato(Icons.transgender, 'Sexo', m.sexo!.etiqueta),
                if (m.fechaNacimiento != null)
                  _Dato(
                    Icons.cake_outlined,
                    'Nacimiento',
                    _fecha(m.fechaNacimiento!),
                  ),
                if (m.pesoKg != null)
                  _Dato(
                    Icons.monitor_weight_outlined,
                    'Peso',
                    '${m.pesoKg} kg',
                  ),
                if (m.notas != null) _Dato(Icons.notes, 'Notas', m.notas!),
              ],
            ),
          ),
        ),
        const SizedBox(height: VetcatEspaciado.l),
        Text(
          'Propietario',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: VetcatTipografia.pesoEnfasis),
        ),
        const SizedBox(height: VetcatEspaciado.s),
        _Propietario(m.propietarioId),
      ],
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato(this.icono, this.etiqueta, this.valor);

  final IconData icono;
  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return ListTile(
      dense: true,
      leading: Icon(icono, color: VetcatColores.principal),
      title: Text(
        etiqueta,
        style: textos.labelMedium?.copyWith(
          color: VetcatColores.textoSecundario,
        ),
      ),
      subtitle: Text(valor, style: textos.bodyLarge),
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
        data: (p) => Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: VetcatEspaciado.s),
            child: Column(
              children: [
                _Dato(Icons.person_outline, 'Nombre', p.nombre),
                _Dato(Icons.phone_outlined, 'Teléfono', p.telefono),
                if (p.correo != null)
                  _Dato(Icons.mail_outline, 'Correo', p.correo!),
              ],
            ),
          ),
        ),
      );
}
