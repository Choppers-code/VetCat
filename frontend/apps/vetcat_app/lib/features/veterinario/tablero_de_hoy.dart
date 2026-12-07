import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../navegacion/destinos.dart';
import '../agenda/estilo_de_cita.dart';
import '../agenda/ficha_de_cita.dart';
import '../agenda/repositorio_de_agenda.dart';
import '../agenda/repositorio_de_cancelaciones.dart';
import '../agenda/repositorio_de_solicitudes.dart';
import '../expediente/repositorio_de_expediente.dart';
import '../vacunas/repositorio_de_alertas.dart';

const _dias = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];
const _meses = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

String _dosCifras(int n) => n.toString().padLeft(2, '0');

String _hora(DateTime d) => '${_dosCifras(d.hour)}:${_dosCifras(d.minute)}';

String _fechaLarga(DateTime d) =>
    '${_dias[d.weekday - 1]} ${d.day} de ${_meses[d.month - 1]}';

String _saludo(DateTime ahora) => switch (ahora.hour) {
  < 12 => 'Buenos días',
  < 19 => 'Buenas tardes',
  _ => 'Buenas noches',
};

/// En 422 el mensaje del sobre es del dominio y se muestra; el resto lleva el
/// texto fijo de su tipo.
String _texto(Object error) => switch (error) {
  ErrorDeApi(tipo: TipoDeError.entradaInvalida, :final mensaje) => mensaje,
  ErrorDeApi(:final tipo) => ErrorDeApi.mensajePorTipo(tipo),
  _ => ErrorDeApi.mensajePorTipo(TipoDeError.desconocido),
};

/// El día de hoy en hora de pared de la clínica, como lo pide la agenda.
RangoDeAgenda _rangoDeHoy(DateTime ahora) {
  final desde = DateTime.utc(ahora.year, ahora.month, ahora.day);
  return (desde: desde, hasta: desde.add(const Duration(days: 1)));
}

/// La misma llave que usa la bandeja de solicitudes, para compartir la lista.
DateTime _inicioDeHoy(DateTime ahora) =>
    DateTime(ahora.year, ahora.month, ahora.day);

bool _sigueAbierta(CitaResponse c) =>
    c.estado == EstadoDeCita.pendiente || c.estado == EstadoDeCita.confirmada;

/// Inicio del personal: el día de un vistazo y los accesos de uso diario
/// (AGE-012). El veterinario ve sus citas; recepción y administración, las de
/// toda la clínica. Solo lee: cada acción abre la pantalla que ya la hace, y
/// el backend decide qué se permite.
class TableroDeHoy extends ConsumerWidget {
  const TableroDeHoy({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ahora = ref.watch(ahoraProvider);
    final rango = _rangoDeHoy(ahora);
    final esVeterinario = ref.watch(rolesProvider).contains('veterinario');
    final miId = ref.watch(sujetoProvider);
    final citas = ref.watch(agendaProvider(rango));

    // Las cancelaciones pedidas solo se le listan al veterinario (AGE-009).
    List<CitaResponse> propias(List<CitaResponse> todas) => [
      for (final c in todas)
        if (c.estado != EstadoDeCita.cancelada &&
            (!esVeterinario || c.veterinarioKeycloakId == miId))
          c,
    ]..sort((a, b) => a.inicio.compareTo(b.inicio));

    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(agendaProvider(rango))
          ..invalidate(solicitudesPendientesProvider(_inicioDeHoy(ahora)));
        if (esVeterinario) ref.invalidate(cancelacionesPendientesProvider);
        ref.invalidate(alertasDeVacunasProvider);
        // Un fallo ya lo muestra su sección: aquí solo se espera.
        try {
          await ref.read(agendaProvider(rango).future);
        } on Object {
          return;
        }
      },
      child: ListView(
        padding: const EdgeInsets.only(bottom: VetcatEspaciado.l),
        children: [
          _Cabecera(
            saludo: _saludo(ahora),
            fecha: _fechaLarga(ahora),
            cifras: citas.whenData(propias).value,
            ahora: ahora,
          ),
          const SizedBox(height: VetcatEspaciado.m),
          const _Accesos(),
          if (esVeterinario) const _AvisoDeCancelaciones(),
          const _AvisoDeVacunas(),
          _Seccion(
            titulo: esVeterinario ? 'Tus citas de hoy' : 'Citas de hoy',
            hijo: citas.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(VetcatEspaciado.m),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => _Fallo(
                e,
                alReintentar: () => ref.invalidate(agendaProvider(rango)),
              ),
              data: (todas) => _CitasDelDia(propias(todas), ahora: ahora),
            ),
          ),
        ],
      ),
    );
  }
}

