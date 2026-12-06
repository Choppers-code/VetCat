import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../expediente/repositorio_de_expediente.dart';
import 'repositorio_de_agenda.dart';
import 'repositorio_de_solicitudes.dart';

/// Si la cita es del usuario con sesión, que es quien puede cambiarle el
/// estado. Solo decide qué botones se ven: el backend vuelve a comprobarlo.
bool esMiCita(WidgetRef ref, CitaResponse cita) {
  final miId = ref.watch(sujetoProvider);
  return miId != null &&
      ref.watch(rolesProvider).contains('veterinario') &&
      cita.veterinarioKeycloakId == miId;
}

/// Botones de estado de una cita: confirmar la pendiente y marcar como no
/// asistida la confirmada que ya empezó. Sin botones, no ocupa espacio.
class AccionesDeCita extends ConsumerStatefulWidget {
  const AccionesDeCita({required this.cita, this.alTerminar, super.key});

  final CitaResponse cita;

  /// Se llama cuando el backend aceptó el cambio.
  final VoidCallback? alTerminar;

  @override
  ConsumerState<AccionesDeCita> createState() => _AccionesDeCitaState();
}

class _AccionesDeCitaState extends ConsumerState<AccionesDeCita> {
  bool _trabajando = false;

  Future<void> _cambiar(
    Future<CitaResponse> Function(RepositorioDeSolicitudes) accion,
  ) async {
    final mensajes = ScaffoldMessenger.of(context);
    setState(() => _trabajando = true);
    try {
      await accion(ref.read(repositorioDeSolicitudesProvider));
      ref
        ..invalidate(agendaProvider)
        ..invalidate(solicitudesPendientesProvider);
      widget.alTerminar?.call();
    } on Object catch (e) {
      mensajes.showSnackBar(SnackBar(content: Text(textoDeSolicitud(e))));
      // Otra persona pudo cambiar la cita: se vuelve a leer la lista.
      ref
        ..invalidate(agendaProvider)
        ..invalidate(solicitudesPendientesProvider);
    } finally {
      if (mounted) setState(() => _trabajando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cita = widget.cita;
    if (!esMiCita(ref, cita)) return const SizedBox.shrink();
    final empezo = !cita.inicio.isAfter(ref.watch(ahoraProvider));
    return switch (cita.estado) {
      EstadoDeCita.pendiente => Padding(
        padding: const EdgeInsets.only(top: VetcatEspaciado.s),
        child: FilledButton.icon(
          onPressed: _trabajando
              ? null
              : () => _cambiar((r) => r.confirmar(cita.id)),
          icon: const Icon(Icons.check),
          label: const Text('Confirmar'),
        ),
      ),
      EstadoDeCita.confirmada when empezo => Padding(
        padding: const EdgeInsets.only(top: VetcatEspaciado.s),
        child: OutlinedButton.icon(
          onPressed: _trabajando
              ? null
              : () => _cambiar((r) => r.marcarNoAsistio(cita.id)),
          icon: const Icon(Icons.person_off_outlined),
          label: const Text('No asistió'),
        ),
      ),
      _ => const SizedBox.shrink(),
    };
  }
}
