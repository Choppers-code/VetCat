import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/repositorio_de_propietarios.dart';

String _dosCifras(int n) => n.toString().padLeft(2, '0');

String _cuando(DateTime d) =>
    '${_dosCifras(d.day)}/${_dosCifras(d.month)}/${d.year} '
    '${_dosCifras(d.hour)}:${_dosCifras(d.minute)}';

/// Confirmación de una baja lógica (PRO-004, PRO-007). Antes de confirmar
/// lista las citas futuras activas de [mascotaIds] para que se cancelen
/// primero; mientras haya alguna, no deja confirmar. El backend vuelve a
/// comprobarlo y responde 409, que se muestra con su mensaje.
///
/// Nada se borra: la ficha, el expediente y el historial se conservan.
/// Devuelve `true` si el backend aceptó la baja.
class DialogoDeBaja extends ConsumerStatefulWidget {
  const DialogoDeBaja({
    required this.titulo,
    required this.explicacion,
    required this.mascotaIds,
    required this.darDeBaja,
    super.key,
  });

  final String titulo;

  /// Qué pasa al confirmar (qué mascotas caen con el propietario, etc.).
  final List<String> explicacion;

  /// Mascotas cuyas citas futuras impiden la baja.
  final Set<int> mascotaIds;

  final Future<void> Function() darDeBaja;

  @override
  ConsumerState<DialogoDeBaja> createState() => _Estado();
}

class _Estado extends ConsumerState<DialogoDeBaja> {
  List<CitaResponse>? _citas;
  bool _sinRevisar = false;
  bool _guardando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _revisarCitas();
  }

  Future<void> _revisarCitas() async {
    if (widget.mascotaIds.isEmpty) {
      _citas = const [];
      return;
    }
    try {
      final citas = await ref
          .read(repositorioDePropietariosProvider)
          .citasFuturas(widget.mascotaIds, horaDePared(DateTime.now()));
      if (mounted) setState(() => _citas = citas);
    } on Object {
      // El aviso es comodidad: sin él, el backend lo comprueba al confirmar.
      if (mounted) {
        setState(() {
          _citas = const [];
          _sinRevisar = true;
        });
      }
    }
  }

  Future<void> _confirmar() async {
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await widget.darDeBaja();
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
    final citas = _citas;
    final bloqueada = citas != null && citas.isNotEmpty;
    return AlertDialog(
      title: Text(widget.titulo),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: VetcatEspaciado.s,
            children: [
              for (final linea in widget.explicacion) Text(linea),
              const Text(
                'No se borra nada: la ficha, el expediente y el historial se '
                'conservan, y se puede reactivar.',
              ),
              if (citas == null)
                const LinearProgressIndicator()
              else if (bloqueada) ...[
                const Text(
                  'Tiene citas futuras. Cancélalas en la agenda antes de dar '
                  'de baja:',
                  style: TextStyle(
                    color: VetcatColores.error,
                    fontWeight: VetcatTipografia.pesoEnfasis,
                  ),
                ),
                for (final cita in citas)
                  Text(
                    '${_cuando(cita.inicio)} · ${cita.mascotaEtiqueta} · '
                    '${cita.veterinarioEtiqueta}',
                  ),
              ] else if (_sinRevisar)
                const Text(
                  'No se pudieron revisar las citas futuras; se comprobarán al '
                  'confirmar.',
                ),
              if (_error != null)
                Text(
                  _error!,
                  style: const TextStyle(color: VetcatColores.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.of(context).pop(false),
          child: const Text('Volver'),
        ),
        SizedBox(
          width: 150,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: VetcatColores.error,
              foregroundColor: VetcatColores.sobreEstado,
            ),
            onPressed: citas == null || bloqueada || _guardando
                ? null
                : _confirmar,
            child: Text(_guardando ? 'Guardando…' : 'Dar de baja'),
          ),
        ),
      ],
    );
  }
}