class _Cabecera extends ConsumerWidget {
  const _Cabecera({
    required this.saludo,
    required this.fecha,
    required this.cifras,
    required this.ahora,
  });

  final String saludo;
  final String fecha;

  /// Citas del día ya filtradas; `null` mientras cargan o si fallaron.
  final List<CitaResponse>? cifras;
  final DateTime ahora;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textos = Theme.of(context).textTheme;
    const sobre = VetcatColores.sobrePrincipal;
    final solicitudes = ref
        .watch(solicitudesPendientesProvider(_inicioDeHoy(ahora)))
        .value;
    final citas = cifras;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        VetcatEspaciado.l,
        VetcatEspaciado.l,
        VetcatEspaciado.l,
        VetcatEspaciado.l,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [VetcatColores.principal, VetcatColores.principalOscuro],
        ),
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(VetcatRadios.xl),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(fecha, style: textos.bodyMedium?.copyWith(color: sobre)),
          Text(
            saludo,
            style: textos.headlineSmall?.copyWith(
              color: sobre,
              fontWeight: VetcatTipografia.pesoEnfasis,
            ),
          ),
          const SizedBox(height: VetcatEspaciado.m),
          Row(
            children: [
              _Cifra(valor: citas?.length, etiqueta: 'citas hoy'),
              const SizedBox(width: VetcatEspaciado.s),
              _Cifra(
                valor: citas
                    ?.where((c) => c.estado == EstadoDeCita.atendida)
                    .length,
                etiqueta: 'atendidas',
              ),
              const SizedBox(width: VetcatEspaciado.s),
              _Cifra(
                valor: solicitudes?.length,
                etiqueta: 'solicitudes',
                destacada: true,
                alTocar: () => context.push(Rutas.solicitudes),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Un número del día. Sin dato todavía muestra un guion, nunca un cero falso.
class _Cifra extends StatelessWidget {
  const _Cifra({
    required this.valor,
    required this.etiqueta,
    this.destacada = false,
    this.alTocar,
  });

  final int? valor;
  final String etiqueta;
  final bool destacada;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final color = destacada
        ? VetcatColores.sobreAcento
        : VetcatColores.sobrePrincipal;
    return Expanded(
      child: Semantics(
        button: alTocar != null,
        label: '${valor ?? 'Sin dato de'} $etiqueta',
        excludeSemantics: true,
        child: Material(
          color: destacada
              ? VetcatColores.acento
              : VetcatColores.principalOscuro,
          borderRadius: BorderRadius.circular(VetcatRadios.m),
          child: InkWell(
            borderRadius: BorderRadius.circular(VetcatRadios.m),
            onTap: alTocar,
            child: Padding(
              padding: const EdgeInsets.all(VetcatEspaciado.s),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    valor?.toString() ?? '–',
                    style: textos.titleLarge?.copyWith(
                      color: color,
                      fontWeight: VetcatTipografia.pesoEnfasis,
                    ),
                  ),
                  Text(
                    etiqueta,
                    style: textos.labelMedium?.copyWith(color: color),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Los accesos de cada día, con icono y texto.
class _Accesos extends StatelessWidget {
  const _Accesos();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: VetcatEspaciado.m),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _Acceso(
          icono: Icons.event_available,
          etiqueta: 'Nueva cita',
          alTocar: () => context.push(Rutas.nuevaCita),
        ),
        _Acceso(
          icono: Icons.person_search,
          etiqueta: 'Pacientes',
          alTocar: () => context.go(Rutas.propietarios),
        ),
        _Acceso(
          icono: Icons.inbox_outlined,
          etiqueta: 'Solicitudes',
          alTocar: () => context.push(Rutas.solicitudes),
        ),
        _Acceso(
          icono: Icons.vaccines_outlined,
          etiqueta: 'Vacunas',
          alTocar: () => context.go(Rutas.vacunas),
        ),
      ],
    ),
  );
}

class _Acceso extends StatelessWidget {
  const _Acceso({
    required this.icono,
    required this.etiqueta,
    required this.alTocar,
  });

  final IconData icono;
  final String etiqueta;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(VetcatRadios.m),
    onTap: alTocar,
    child: Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.xs),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: VetcatColores.suave,
              borderRadius: BorderRadius.circular(VetcatRadios.l),
            ),
            child: Icon(icono, color: VetcatColores.principalOscuro),
          ),
          const SizedBox(height: VetcatEspaciado.xs),
          Text(etiqueta, style: Theme.of(context).textTheme.labelMedium),
        ],
      ),
    ),
  );
}

