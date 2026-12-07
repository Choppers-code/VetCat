import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../navegacion/destinos.dart';
import '../propietarios/pantallas_de_propietarios.dart';
import '../sesion/pantalla_de_vinculacion.dart';
import 'mis_citas.dart';
import 'mis_mascotas.dart';
import 'repositorio_del_portal.dart';

/// En 422 el mensaje del sobre es del dominio (por ejemplo, el plan sin
/// portal) y se muestra; el resto lleva el texto fijo de su tipo.
String _texto(Object error) => switch (error) {
  ErrorDeApi(tipo: TipoDeError.entradaInvalida, :final mensaje) => mensaje,
  _ => textoDeError(error),
};

String _saludo(DateTime ahora) => switch (ahora.hour) {
  < 12 => 'Buenos días',
  < 19 => 'Buenas tardes',
  _ => 'Buenas noches',
};

/// Inicio del cliente: sus mascotas y su próxima cita, con lo que ya da el
/// portal (POR-001, POR-002). Nada inventado: lo que no tiene backend no se
/// muestra.
class InicioDeCliente extends ConsumerWidget {
  const InicioDeCliente({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => RefreshIndicator(
    onRefresh: () async {
      ref
        ..invalidate(misMascotasProvider)
        ..invalidate(misCitasProvider(true));
      // Un fallo ya lo muestra su sección: aquí solo se espera a que termine.
      try {
        await Future.wait([
          ref.read(misMascotasProvider.future),
          ref.read(misCitasProvider(true).future),
        ]);
      } on Object {
        return;
      }
    },
    child: ListView(
      padding: const EdgeInsets.only(bottom: VetcatEspaciado.l),
      children: [
        _Cabecera(saludo: _saludo(DateTime.now())),
        const _Seccion(titulo: 'Tus mascotas', hijo: _TusMascotas()),
        const _Seccion(titulo: 'Próxima cita', hijo: _ProximaCita()),
      ],
    ),
  );
}

class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.saludo});

  final String saludo;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        VetcatEspaciado.l,
        VetcatEspaciado.l,
        VetcatEspaciado.l,
        VetcatEspaciado.xl,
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
          Text(
            saludo,
            style: textos.headlineSmall?.copyWith(
              color: VetcatColores.sobrePrincipal,
              fontWeight: VetcatTipografia.pesoEnfasis,
            ),
          ),
          const SizedBox(height: VetcatEspaciado.xs),
          Text(
            'Aquí tienes lo de tus peludos de un vistazo.',
            style: textos.bodyMedium?.copyWith(
              color: VetcatColores.sobrePrincipal,
            ),
          ),
        ],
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

/// Un fallo dentro de una sección: no tapa el resto del inicio.
class _Fallo extends StatelessWidget {
  const _Fallo(this.error, {required this.alReintentar});

  final Object error;
  final VoidCallback alReintentar;

  @override
  Widget build(BuildContext context) => _Tarjeta(
    child: Row(
      children: [
        Expanded(child: Text(_texto(error))),
        TextButton(onPressed: alReintentar, child: const Text('Reintentar')),
      ],
    ),
  );
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({required this.child, this.color = VetcatColores.superficie});

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    color: color,
    child: Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.m),
      child: child,
    ),
  );
}

const _cargando = Padding(
  padding: EdgeInsets.all(VetcatEspaciado.m),
  child: Center(child: CircularProgressIndicator()),
);

class _TusMascotas extends ConsumerWidget {
  const _TusMascotas();

  static const _diametro = 72.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(misMascotasProvider)
      .when(
        loading: () => _cargando,
        error: (e, _) =>
            _Fallo(e, alReintentar: () => ref.invalidate(misMascotasProvider)),
        data: (mascotas) => mascotas.isEmpty
            ? const _SinMascotas()
            : SizedBox(
                height: _diametro + 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: mascotas.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: VetcatEspaciado.m),
                  itemBuilder: (context, i) => _Avatar(mascotas[i]),
                ),
              ),
      );
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.mascota);

  final MascotaPortalResponse mascota;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Ver a ${mascota.nombre}',
    excludeSemantics: true,
    child: InkWell(
      borderRadius: BorderRadius.circular(VetcatRadios.l),
      onTap: () => context.push(Rutas.clienteMascota(mascota.id)),
      child: SizedBox(
        width: _TusMascotas._diametro + VetcatEspaciado.s,
        child: Column(
          children: [
            Container(
              width: _TusMascotas._diametro,
              height: _TusMascotas._diametro,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: VetcatColores.suave,
                border: Border.all(color: VetcatColores.principal, width: 3),
              ),
              clipBehavior: Clip.antiAlias,
              alignment: Alignment.bottomCenter,
              child: RetratoDeMascota(
                mascota.especie,
                tamano: _TusMascotas._diametro - 10,
              ),
            ),
            const SizedBox(height: VetcatEspaciado.xs),
            Text(
              mascota.nombre,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ],
        ),
      ),
    ),
  );
}

