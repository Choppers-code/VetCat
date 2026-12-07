import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../../navegacion/permisos.dart';
import '../../sesion/controlador_de_sesion.dart';
import 'controlador_de_clinica.dart';
import 'funciones.dart';
import 'vista.dart';

enum _Accion { cambiarDeClinica, cambiarDeVista, cerrarSesion }

/// La clínica activa con los roles del token de la clínica, no los del listado.
ClinicaDelUsuario clinicaDeLaSesion(EnClinica estado) => estado.clinicas
    .firstWhere((c) => c.id == estado.sesion.clinicaId)
    .copyWith(roles: estado.sesion.roles);

/// Menú mínimo de la clínica activa.
class MenuDeSesion extends ConsumerWidget {
  const MenuDeSesion({required this.estado, super.key});

  final EnClinica estado;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Las opciones salen de los roles del token de la clínica, no de la lista.
    final clinica = clinicaDeLaSesion(estado);
    return PopupMenuButton<_Accion>(
      onSelected: (accion) => switch (accion) {
        _Accion.cambiarDeClinica =>
          ref.read(clinicaProvider.notifier).cambiarDeClinica(),
        _Accion.cambiarDeVista => ref.read(vistaProvider.notifier).alternar(),
        _Accion.cerrarSesion => ref.read(sesionProvider.notifier).cerrar(),
      },
      itemBuilder: (_) => [
        if (estado.puedeCambiarDeClinica)
          const PopupMenuItem(
            value: _Accion.cambiarDeClinica,
            child: Text('Cambiar de clínica'),
          ),
        // La vista de cliente solo existe si el plan incluye el portal.
        if (clinica.puedeCambiarDeVista &&
            portalDisponible(ref.watch(funcionesProvider)))
          const PopupMenuItem(
            value: _Accion.cambiarDeVista,
            child: Text('Cambiar de vista'),
          ),
        const PopupMenuItem(
          value: _Accion.cerrarSesion,
          child: Text('Cerrar sesión'),
        ),
      ],
    );
  }
}
