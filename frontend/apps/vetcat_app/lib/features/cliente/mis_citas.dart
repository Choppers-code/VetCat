import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'pedir_cita.dart';
import 'repositorio_del_portal.dart';
import 'textos_del_portal.dart';

Color _colorDelEstado(EstadoDeCita e) => switch (e) {
  EstadoDeCita.pendiente => VetcatColores.aviso,
  EstadoDeCita.confirmada => VetcatColores.principal,
  EstadoDeCita.atendida => VetcatColores.exito,
  EstadoDeCita.noAsistio => VetcatColores.textoSecundario,
  EstadoDeCita.cancelada => VetcatColores.error,
};

/// «Mis citas» del cliente (POR-002): las próximas o todo el historial. Solo
/// lectura; sin consultorio, veterinario ni datos clínicos.
class PantallaMisCitas extends ConsumerStatefulWidget {
  const PantallaMisCitas({super.key});

  @override
  ConsumerState<PantallaMisCitas> createState() => _Estado();
}

class _Estado extends ConsumerState<PantallaMisCitas> {
  bool _proximas = true;

  /// Pide el motivo y manda la solicitud. La cita no cambia de estado: la
  /// decide el veterinario. El backend valida las 5 horas y su mensaje se
  /// muestra tal cual.
  Future<void> _pedirCancelacion(CitaPortalResponse cita) async {
    final motivo = await showDialog<String>(
      context: context,
      builder: (_) => const _DialogoDeMotivo(),
    );
    if (motivo == null || !mounted) return;
    final mensajes = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(repositorioDelPortalProvider)
          .pedirCancelacion(cita.id, motivo);
      mensajes.showSnackBar(
        const SnackBar(
          content: Text('Solicitud enviada. La clínica la confirmará.'),
        ),
      );
    } on Object catch (e) {
      mensajes.showSnackBar(SnackBar(content: Text(textoDelPortal(e))));
    }
  }

  /// Abre «Pedir cita» (AGE-017); al volver con la solicitud enviada, la lista
  /// se pide de nuevo para que aparezca la cita pendiente. Se abre sobre el
  /// navegador raíz para no quedar dentro de la barra del portal.
  Future<void> _pedirCita() async {
    final enviada = await Navigator.of(
      context,
      rootNavigator: true,
    ).push<bool>(MaterialPageRoute(builder: (_) => const PantallaPedirCita()));
    if (enviada != true || !mounted) return;
    ref.invalidate(misCitasProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Solicitud enviada. La clínica la confirmará.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final citas = ref.watch(misCitasProvider(_proximas));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(VetcatEspaciado.m),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('Próximas')),
              ButtonSegment(value: false, label: Text('Historial')),
            ],
            selected: {_proximas},
            onSelectionChanged: (s) => setState(() => _proximas = s.first),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            VetcatEspaciado.m,
            0,
            VetcatEspaciado.m,
            VetcatEspaciado.m,
          ),
          child: FilledButton.icon(
            onPressed: _pedirCita,
            icon: const Icon(Icons.add),
            label: const Text('Pedir cita'),
          ),
        ),
        Expanded(
          child: citas.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => VetcatMensaje(
              textoDelPortal(e),
              alReintentar: () => ref.invalidate(misCitasProvider(_proximas)),
            ),
            data: (lista) => lista.isEmpty
                ? VetcatMensaje(
                    _proximas
                        ? 'No tienes citas próximas.'
                        : 'Aún no tienes citas.',
                  )
                : ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: VetcatEspaciado.m,
                    ),
                    children: [
                      for (final c in lista)
                        _Tarjeta(
                          c,
                          alPedirCancelacion: () => _pedirCancelacion(c),
                        ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta(this.cita, {required this.alPedirCancelacion});

  final CitaPortalResponse cita;
  final VoidCallback alPedirCancelacion;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final cancelada = cita.estado == EstadoDeCita.cancelada;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(VetcatEspaciado.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              cuando(cita.inicio),
              style: textos.titleMedium?.copyWith(
                decoration: cancelada ? TextDecoration.lineThrough : null,
              ),
            ),
            Text(cita.mascotaNombre),
            if (cita.tipo == 'DOMICILIO') const Text('A domicilio'),
            if (cita.motivo != null && cita.motivo!.isNotEmpty)
              Text(cita.motivo!),
            const SizedBox(height: VetcatEspaciado.xs),
            // El estado va siempre con texto: el color solo refuerza.
            Text(
              estadoDeCita(cita.estado),
              style: textos.labelLarge?.copyWith(
                color: _colorDelEstado(cita.estado),
              ),
            ),
            if (cita.estado == EstadoDeCita.pendiente ||
                cita.estado == EstadoDeCita.confirmada)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: alPedirCancelacion,
                  child: const Text('Pedir cancelación'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DialogoDeMotivo extends StatefulWidget {
  const _DialogoDeMotivo();

  @override
  State<_DialogoDeMotivo> createState() => _EstadoDelDialogo();
}

class _EstadoDelDialogo extends State<_DialogoDeMotivo> {
  final _controlador = TextEditingController();

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Pedir cancelación'),
      content: TextField(
        controller: _controlador,
        maxLength: 500,
        maxLines: 3,
        decoration: const InputDecoration(labelText: 'Motivo'),
        onChanged: (_) => setState(() {}),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Volver'),
        ),
        FilledButton(
          onPressed: _controlador.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, _controlador.text.trim()),
          child: const Text('Enviar solicitud'),
        ),
      ],
    );
  }
}
