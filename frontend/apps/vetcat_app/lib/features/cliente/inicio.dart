import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../navegacion/destinos.dart';
import '../sesion/controlador_de_clinica.dart';
import 'pedir_cita.dart';
import 'repositorio_del_portal.dart';
import 'textos_del_portal.dart';

/// Una sección de la barra inferior de la vista de cliente.
class _Seccion {
  const _Seccion(this.ruta, this.etiqueta, this.icono, this.iconoActivo);

  final String ruta;
  final String etiqueta;
  final IconData icono;
  final IconData iconoActivo;
}

const _secciones = [
  _Seccion(Rutas.cliente, 'Inicio', Icons.home_outlined, Icons.home),
  _Seccion(Rutas.clienteMascotas, 'Mascotas', Icons.pets_outlined, Icons.pets),
  _Seccion(Rutas.clienteCitas, 'Citas', Icons.event_outlined, Icons.event),
  _Seccion(Rutas.clientePerfil, 'Perfil', Icons.person_outline, Icons.person),
];

/// Lo común a todas las pantallas de la vista: la barra inferior.
class MarcoDeCliente extends StatelessWidget {
  const MarcoDeCliente({required this.hijo, super.key});

  final Widget hijo;

  @override
  Widget build(BuildContext context) {
    final ubicacion = GoRouterState.of(context).uri.path;
    // Una pantalla dentro de una sección (la ficha de una mascota) deja
    // resaltada su sección. Inicio es la raíz de todas: se prueba al final.
    final actual = _secciones.indexWhere(
      (s) => s.ruta != Rutas.cliente && Rutas.pertenece(ubicacion, s.ruta),
    );
    // «Atrás» vuelve a la pantalla anterior si la hay; fuera de Inicio, sin
    // anterior, lleva a Inicio; en Inicio sale de la app. Si hay un menú
    // abierto, solo lo cierra.
    return PopScope(
      canPop: ubicacion == Rutas.cliente,
      onPopInvokedWithResult: (salio, _) {
        if (salio) return;
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(Rutas.cliente);
        }
      },
      child: Scaffold(
        body: hijo,
        bottomNavigationBar: NavigationBar(
          selectedIndex: actual < 0 ? 0 : actual,
          onDestinationSelected: (i) => context.go(_secciones[i].ruta),
          destinations: [
            for (final s in _secciones)
              NavigationDestination(
                icon: Icon(s.icono),
                selectedIcon: Icon(s.iconoActivo),
                label: s.etiqueta,
              ),
          ],
        ),
      ),
    );
  }
}

/// Cuántos elementos caben en cada resumen del inicio.
const _maximoResumen = 3;

/// Inicio del cliente (POR-001, POR-002): bienvenida, accesos y un resumen de
/// sus próximas citas y mascotas. Nunca muestra datos clínicos ni de ejemplo.
class InicioDeCliente extends ConsumerWidget {
  const InicioDeCliente({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clinica = ref.watch(
      clinicaProvider.select((e) => e is EnClinica ? e.sesion.nombre : null),
    );
    final citas = ref.watch(misCitasProvider(true));
    final mascotas = ref.watch(misMascotasProvider);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(VetcatEspaciado.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Bienvenida(clinica: clinica),
          const SizedBox(height: VetcatEspaciado.l),
          FilledButton.icon(
            onPressed: () => abrirPedirCita(context, ref),
            icon: const Icon(Icons.add),
            label: const Text('Pedir cita'),
          ),
          const SizedBox(height: VetcatEspaciado.m),
          Row(
            children: [
              Expanded(
                child: _Acceso(
                  icono: Icons.pets,
                  titulo: 'Ver mascotas',
                  alTocar: () => context.go(Rutas.clienteMascotas),
                ),
              ),
              const SizedBox(width: VetcatEspaciado.m),
              Expanded(
                child: _Acceso(
                  icono: Icons.event,
                  titulo: 'Ver citas',
                  alTocar: () => context.go(Rutas.clienteCitas),
                ),
              ),
            ],
          ),
          _TituloDeSeccion(
            titulo: 'Próximas citas',
            alVerTodas: () => context.go(Rutas.clienteCitas),
          ),
          citas.when(
            loading: () => const _Cargando(),
            error: (e, _) => VetcatMensaje(
              textoDelPortal(e),
              alReintentar: () => ref.invalidate(misCitasProvider(true)),
            ),
            data: (lista) => lista.isEmpty
                ? const VetcatMensaje('No tienes citas próximas.')
                : _ResumenDeCitas(lista),
          ),
          _TituloDeSeccion(
            titulo: 'Mis mascotas',
            alVerTodas: () => context.go(Rutas.clienteMascotas),
          ),
          mascotas.when(
            loading: () => const _Cargando(),
            error: (e, _) => VetcatMensaje(
              textoDelPortal(e),
              alReintentar: () => ref.invalidate(misMascotasProvider),
            ),
            data: (lista) => lista.isEmpty
                ? const VetcatMensaje(mensajeSinMascotas)
                : _ResumenDeMascotas(lista),
          ),
        ],
      ),
    );
  }
}