/// Aviso de cancelaciones pedidas por clientes. Sin pendientes, o si la
/// lista falla, no ocupa espacio: la bandeja sigue en la agenda.
class _AvisoDeCancelaciones extends ConsumerWidget {
  const _AvisoDeCancelaciones();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = ref.watch(cancelacionesPendientesProvider).value?.length;
    if (total == null || total == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        VetcatEspaciado.m,
        VetcatEspaciado.m,
        VetcatEspaciado.m,
        0,
      ),
      child: Card(
        margin: EdgeInsets.zero,
        color: VetcatColores.durazno,
        child: ListTile(
          leading: const Icon(Icons.event_busy, color: VetcatColores.aviso),
          title: Text(
            total == 1
                ? '1 cancelación pedida por un cliente'
                : '$total cancelaciones pedidas por clientes',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(Rutas.cancelaciones),
        ),
      ),
    );
  }
}

/// Aviso de dosis vencidas (VAC-007) que lleva a la pantalla de Vacunas.
/// Sin vencidas, sin permiso o si la lista falla, no ocupa espacio.
class _AvisoDeVacunas extends ConsumerWidget {
  const _AvisoDeVacunas();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = ref
        .watch(alertasDeVacunasProvider)
        .value
        ?.where((a) => a.vencida)
        .length;
    if (total == null || total == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        VetcatEspaciado.m,
        VetcatEspaciado.m,
        VetcatEspaciado.m,
        0,
      ),
      child: Card(
        margin: EdgeInsets.zero,
        color: VetcatColores.durazno,
        child: ListTile(
          leading: const Icon(Icons.vaccines, color: VetcatColores.error),
          title: Text(total == 1 ? '1 dosis vencida' : '$total dosis vencidas'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.go(Rutas.vacunas),
        ),
      ),
    );
  }
}

class _Seccion extends StatelessWidget {
  const _Seccion({required this.titulo, required this.hijo});

  final String titulo;
  final Widget hijo;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      VetcatEspaciado.m,
      VetcatEspaciado.l,
      VetcatEspaciado.m,
      0,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            titulo,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: VetcatTipografia.pesoEnfasis),
          ),
        ),
        const SizedBox(height: VetcatEspaciado.s),
        hijo,
      ],
    ),
  );
}

class _Fallo extends StatelessWidget {
  const _Fallo(this.error, {required this.alReintentar});

  final Object error;
  final VoidCallback alReintentar;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.m),
      child: Row(
        children: [
          Expanded(child: Text(_texto(error))),
          TextButton(onPressed: alReintentar, child: const Text('Reintentar')),
        ],
      ),
    ),
  );
}

/// La siguiente cita destacada y el resto del día debajo.
class _CitasDelDia extends StatelessWidget {
  const _CitasDelDia(this.citas, {required this.ahora});

  final List<CitaResponse> citas;
  final DateTime ahora;

