import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../propietarios/pantallas_de_propietarios.dart';
import 'repositorio_del_portal.dart';

/// En 422 el mensaje del sobre es del dominio (por ejemplo, el plan sin
/// portal) y se muestra; el resto lleva el texto fijo de su tipo.
String _texto(Object error) => switch (error) {
  ErrorDeApi(tipo: TipoDeError.entradaInvalida, :final mensaje) => mensaje,
  _ => textoDeError(error),
};

const _dias = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
const _meses = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

/// Día y hora de una cita, en la hora de la clínica: «vie 4 dic · 09:30».
String cuandoDeCita(DateTime d) =>
    '${_dias[d.weekday - 1]} ${d.day} ${_meses[d.month - 1]} · '
    '${d.hour.toString().padLeft(2, '0')}:'
    '${d.minute.toString().padLeft(2, '0')}';

/// Estado de una cita contado al cliente.
String textoDeEstado(EstadoDeCita e) => switch (e) {
  EstadoDeCita.pendiente => 'Pendiente de confirmar',
  EstadoDeCita.confirmada => 'Confirmada',
  EstadoDeCita.atendida => 'Atendida',
  EstadoDeCita.noAsistio => 'No asististe',
  EstadoDeCita.cancelada => 'Cancelada',
};

/// Color que refuerza el estado; nunca va sin [textoDeEstado].
Color colorDeEstado(EstadoDeCita e) => switch (e) {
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
      mensajes.showSnackBar(SnackBar(content: Text(_texto(e))));
    }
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
        Expanded(
          child: citas.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => VetcatMensaje(
              _texto(e),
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
              cuandoDeCita(cita.inicio),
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
              textoDeEstado(cita.estado),
              style: textos.labelLarge?.copyWith(
                color: colorDeEstado(cita.estado),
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