class _SinMascotas extends StatelessWidget {
  const _SinMascotas();

  @override
  Widget build(BuildContext context) => _Tarjeta(
    color: VetcatColores.durazno,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Aún no tienes mascotas vinculadas. Pídele a tu clínica un código '
          'de vinculación.',
        ),
        const SizedBox(height: VetcatEspaciado.s),
        FilledButton.icon(
          onPressed: () => abrirVinculacion(context),
          icon: const Icon(Icons.link),
          label: const Text('Tengo un código'),
        ),
      ],
    ),
  );
}

class _ProximaCita extends ConsumerWidget {
  const _ProximaCita();

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(misCitasProvider(true))
      .when(
        loading: () => _cargando,
        error: (e, _) => _Fallo(
          e,
          alReintentar: () => ref.invalidate(misCitasProvider(true)),
        ),
        data: (citas) {
          if (citas.isEmpty) return const _SinCitas();
          // El contrato no fija el orden: la próxima es la que empieza antes.
          final proxima = citas.reduce(
            (a, b) => b.inicio.isBefore(a.inicio) ? b : a,
          );
          return _TarjetaDeCita(proxima, otras: citas.length - 1);
        },
      );
}

class _TarjetaDeCita extends StatelessWidget {
  const _TarjetaDeCita(this.cita, {required this.otras});

  final CitaPortalResponse cita;
  final int otras;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    const sobre = VetcatColores.sobrePrincipal;
    return _Tarjeta(
      color: VetcatColores.principal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.event, color: sobre),
              const SizedBox(width: VetcatEspaciado.s),
              Expanded(
                child: Text(
                  cuandoDeCita(cita.inicio),
                  style: textos.titleLarge?.copyWith(
                    color: sobre,
                    fontWeight: VetcatTipografia.pesoEnfasis,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: VetcatEspaciado.xs),
          Text(
            [
              cita.mascotaNombre,
              if (cita.motivo != null && cita.motivo!.isNotEmpty) cita.motivo!,
            ].join(' · '),
            style: textos.bodyLarge?.copyWith(color: sobre),
          ),
          if (cita.tipo == 'DOMICILIO')
            Text(
              'A domicilio',
              style: textos.bodyMedium?.copyWith(color: sobre),
            ),
          const SizedBox(height: VetcatEspaciado.s),
          Row(
            children: [
              // El estado va siempre con texto: el color solo refuerza.
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: VetcatEspaciado.s,
                  vertical: VetcatEspaciado.xs,
                ),
                decoration: BoxDecoration(
                  color: VetcatColores.superficie,
                  borderRadius: BorderRadius.circular(VetcatRadios.pildora),
                ),
                child: Text(
                  textoDeEstado(cita.estado),
                  style: textos.labelMedium?.copyWith(
                    color: colorDeEstado(cita.estado),
                    fontWeight: VetcatTipografia.pesoEnfasis,
                  ),
                ),
              ),
              const Spacer(),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: sobre),
                onPressed: () => context.go(Rutas.clienteCitas),
                child: Text(
                  otras > 0 ? 'Ver mis citas (+$otras)' : 'Ver mis citas',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SinCitas extends StatelessWidget {
  const _SinCitas();

  @override
  Widget build(BuildContext context) => _Tarjeta(
    child: Row(
      children: [
        const Icon(Icons.event_available, color: VetcatColores.principal),
        const SizedBox(width: VetcatEspaciado.m),
        const Expanded(child: Text('No tienes citas próximas.')),
        TextButton(
          onPressed: () => context.go(Rutas.clienteCitas),
          child: const Text('Ver mis citas'),
        ),
      ],
    ),
  );
}
