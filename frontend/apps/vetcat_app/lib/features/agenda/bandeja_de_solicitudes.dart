import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'acciones_de_cita.dart';
import 'estilo_de_cita.dart';
import 'repositorio_de_agenda.dart';
import 'repositorio_de_solicitudes.dart';

String _dosCifras(int n) => n.toString().padLeft(2, '0');

String _cuando(DateTime d) =>
    '${_dosCifras(d.day)}/${_dosCifras(d.month)}/${d.year} · '
    '${_dosCifras(d.hour)}:${_dosCifras(d.minute)}';

/// Citas que esperan confirmación, de la más próxima a la más lejana
/// (AGE-017). El veterinario confirma las suyas; las de otro veterinario se
/// ven sin botón. Rechazar una solicitud no tiene endpoint todavía.
class BandejaDeSolicitudes extends ConsumerWidget {
  const BandejaDeSolicitudes({super.key});

  static DateTime _hoy(DateTime ahora) =>
      DateTime(ahora.year, ahora.month, ahora.day);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final desde = _hoy(ref.watch(ahoraProvider));
    final pendientes = ref.watch(solicitudesPendientesProvider(desde));
    return Scaffold(
      appBar: AppBar(title: const Text('Solicitudes de cita')),
      body: pendientes.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => VetcatMensaje(
          textoDeSolicitud(e),
          alReintentar: () =>
              ref.invalidate(solicitudesPendientesProvider(desde)),
        ),
        data: (citas) => citas.isEmpty
            ? const VetcatMensaje(
                'No hay solicitudes por confirmar en los próximos '
                '$diasDeLaBandeja días.',
              )
            : ListView.separated(
                padding: const EdgeInsets.all(VetcatEspaciado.m),
                itemCount: citas.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: VetcatEspaciado.s),
                itemBuilder: (_, i) =>
                    _Solicitud(key: ValueKey(citas[i].id), cita: citas[i]),
              ),
      ),
    );
  }
}

class _Solicitud extends ConsumerWidget {
  const _Solicitud({required this.cita, super.key});

  final CitaResponse cita;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(VetcatEspaciado.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_cuando(cita.inicio), style: tema.titleMedium),
            Text(cita.mascotaEtiqueta),
            if (cita.propietarioNombre != null) Text(cita.propietarioNombre!),
            Text(cita.lugarEtiqueta),
            if (cita.motivo != null && cita.motivo!.isNotEmpty)
              Text('Motivo: ${cita.motivo}'),
            if (!esMiCita(ref, cita))
              Text(nombreDeVeterinario(cita.veterinarioId)),
            AccionesDeCita(cita: cita),
          ],
        ),
      ),
    );
  }
}
