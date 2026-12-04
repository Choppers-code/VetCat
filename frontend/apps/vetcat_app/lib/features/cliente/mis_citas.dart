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

String _cuando(DateTime d) =>
    '${_dias[d.weekday - 1]} ${d.day} ${_meses[d.month - 1]} · '
    '${d.hour.toString().padLeft(2, '0')}:'
    '${d.minute.toString().padLeft(2, '0')}';

String _estado(EstadoDeCita e) => switch (e) {
  EstadoDeCita.pendiente => 'Pendiente de confirmar',
  EstadoDeCita.confirmada => 'Confirmada',
  EstadoDeCita.atendida => 'Atendida',
  EstadoDeCita.noAsistio => 'No asististe',
  EstadoDeCita.cancelada => 'Cancelada',
};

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
                    children: [for (final c in lista) _Tarjeta(c)],
                  ),
          ),
        ),
      ],
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta(this.cita);

  final CitaPortalResponse cita;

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
              _cuando(cita.inicio),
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
              _estado(cita.estado),
              style: textos.labelLarge?.copyWith(
                color: _colorDelEstado(cita.estado),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
