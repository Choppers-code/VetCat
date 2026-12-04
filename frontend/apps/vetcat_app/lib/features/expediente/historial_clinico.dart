import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../propietarios/pantallas_de_propietarios.dart';
import 'repositorio_de_expediente.dart';

/// Roles que ven el historial clínico (EXP-007).
const rolesQueLeenElHistorial = {'veterinario', 'clinica_admin'};

/// Solo el veterinario abre consultas (EXP-001, EXP-003).
const rolQueAbreConsultas = 'veterinario';

/// En 409 y 422 el mensaje del sobre es del dominio y se muestra; el resto
/// lleva el texto fijo de su tipo. Nunca se muestra contenido clínico en un
/// error.
String _texto(Object error) => switch (error) {
  ErrorDeApi(
    tipo: TipoDeError.conflicto || TipoDeError.entradaInvalida,
    :final mensaje,
  ) =>
    mensaje,
  _ => textoDeError(error),
};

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

String _cuando(DateTime instante) {
  final d = instante.toLocal();
  return '${d.day} ${_meses[d.month - 1]} ${d.year} · '
      '${d.hour.toString().padLeft(2, '0')}:'
      '${d.minute.toString().padLeft(2, '0')}';
}

/// Historial clínico de una mascota, de solo lectura, con el botón de abrir una
/// consulta nueva para el veterinario. Si la persona no puede leerlo, no se
/// pide nada y no se muestra nada (el backend rechaza igual).
class HistorialClinico extends ConsumerStatefulWidget {
  const HistorialClinico({required this.mascotaId, super.key});

  final int mascotaId;

  @override
  ConsumerState<HistorialClinico> createState() => _Estado();
}

class _Estado extends ConsumerState<HistorialClinico> {
  bool _abriendo = false;
  String? _error;

  Future<void> _abrir() async {
    setState(() {
      _abriendo = true;
      _error = null;
    });
    try {
      await ref.read(repositorioDeExpedienteProvider).abrir(widget.mascotaId);
      ref.invalidate(historialProvider(widget.mascotaId));
      if (!mounted) return;
      setState(() => _abriendo = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Consulta abierta')));
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _abriendo = false;
        _error = _texto(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final roles = ref.watch(rolesProvider);
    if (!roles.any(rolesQueLeenElHistorial.contains)) {
      return const SizedBox.shrink();
    }
    final titulo = Text(
      'Historial clínico',
      style: Theme.of(context).textTheme.titleMedium,
    );
    final historial = ref.watch(historialProvider(widget.mascotaId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        titulo,
        if (roles.contains(rolQueAbreConsultas))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: VetcatEspaciado.s),
            child: FilledButton(
              onPressed: _abriendo ? null : _abrir,
              child: Text(_abriendo ? 'Abriendo…' : 'Nueva consulta'),
            ),
          ),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        historial.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(VetcatEspaciado.m),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => VetcatMensaje(
            _texto(e),
            alReintentar: () =>
                ref.invalidate(historialProvider(widget.mascotaId)),
          ),
          data: (pagina) => pagina.contenido.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: VetcatEspaciado.s),
                  child: Text('Aún no hay consultas.'),
                )
              : Column(children: [for (final c in pagina.contenido) _Fila(c)]),
        ),
      ],
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila(this.consulta);

  final ConsultaResumenResponse consulta;

  @override
  Widget build(BuildContext context) {
    final detalle = [
      ?consulta.motivo,
      if (consulta.diagnostico != null) 'Diagnóstico: ${consulta.diagnostico}',
    ];
    return Card(
      child: ListTile(
        title: Text(_cuando(consulta.abiertaEn)),
        subtitle: Text(
          detalle.isEmpty ? 'Sin motivo registrado' : detalle.join('\n'),
        ),
        isThreeLine: detalle.length > 1,
      ),
    );
  }
}