/// Marca, ilustraciones y saludo. El nombre de la clínica viene de la sesión
/// abierta; no hay nombres de persona en el token.
class _Bienvenida extends StatelessWidget {
  const _Bienvenida({this.clinica});

  final String? clinica;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Column(
      children: [
        const FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              VetcatPerro(tamano: 64),
              SizedBox(width: VetcatEspaciado.s),
              VetcatMarca(),
              SizedBox(width: VetcatEspaciado.s),
              VetcatGato(tamano: 56),
            ],
          ),
        ),
        const SizedBox(height: VetcatEspaciado.m),
        Text(
          'Hola, te damos la bienvenida',
          style: textos.titleMedium,
          textAlign: TextAlign.center,
        ),
        if (clinica != null) ...[
          const SizedBox(height: VetcatEspaciado.xs),
          Text(
            clinica!,
            style: textos.bodyMedium?.copyWith(
              color: VetcatColores.textoSecundario,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}

/// Tarjeta grande que lleva a una sección.
class _Acceso extends StatelessWidget {
  const _Acceso({
    required this.icono,
    required this.titulo,
    required this.alTocar,
  });

  final IconData icono;
  final String titulo;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.all(VetcatEspaciado.m),
          child: Column(
            children: [
              Icon(
                icono,
                size: VetcatEspaciado.xl,
                color: tema.colorScheme.primary,
              ),
              const SizedBox(height: VetcatEspaciado.s),
              Text(titulo, style: tema.textTheme.labelLarge),
            ],
          ),
        ),
      ),
    );
  }
}

class _TituloDeSeccion extends StatelessWidget {
  const _TituloDeSeccion({required this.titulo, this.alVerTodas});

  final String titulo;
  final VoidCallback? alVerTodas;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(
        top: VetcatEspaciado.l,
        bottom: VetcatEspaciado.s,
      ),
      child: Row(
        children: [
          Expanded(child: Text(titulo, style: tema.textTheme.titleMedium)),
          if (alVerTodas != null)
            TextButton(onPressed: alVerTodas, child: const Text('Ver todas')),
        ],
      ),
    );
  }
}

class _Cargando extends StatelessWidget {
  const _Cargando();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(VetcatEspaciado.m),
    child: Center(child: CircularProgressIndicator()),
  );
}

/// Las próximas citas, sin consultorio, veterinario ni datos clínicos.
class _ResumenDeCitas extends StatelessWidget {
  const _ResumenDeCitas(this.citas);

  final List<CitaPortalResponse> citas;

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      children: [
        for (final (i, c) in citas.take(_maximoResumen).indexed) ...[
          if (i > 0) const Divider(),
          ListTile(
            leading: const Icon(Icons.event),
            title: Text(c.mascotaNombre),
            subtitle: Text('${cuando(c.inicio)} · ${estadoDeCita(c.estado)}'),
          ),
        ],
      ],
    ),
  );
}

/// Las mascotas vinculadas, solo con sus datos generales.
class _ResumenDeMascotas extends StatelessWidget {
  const _ResumenDeMascotas(this.mascotas);

  final List<MascotaPortalResponse> mascotas;

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      children: [
        for (final (i, m) in mascotas.take(_maximoResumen).indexed) ...[
          if (i > 0) const Divider(),
          ListTile(
            leading: const Icon(Icons.pets),
            title: Text(m.nombre),
            subtitle: Text(m.especie.etiqueta),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(Rutas.clienteMascota(m.id)),
          ),
        ],
      ],
    ),
  );
}
