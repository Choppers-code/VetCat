import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/repositorio_de_agenda.dart';

String _hora(DateTime h) =>
    '${h.hour.toString().padLeft(2, '0')}:${h.minute.toString().padLeft(2, '0')}';

/// Cancela una cita con motivo (AGE-007). El motivo es obligatorio y se
/// confirma antes de enviar, porque no se puede deshacer. Devuelve `true` si
/// el backend aceptó; con 409 (la cita cambió de estado) devuelve `false`
/// después de mostrar el mensaje, para que la agenda se vuelva a leer.
class DialogoDeCancelar extends ConsumerStatefulWidget {
  const DialogoDeCancelar(this.cita, {super.key});

  final CitaResponse cita;

  @override
  ConsumerState<DialogoDeCancelar> createState() => _Estado();
}

class _Estado extends ConsumerState<DialogoDeCancelar> {
  final _motivo = TextEditingController();
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  Future<void> _cancelar() async {
    final motivo = _motivo.text.trim();
    if (motivo.isEmpty) {
      setState(() => _error = 'Escribe el motivo de la cancelación.');
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await ref
          .read(repositorioDeAgendaProvider)
          .cancelar(widget.cita.id, motivo);
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = mensajeDeError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cita = widget.cita;
    final dia =
        '${cita.inicio.day.toString().padLeft(2, '0')}/'
        '${cita.inicio.month.toString().padLeft(2, '0')}/${cita.inicio.year}';
    return AlertDialog(
      title: const Text('Cancelar cita'),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${cita.mascotaEtiqueta} · $dia ${_hora(cita.inicio)} · '
              '${cita.veterinarioEtiqueta}',
              style: const TextStyle(fontWeight: VetcatTipografia.pesoEnfasis),
            ),
            const SizedBox(height: VetcatEspaciado.s),
            const Text(
              'La cita queda cancelada y el horario se libera. '
              'No se puede deshacer.',
            ),
            const SizedBox(height: VetcatEspaciado.m),
            TextField(
              controller: _motivo,
              maxLength: 500,
              maxLines: 2,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Motivo'),
            ),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: VetcatColores.error)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.of(context).pop(false),
          child: const Text('Volver'),
        ),
        SizedBox(
          width: 170,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: VetcatColores.error,
              foregroundColor: VetcatColores.sobreEstado,
            ),
            onPressed: _guardando || _motivo.text.trim().isEmpty
                ? null
                : _cancelar,
            child: Text(_guardando ? 'Cancelando…' : 'Cancelar cita'),
          ),
        ),
      ],
    );
  }
}