  @override
  Widget build(BuildContext context) {
    if (citas.isEmpty) {
      return Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          leading: const Icon(
            Icons.event_available,
            color: VetcatColores.principal,
          ),
          title: const Text('No hay citas para hoy.'),
          trailing: TextButton(
            onPressed: () => context.push(Rutas.nuevaCita),
            child: const Text('Agendar'),
          ),
        ),
      );
    }
    final siguiente = citas
        .where((c) => _sigueAbierta(c) && c.fin.isAfter(ahora))
        .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (siguiente != null) _Siguiente(siguiente, ahora: ahora),
        for (final c in citas)
          if (c != siguiente)
            _FilaDeCita(c, pasada: !c.fin.isAfter(ahora) || !_sigueAbierta(c)),
      ],
    );
  }
}

class _Siguiente extends StatelessWidget {
  const _Siguiente(this.cita, {required this.ahora});

  final CitaResponse cita;
  final DateTime ahora;

  String get _cuando {
    if (!cita.inicio.isAfter(ahora)) return 'AHORA';
    // Se redondea hacia arriba: a 30 s de empezar aún dice «en 1 min».
    final minutos = (cita.inicio.difference(ahora).inSeconds + 59) ~/ 60;
    if (minutos <= 60) return 'SIGUIENTE · en $minutos min';
    return 'SIGUIENTE · ${_hora(cita.inicio)}';
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: VetcatEspaciado.s),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(VetcatRadios.xl),
        side: const BorderSide(color: VetcatColores.principal, width: 2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(VetcatRadios.xl),
        onTap: () => abrirFichaDeCita(context, cita),
        child: Padding(
          padding: const EdgeInsets.all(VetcatEspaciado.m),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: VetcatColores.suave,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.pets, color: VetcatColores.principal),
              ),
              const SizedBox(width: VetcatEspaciado.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _cuando,
                      style: textos.labelMedium?.copyWith(
                        color: VetcatColores.principal,
                        fontWeight: VetcatTipografia.pesoEnfasis,
                      ),
                    ),
                    Text(
                      [
                        cita.mascotaEtiqueta,
                        if (cita.motivo != null && cita.motivo!.isNotEmpty)
                          cita.motivo!,
                      ].join(' · '),
                      style: textos.titleMedium?.copyWith(
                        fontWeight: VetcatTipografia.pesoEnfasis,
                      ),
                    ),
                    Text(
                      [
                        '${_hora(cita.inicio)} – ${_hora(cita.fin)}',
                        cita.lugarEtiqueta,
                        if (cita.propietarioNombre != null)
                          cita.propietarioNombre!,
                      ].join(' · '),
                      style: textos.bodySmall?.copyWith(
                        color: VetcatColores.textoSecundario,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilaDeCita extends StatelessWidget {
  const _FilaDeCita(this.cita, {required this.pasada});

  final CitaResponse cita;

  /// Ya terminó o ya no está abierta: se atenúa, pero sigue a la vista.
  final bool pasada;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final color = colorDeEstado(cita.estado);
    return Opacity(
      opacity: pasada ? 0.6 : 1,
      child: Card(
        margin: const EdgeInsets.only(bottom: VetcatEspaciado.s),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => abrirFichaDeCita(context, cita),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 5, color: color),
                Padding(
                  padding: const EdgeInsets.all(VetcatEspaciado.m),
                  child: Text(
                    _hora(cita.inicio),
                    style: textos.titleSmall?.copyWith(
                      fontWeight: VetcatTipografia.pesoEnfasis,
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: VetcatEspaciado.s,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(cita.mascotaEtiqueta, style: textos.titleSmall),
                        Text(
                          [
                            cita.lugarEtiqueta,
                            if (cita.motivo != null && cita.motivo!.isNotEmpty)
                              cita.motivo!,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textos.bodySmall?.copyWith(
                            color: VetcatColores.textoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // El estado va siempre con texto: el color solo refuerza.
                Padding(
                  padding: const EdgeInsets.only(right: VetcatEspaciado.m),
                  child: Center(
                    child: Text(
                      textoDeEstado(cita.estado),
                      style: textos.labelMedium?.copyWith(
                        color: color,
                        fontWeight: VetcatTipografia.pesoEnfasis,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
