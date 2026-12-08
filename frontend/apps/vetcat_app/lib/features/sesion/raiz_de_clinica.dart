import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../navegacion/destinos.dart';
import '../../navegacion/permisos.dart';
import '../../navegacion/sin_permiso.dart';
import '../../navegacion/sin_portal.dart';
import '../../sesion/pantallas_de_sesion.dart';
import '../notificaciones/campana_de_notificaciones.dart';
import 'controlador_de_clinica.dart';
import 'funciones.dart';
import 'menu_de_sesion.dart';
import 'pantallas_de_clinica.dart';
import 'vista.dart';

/// Pantalla según el estado de la clínica, ya con la identidad abierta.
class RaizDeClinica extends ConsumerWidget {
  const RaizDeClinica({
    required this.ubicacion,
    required this.vistas,
    super.key,
  });

  final String ubicacion;
  final Widget vistas;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(clinicaProvider)) {
      CargandoClinicas() => const SinVistas(PantallaDeCarga()),
      SinClinicas() => const SinVistas(PantallaSinClinicas()),
      ErrorDeCarga(:final mensaje) => SinVistas(
        PantallaErrorDeCarga(mensaje: mensaje),
      ),
      final ElegirClinica e => SinVistas(PantallaDeClinicas(estado: e)),
      // La clave destruye el estado de los widgets de la clínica anterior.
      final EnClinica e => AreaDeClinica(
        key: ValueKey(e.sesion.clinicaId),
        estado: e,
        ubicacion: ubicacion,
        vistas: vistas,
      ),
    };
  }
}

/// Marco de la clínica activa. Antes de mostrar nada lleva el router al inicio
/// de la vista actual, para que no aparezca una ruta de otra clínica, de otra
/// sesión o de la otra vista. Después, una ruta que los roles no permiten
/// muestra «No tienes permiso» (#148).
class AreaDeClinica extends ConsumerStatefulWidget {
  const AreaDeClinica({
    required this.estado,
    required this.ubicacion,
    required this.vistas,
    super.key,
  });

  final EnClinica estado;
  final String ubicacion;
  final Widget vistas;

  @override
  ConsumerState<AreaDeClinica> createState() => _AreaDeClinicaState();
}

class _AreaDeClinicaState extends ConsumerState<AreaDeClinica> {
  bool _situada = false;

  @override
  Widget build(BuildContext context) {
    final vista = ref.watch(vistaProvider);
    final destino = vista == Vista.profesional
        ? Rutas.veterinario
        : Rutas.cliente;
    final permitida = puedeVer(widget.estado.sesion.roles, widget.ubicacion);
    // Sin la función del portal, la vista de cliente no se abre (POR-001).
    final sinPortal =
        permitida &&
        Rutas.pertenece(widget.ubicacion, Rutas.cliente) &&
        !portalDisponible(ref.watch(funcionesProvider));
    // Una ruta permitida de la otra vista se cambia por el inicio de la actual.
    if (!_situada ||
        (permitida && !Rutas.pertenece(widget.ubicacion, destino))) {
      // No se puede navegar mientras se construye.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.go(destino);
        setState(() => _situada = true);
      });
      return const SinVistas(PantallaDeCarga());
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.estado.sesion.nombre),
        actions: [
          // Sin portal la campana llevaría a «sin portal»: no se dibuja. Con
          // portal, solo aparece para cliente y veterinario (NOT-009).
          if (!sinPortal)
            CampanaDeNotificaciones(
              ruta: vista == Vista.profesional
                  ? Rutas.notificaciones
                  : Rutas.clienteNotificaciones,
            ),
          MenuDeSesion(estado: widget.estado),
        ],
      ),
      body: sinPortal
          ? const PantallaSinPortal()
          : permitida
          ? widget.vistas
          : _sinPermiso(destino),
    );
  }

  /// Sin las vistas montadas, «atrás» no puede quedar en manos de go_router:
  /// cierra el menú si está abierto y, si no, vuelve al inicio.
  Widget _sinPermiso(String destino) => BackButtonListener(
    onBackButtonPressed: () async {
      if (ModalRoute.of(context)?.isCurrent ?? true) {
        context.go(destino);
      } else {
        Navigator.of(context).pop();
      }
      return true;
    },
    child: PantallaSinPermiso(alVolver: () => context.go(destino)),
  );
}
