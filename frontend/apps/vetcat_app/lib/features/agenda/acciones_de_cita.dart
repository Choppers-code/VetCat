import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../expediente/repositorio_de_expediente.dart';
import 'dialogo_de_motivo.dart';
import 'formulario_de_cita.dart';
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
    // Todo lo que hace falta después del `await` se toma antes: la hoja puede
    // cerrarse mientras el backend responde, y entonces `ref` ya no sirve.
    final mensajes = ScaffoldMessenger.of(context);
    final contenedor = ProviderScope.containerOf(context, listen: false);
    final repositorio = ref.read(repositorioDeSolicitudesProvider);
    setState(() => _trabajando = true);
    var aceptado = false;
    try {
      await accion(repositorio);
      aceptado = true;
    } on Object catch (e) {
      mensajes.showSnackBar(SnackBar(content: Text(textoDeSolicitud(e))));
    }
    // Con éxito la cita cambió; con error otra persona pudo cambiarla. En los
    // dos casos se vuelve a leer la lista.
    contenedor
      ..invalidate(agendaProvider)
      ..invalidate(solicitudesPendientesProvider);
    if (!mounted) return;
    if (aceptado) widget.alTerminar?.call();
    setState(() => _trabajando = false);
  }

  /// Abre el formulario con la cita; al guardar, la ficha se cierra.
  Future<void> _reprogramar() async {
    final guardada = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FormularioDeCita(original: widget.cita),
      ),
    );
    if (guardada == true && mounted) widget.alTerminar?.call();
  }

  /// Pide el motivo (obligatorio, lo ve el propietario) y cancela.
  Future<void> _cancelar() async {
    final motivo = await pedirMotivo(
      context,
      titulo: 'Cancelar la cita',
      confirmar: 'Cancelar cita',
      etiqueta: 'Motivo (lo verá el propietario)',
    );
    if (motivo == null || !mounted) return;
    await _cambiar((r) => r.cancelar(widget.cita.id, motivo));
  }

  @override
  Widget build(BuildContext context) {
    final cita = widget.cita;
    if (!esMiCita(ref, cita)) return const SizedBox.shrink();
    final empezo = !cita.inicio.isAfter(ref.watch(ahoraProvider));
    // Reprogramar solo cubre citas en consultorio: el formulario no tiene
    // dirección.
    final reprogramable =
        cita.tipo == TipoDeCita.consultorio &&
        (cita.estado == EstadoDeCita.pendiente ||
            cita.estado == EstadoDeCita.confirmada ||
            cita.estado == EstadoDeCita.noAsistio);
    final cancelable =
        cita.estado == EstadoDeCita.pendiente ||
        cita.estado == EstadoDeCita.confirmada ||
        cita.estado == EstadoDeCita.noAsistio;
    final botones = <Widget>[
      if (cita.estado == EstadoDeCita.pendiente)
        FilledButton.icon(
          onPressed: _trabajando
              ? null
              : () => _cambiar((r) => r.confirmar(cita.id)),
          icon: const Icon(Icons.check),
          label: const Text('Confirmar'),
        ),
      if (cita.estado == EstadoDeCita.confirmada && empezo)
        OutlinedButton.icon(
          onPressed: _trabajando
              ? null
              : () => _cambiar((r) => r.marcarNoAsistio(cita.id)),
          icon: const Icon(Icons.person_off_outlined),
          label: const Text('No asistió'),
        ),
      if (reprogramable)
        OutlinedButton.icon(
          onPressed: _trabajando ? null : _reprogramar,
          icon: const Icon(Icons.event_repeat),
          label: const Text('Reprogramar'),
        ),
      if (cancelable)
        OutlinedButton.icon(
          onPressed: _trabajando ? null : _cancelar,
          icon: const Icon(Icons.event_busy_outlined),
          label: const Text('Cancelar cita'),
        ),
    ];
    if (botones.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: VetcatEspaciado.s),
      child: Wrap(
        spacing: VetcatEspaciado.s,
        runSpacing: VetcatEspaciado.s,
        children: botones,
      ),
    );
  }
}
