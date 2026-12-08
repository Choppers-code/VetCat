import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../navegacion/destinos.dart';
import '../expediente/repositorio_de_expediente.dart';
import '../sesion/vista.dart';
import 'repositorio_de_notificaciones.dart';

/// Fecha y hora de un aviso en la hora del dispositivo: 08/12/2026 · 09:30.
String fechaDeAviso(DateTime fecha) {
  final f = fecha.toLocal();
  String dos(int n) => n.toString().padLeft(2, '0');
  return '${dos(f.day)}/${dos(f.month)}/${f.year} · '
      '${dos(f.hour)}:${dos(f.minute)}';
}

/// Ruta a la que lleva [aviso] desde [vista], o `null` si su referencia no
/// se puede abrir. Solo elige la pantalla: el backend autoriza el recurso.
String? rutaDeAviso(Vista vista, Notificacion aviso) {
  final id = aviso.referenciaId;
  if (id == null) return null;
  return switch ((vista, aviso.referenciaTipo?.toLowerCase())) {
    // El cliente solo tiene la lista del portal: se busca su cita ahí.
    (Vista.cliente, 'cita' || 'solicitud_cancelacion') => Rutas.clienteCita(id),
    // La agenda es donde el personal encuentra la cita.
    (Vista.profesional, 'cita') => Rutas.agenda,
    (Vista.profesional, 'solicitud_cancelacion') => Rutas.cancelacion(id),
    _ => null,
  };
}

/// Bandeja de avisos del usuario en la clínica activa (NOT-009): del más
/// reciente al más antiguo, con su estado de lectura. El texto viene del
/// backend; la app no calcula contadores ni muestra datos clínicos.
class PantallaDeNotificaciones extends ConsumerStatefulWidget {
  const PantallaDeNotificaciones({this.vista = Vista.profesional, super.key});

  /// Vista desde la que se abrió: decide a dónde lleva cada aviso.
  final Vista vista;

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

  /// Lleva al elemento del aviso y, si no estaba leído, lo marca. Sin destino
  /// conocido se avisa y no se inventa una pantalla.
  Future<void> _abrir(Notificacion aviso) async {
    final ruta = rutaDeAviso(widget.vista, aviso);
    if (ruta == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Este aviso no tiene un destino que se pueda abrir.'),
        ),
      );
    } else {
      context.push(ruta);
    }
    if (!aviso.leida) await _ejecutar((r) => r.marcarLeida(aviso.id));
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
        data: (b) {
          if (b.notificaciones.isEmpty) {
            return const VetcatMensaje('No tienes avisos por ahora.');
          }
          return Column(
            children: [
              // El contrato no manda el total: una lista llena solo puede
              // avisar de que quizá haya avisos más antiguos.
              if (b.notificaciones.length >= limiteDeLaBandeja)
                const _AvisoDeTruncado(),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(VetcatEspaciado.m),
                  itemCount: b.notificaciones.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: VetcatEspaciado.s),
                  itemBuilder: (_, i) {
                    final aviso = b.notificaciones[i];
                    return _Aviso(
                      key: ValueKey(aviso.id),
                      aviso: aviso,
                      alAbrir: () => _abrir(aviso),
                      alMarcarLeida: _trabajando
                          ? null
                          : () => _ejecutar((r) => r.marcarLeida(aviso.id)),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Aviso de que la bandeja llegó a su tope y puede haber más antiguos.
class _AvisoDeTruncado extends StatelessWidget {
  const _AvisoDeTruncado();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      VetcatEspaciado.m,
      VetcatEspaciado.m,
      VetcatEspaciado.m,
      0,
    ),
    child: Card(
      color: VetcatColores.durazno,
      child: Padding(
        padding: const EdgeInsets.all(VetcatEspaciado.m),
        child: Text(
          'Se muestran los $limiteDeLaBandeja avisos más recientes. '
          'Puede haber avisos más antiguos.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    ),
  );
}

class _Aviso extends StatelessWidget {
  const _Aviso({
    required this.aviso,
    required this.alAbrir,
    this.alMarcarLeida,
    super.key,
  });

  final Notificacion aviso;
  final VoidCallback alAbrir;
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
        onTap: alAbrir,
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
