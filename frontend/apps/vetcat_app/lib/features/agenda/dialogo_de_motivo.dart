import 'package:flutter/material.dart';

/// Pide un motivo en un diálogo. Devuelve el texto (ya sin espacios sobrantes,
/// vacío si es opcional y se dejó en blanco) o `null` si se canceló.
Future<String?> pedirMotivo(
  BuildContext context, {
  required String titulo,
  required String confirmar,
  required String etiqueta,
  bool obligatorio = true,
}) => showDialog<String>(
  context: context,
  builder: (_) => _DialogoDeMotivo(
    titulo: titulo,
    confirmar: confirmar,
    etiqueta: etiqueta,
    obligatorio: obligatorio,
  ),
);

class _DialogoDeMotivo extends StatefulWidget {
  const _DialogoDeMotivo({
    required this.titulo,
    required this.confirmar,
    required this.etiqueta,
    required this.obligatorio,
  });

  final String titulo;
  final String confirmar;
  final String etiqueta;
  final bool obligatorio;

  @override
  State<_DialogoDeMotivo> createState() => _DialogoDeMotivoState();
}

class _DialogoDeMotivoState extends State<_DialogoDeMotivo> {
  final _texto = TextEditingController();

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  bool get _valido => !widget.obligatorio || _texto.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.titulo),
    content: TextField(
      controller: _texto,
      autofocus: true,
      maxLength: 500,
      maxLines: 3,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(labelText: widget.etiqueta),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Volver'),
      ),
      FilledButton(
        onPressed: _valido
            ? () => Navigator.of(context).pop(_texto.text.trim())
            : null,
        child: Text(widget.confirmar),
      ),
    ],
  );
}
