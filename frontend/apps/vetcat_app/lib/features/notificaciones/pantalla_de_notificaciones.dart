import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../expediente/repositorio_de_expediente.dart';
import 'repositorio_de_notificaciones.dart';

/// Fecha y hora de un aviso en la hora del dispositivo: 08/12/2026 · 09:30.
String fechaDeAviso(DateTime fecha) {
  final f = fecha.toLocal();
  String dos(int n) => n.toString().padLeft(2, '0');
  return '${dos(f.day)}/${dos(f.month)}/${f.year} · '
      '${dos(f.hour)}:${dos(f.minute)}';
}

/// Bandeja de avisos del usuario en la clínica activa (NOT-009): del más
/// reciente al más antiguo, con su estado de lectura. El texto viene del
/// backend; la app no calcula contadores ni muestra datos clínicos.
class PantallaDeNotificaciones extends ConsumerStatefulWidget {
  const PantallaDeNotificaciones({super.key});

  @override
  ConsumerState<PantallaDeNotificaciones> createState() =>
      _PantallaDeNotificacionesState();
}

class _PantallaDeNotificacionesState
    extends ConsumerState<PantallaDeNotificaciones> {
  bool _trabajando = false;

  /// Ejecuta una acción y relee lista y contador del backend. Todo lo que
  /// hace falta después del `await` se toma antes: la pantalla puede cerrarse
  /// mientras el backend responde.
  Future<void> _ejecutar(
    Future<void> Function(RepositorioDeNotificaciones) accion,
  ) async {
    final mensajero = ScaffoldMessenger.of(context);
    final contenedor = ProviderScope.containerOf(context, listen: false);
    final repositorio = ref.read(repositorioDeNotificacionesProvider);
    setState(() => _trabajando = true);
    var hecho = false;
    try {
      await accion(repositorio);
      hecho = true;
    } on Object catch (e) {
      mensajero.showSnackBar(SnackBar(content: Text(textoDeNotificacion(e))));
    }
    // Solo con éxito: un fallo no debe borrar la lista que ya se ve.
    if (hecho) {
      contenedor
        ..invalidate(bandejaDeNotificacionesProvider)
        ..invalidate(contadorDeNotificacionesProvider);
    }
    if (mounted) setState(() => _trabajando = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!tieneNotificaciones(ref.watch(rolesProvider))) {
      return Scaffold(
        appBar: AppBar(title: const Text('Avisos')),
        body: const VetcatMensaje(
          'La bandeja de avisos es para cliente y veterinario.',
        ),
      );
    }
    final bandeja = ref.watch(bandejaDeNotificacionesProvider);
    final noLeidas = bandeja.value?.noLeidas ?? 0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Avisos'),
        actions: [
          IconButton(
            tooltip: 'Marcar todas como leídas',
            onPressed: _trabajando || noLeidas == 0
                ? null
                : () => _ejecutar((r) async {
                    await r.marcarTodasLeidas();
                  }),
            icon: const Icon(Icons.done_all),
          ),
        ],
      ),
      body: bandeja.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => VetcatMensaje(
          textoDeNotificacion(e),
          alReintentar: () => ref.invalidate(bandejaDeNotificacionesProvider),
        ),
        data: (b) => b.notificaciones.isEmpty
            ? const VetcatMensaje('No tienes avisos por ahora.')
            : ListView.separated(
                padding: const EdgeInsets.all(VetcatEspaciado.m),
                itemCount: b.notificaciones.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: VetcatEspaciado.s),
                itemBuilder: (_, i) {
                  final aviso = b.notificaciones[i];
                  return _Aviso(
                    key: ValueKey(aviso.id),
                    aviso: aviso,
                    alMarcarLeida: _trabajando
                        ? null
                        : () => _ejecutar((r) => r.marcarLeida(aviso.id)),
                  );
                },
              ),
      ),
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso({required this.aviso, this.alMarcarLeida, super.key});

  final Notificacion aviso;
  final VoidCallback? alMarcarLeida;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final titulo = aviso.titulo.trim();
    final detalle = aviso.texto.trim();
    return Card(
      // Las no leídas se destacan; el estado también va escrito.
      color: aviso.leida ? null : VetcatColores.suave,
      child: ListTile(
        leading: Icon(
          aviso.leida ? Icons.notifications_none : Icons.notifications_active,
          color: aviso.leida
              ? VetcatColores.textoSecundario
              : VetcatColores.principal,
        ),
        title: Text(
          titulo.isEmpty ? detalle : titulo,
          style: aviso.leida
              ? null
              : tema.textTheme.bodyLarge?.copyWith(
                  fontWeight: VetcatTipografia.pesoEnfasis,
                ),
        ),
        subtitle: Text(
          [
            if (titulo.isNotEmpty && detalle.isNotEmpty) detalle,
            '${aviso.leida ? 'Leída' : 'Sin leer'} · ${fechaDeAviso(aviso.creadaEn)}',
          ].join('\n'),
        ),
        isThreeLine: titulo.isNotEmpty && detalle.isNotEmpty,
        trailing: aviso.leida
            ? null
            : IconButton(
                tooltip: 'Marcar como leída',
                onPressed: alMarcarLeida,
                icon: const Icon(Icons.mark_email_read_outlined),
              ),
      ),
    );
  }
}
