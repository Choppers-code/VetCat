import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'dialogo_de_motivo.dart';
import 'repositorio_de_agenda.dart';
import 'repositorio_de_cancelaciones.dart';
import 'repositorio_de_solicitudes.dart';

String _dosCifras(int n) => n.toString().padLeft(2, '0');

String _cuando(DateTime d) =>
    '${_dosCifras(d.day)}/${_dosCifras(d.month)}/${d.year} · '
    '${_dosCifras(d.hour)}:${_dosCifras(d.minute)}';

/// Solicitudes de cancelación que hicieron los clientes sobre las citas del
/// veterinario (AGE-009). Aprobar cancela la cita; rechazar la deja como está
/// y el cliente ve el motivo si se escribió uno.
class BandejaDeCancelaciones extends ConsumerWidget {
  const BandejaDeCancelaciones({this.resaltarId, super.key});

  /// Solicitud que trae el aviso abierto (puede ser su id o el de la cita):
  /// se muestra primero y destacada. Si ya no está pendiente, se avisa.
  final int? resaltarId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final solicitudes = ref.watch(cancelacionesPendientesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Cancelaciones pedidas')),
      body: solicitudes.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => VetcatMensaje(
          textoDeSolicitud(e),
          alReintentar: () => ref.invalidate(cancelacionesPendientesProvider),
        ),
        data: (lista) {
          if (lista.isEmpty) {
            return const VetcatMensaje('No hay solicitudes de cancelación.');
          }
          final buscada = resaltarId;
          final resaltada = buscada == null
              ? null
              : lista
                    .where((s) => s.id == buscada || s.cita.id == buscada)
                    .firstOrNull;
          final ordenadas = resaltada == null
              ? lista
              : [
                  resaltada,
                  for (final s in lista)
                    if (!identical(s, resaltada)) s,
                ];
          return Column(
            children: [
              if (buscada != null && resaltada == null)
                const Padding(
                  padding: EdgeInsets.fromLTRB(
                    VetcatEspaciado.m,
                    VetcatEspaciado.m,
                    VetcatEspaciado.m,
                    0,
                  ),
                  child: Card(
                    child: ListTile(
                      leading: Icon(Icons.info_outline),
                      title: Text(
                        'La solicitud de ese aviso ya no está pendiente.',
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(VetcatEspaciado.m),
                  itemCount: ordenadas.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: VetcatEspaciado.s),
                  itemBuilder: (_, i) => _Solicitud(
                    key: ValueKey(ordenadas[i].id),
                    solicitud: ordenadas[i],
                    resaltada: identical(ordenadas[i], resaltada),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Solicitud extends ConsumerStatefulWidget {
  const _Solicitud({
    required this.solicitud,
    this.resaltada = false,
    super.key,
  });

  final SolicitudDeCancelacion solicitud;
  final bool resaltada;

  @override
  ConsumerState<_Solicitud> createState() => _SolicitudState();
}

class _SolicitudState extends ConsumerState<_Solicitud> {
  bool _trabajando = false;

  Future<void> _resolver(
    Future<void> Function(RepositorioDeCancelaciones) accion,
  ) async {
    // Lo que hace falta después del `await` se toma antes: la pantalla puede
    // cerrarse mientras el backend responde.
    final mensajes = ScaffoldMessenger.of(context);
    final contenedor = ProviderScope.containerOf(context, listen: false);
    final repositorio = ref.read(repositorioDeCancelacionesProvider);
    setState(() => _trabajando = true);
    try {
      await accion(repositorio);
    } on Object catch (e) {
      mensajes.showSnackBar(SnackBar(content: Text(textoDeSolicitud(e))));
    }
    // Con éxito la solicitud sale de la lista; con error otra persona pudo
    // resolverla. En los dos casos se vuelve a leer.
    contenedor
      ..invalidate(cancelacionesPendientesProvider)
      ..invalidate(agendaProvider);
    if (mounted) setState(() => _trabajando = false);
  }

  Future<void> _rechazar() async {
    final motivo = await pedirMotivo(
      context,
      titulo: 'Rechazar la cancelación',
      confirmar: 'Rechazar',
      etiqueta: 'Motivo (lo verá el cliente)',
      obligatorio: false,
    );
    if (motivo == null || !mounted) return;
    await _resolver(
      (r) => r.rechazar(widget.solicitud.cita.id, motivo: motivo),
    );
  }

  @override
  Widget build(BuildContext context) {
    final solicitud = widget.solicitud;
    final cita = solicitud.cita;
    final tema = Theme.of(context).textTheme;
    return Card(
      shape: widget.resaltada
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(VetcatRadios.xl),
              side: const BorderSide(color: VetcatColores.principal, width: 2),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.all(VetcatEspaciado.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_cuando(cita.inicio), style: tema.titleMedium),
            Text(cita.mascotaEtiqueta),
            if (cita.propietarioNombre != null) Text(cita.propietarioNombre!),
            Text(cita.lugarEtiqueta),
            Text(cita.veterinarioEtiqueta),
            const SizedBox(height: VetcatEspaciado.s),
            Text('Motivo del cliente: ${solicitud.motivo}'),
            const SizedBox(height: VetcatEspaciado.s),
            Wrap(
              spacing: VetcatEspaciado.s,
              runSpacing: VetcatEspaciado.s,
              children: [
                FilledButton.icon(
                  onPressed: _trabajando
                      ? null
                      : () => _resolver((r) => r.aprobar(cita.id)),
                  icon: const Icon(Icons.check),
                  label: const Text('Aprobar'),
                ),
                OutlinedButton.icon(
                  onPressed: _trabajando ? null : _rechazar,
                  icon: const Icon(Icons.close),
                  label: const Text('Rechazar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
