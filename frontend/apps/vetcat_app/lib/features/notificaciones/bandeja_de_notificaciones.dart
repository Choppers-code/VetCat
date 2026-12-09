import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../navegacion/destinos.dart';
import '../propietarios/pantallas_de_propietarios.dart' show textoDeError;
import 'detalle_de_cita.dart';
import 'repositorio_de_notificaciones.dart';

/// Pantalla del elemento que menciona [aviso] en la vista actual, o `null` si
/// no lleva a ninguna. Solo navega: al abrirlo, el backend vuelve a decidir si
/// la persona puede verlo.
///
/// Las citas con id abren su detalle ([abrirDetalleDeCita]); esto es el respaldo
/// de los avisos antiguos que no lo traen.
String? destinoDe(Notificacion aviso, {required bool deCliente}) =>
    switch (aviso.referenciaTipo) {
      'cita' => deCliente ? Rutas.clienteCitas : Rutas.agenda,
      // #524 emite solicitud_cancelacion; solicitud se mantiene por
      // compatibilidad con los avisos ya guardados.
      'solicitud' || 'solicitud_cancelacion' =>
        deCliente ? Rutas.clienteCitas : Rutas.solicitudes,
      _ => null,
    };

/// Campana de la barra superior con los avisos sin leer (NOT-005). Si el
/// contador falla se muestra sin número: no es motivo para tapar la pantalla.
class CampanaDeNotificaciones extends ConsumerWidget {
  const CampanaDeNotificaciones({required this.ruta, super.key});

  /// La bandeja de la vista actual.
  final String ruta;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final noLeidas = ref.watch(noLeidasProvider).value ?? 0;
    return IconButton(
      tooltip: noLeidas == 0
          ? 'Notificaciones'
          : 'Notificaciones: $noLeidas sin leer',
      onPressed: () => context.push(ruta),
      icon: Badge(
        isLabelVisible: noLeidas > 0,
        label: Text(noLeidas > 99 ? '99+' : '$noLeidas'),
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}

/// Bandeja de avisos: de la más reciente a la más antigua, con las no leídas
/// destacadas. Abrir una la marca como leída y lleva a lo que menciona.
class PantallaDeNotificaciones extends ConsumerWidget {
  const PantallaDeNotificaciones({required this.deCliente, super.key});

  final bool deCliente;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // El contador se pide cada minuto; si cambia con la bandeja abierta, la
    // lista se vuelve a pedir para no enseñar un aviso nuevo como ausente.
    ref.listen(noLeidasProvider, (antes, ahora) {
      if (antes?.value != null && antes?.value != ahora.value) {
        ref.invalidate(bandejaProvider);
      }
    });
    final bandeja = ref.watch(bandejaProvider);
    final hayNoLeidas =
        bandeja.value?.avisos.any((a) => !a.leida) ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            VetcatEspaciado.m,
            VetcatEspaciado.m,
            VetcatEspaciado.s,
            0,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Notificaciones',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              TextButton(
                onPressed: hayNoLeidas
                    ? () => _actuar(context, ref, (r) => r.marcarTodasLeidas())
                    : null,
                child: const Text('Marcar todas como leídas'),
              ),
            ],
          ),
        ),
        Expanded(
          child: bandeja.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => VetcatMensaje(
              textoDeError(e),
              alReintentar: () => ref.invalidate(bandejaProvider),
            ),
            data: (estado) => estado.avisos.isEmpty
                ? const VetcatMensaje('No tienes notificaciones.')
                : RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(noLeidasProvider);
                      return ref.refresh(bandejaProvider.future);
                    },
                    child: ListView(
                      children: [
                        for (final aviso in estado.avisos)
                          _FilaDeAviso(
                            aviso: aviso,
                            alAbrir: () => _abrir(context, ref, aviso),
                          ),
                        if (estado.hayMas)
                          _PieDePagina(
                            cargando: estado.cargandoMas,
                            error: estado.errorAlCargarMas,
                            alCargarMas: () => ref
                                .read(bandejaProvider.notifier)
                                .cargarMas(),
                          ),
                      ],
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Future<void> _abrir(
    BuildContext context,
    WidgetRef ref,
    Notificacion aviso,
  ) async {
    final citaId = aviso.referenciaTipo == 'cita' ? aviso.referenciaId : null;
    final destino = citaId == null
        ? destinoDe(aviso, deCliente: deCliente)
        : null;
    final router = GoRouter.of(context);
    if (!aviso.leida) {
      final bien = await _actuar(context, ref, (r) => r.marcarLeida(aviso.id));
      if (!bien) return;
    }
    if (citaId != null) {
      if (!context.mounted) return;
      await abrirDetalleDeCita(context, id: citaId, deCliente: deCliente);
    } else if (destino != null) {
      router.go(destino);
    }
  }

  /// Corre [accion] y refresca la bandeja y el contador. Devuelve si salió
  /// bien; si no, lo dice con el texto fijo del error.
  Future<bool> _actuar(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function(RepositorioDeNotificaciones r) accion,
  ) async {
    final mensajero = ScaffoldMessenger.of(context);
    try {
      await accion(ref.read(repositorioDeNotificacionesProvider));
      return true;
    } on Object catch (e) {
      mensajero.showSnackBar(SnackBar(content: Text(textoDeError(e))));
      return false;
    } finally {
      ref
        ..invalidate(bandejaProvider)
        ..invalidate(noLeidasProvider);
    }
  }
}

class _FilaDeAviso extends StatelessWidget {
  const _FilaDeAviso({required this.aviso, required this.alAbrir});

  final Notificacion aviso;
  final VoidCallback alAbrir;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final f = aviso.creadaEn;
    String dos(int n) => n.toString().padLeft(2, '0');
    return ListTile(
      onTap: alAbrir,
      leading: Icon(
        aviso.leida ? Icons.notifications_none : Icons.notifications_active,
        color: aviso.leida
            ? VetcatColores.textoSecundario
            : VetcatColores.principal,
      ),
      title: Text(
        aviso.titulo,
        // Mismo tamaño leído o no: solo cambia el peso.
        style: aviso.leida
            ? textos.bodyLarge
            : textos.bodyLarge?.copyWith(
                fontWeight: VetcatTipografia.pesoEnfasis,
              ),
      ),
      subtitle: Text(aviso.texto),
      trailing: Text(
        '${dos(f.day)}/${dos(f.month)} ${dos(f.hour)}:${dos(f.minute)}',
        style: textos.labelSmall?.copyWith(
          color: VetcatColores.textoSecundario,
        ),
      ),
    );
  }
}

/// Final de la lista: pide la página siguiente o deja reintentar si falló.
class _PieDePagina extends StatelessWidget {
  const _PieDePagina({
    required this.cargando,
    required this.error,
    required this.alCargarMas,
  });

  final bool cargando;
  final Object? error;
  final VoidCallback alCargarMas;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.m),
      child: Column(
        children: [
          if (error != null) ...[
            Text(
              textoDeError(error!),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: VetcatColores.textoSecundario,
              ),
            ),
            const SizedBox(height: VetcatEspaciado.s),
          ],
          TextButton(
            onPressed: cargando ? null : alCargarMas,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (cargando) ...[
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: VetcatEspaciado.s),
                ],
                Text(error == null ? 'Cargar más' : 'Reintentar'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
