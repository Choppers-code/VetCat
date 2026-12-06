import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'controlador_de_clinica.dart';

/// Texto de un fallo al canjear. En 409 y 422 el mensaje del sobre explica
/// por qué (código vencido, usado o inexistente; ficha ya vinculada; clínica
/// sin portal); el resto lleva el texto fijo de su tipo.
String textoDeVinculacion(Object error) => switch (error) {
  ErrorDeApi(
    tipo: TipoDeError.conflicto || TipoDeError.entradaInvalida,
    :final mensaje,
  ) =>
    mensaje,
  ErrorDeApi(:final tipo) => ErrorDeApi.mensajePorTipo(tipo),
  _ => ErrorDeApi.mensajePorTipo(TipoDeError.desconocido),
};

/// Pide el código que entrega la clínica y vincula la cuenta (IDA-008). Al
/// terminar se vuelve a leer la lista de clínicas: la nueva ya aparece con el
/// rol de cliente, y si es la única se entra directo.
class PantallaDeVinculacion extends ConsumerStatefulWidget {
  const PantallaDeVinculacion({super.key});

  @override
  ConsumerState<PantallaDeVinculacion> createState() => _Estado();
}

class _Estado extends ConsumerState<PantallaDeVinculacion> {
  final _codigo = TextEditingController();
  String? _error;
  bool _enviando = false;

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  Future<void> _vincular() async {
    final texto = _codigo.text.trim();
    if (texto.isEmpty || _enviando) return;
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      await ref.read(repositorioDeSesionProvider).canjear(texto);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _error = textoDeVinculacion(e);
      });
      return;
    }
    if (!mounted) return;
    final controlador = ref.read(clinicaProvider.notifier);
    Navigator.of(context).pop();
    await controlador.cargar();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Vincular mi cuenta')),
    body: ListView(
      padding: const EdgeInsets.all(VetcatEspaciado.m),
      children: [
        const Text(
          'Escribe el código que te dio tu clínica para ver a tus mascotas.',
        ),
        const SizedBox(height: VetcatEspaciado.m),
        TextField(
          controller: _codigo,
          enabled: !_enviando,
          autocorrect: false,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _vincular(),
          decoration: InputDecoration(
            labelText: 'Código de vinculación',
            errorText: _error,
          ),
        ),
        const SizedBox(height: VetcatEspaciado.m),
        FilledButton(
          onPressed: _enviando ? null : _vincular,
          child: _enviando
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Vincular'),
        ),
      ],
    ),
  );
}

/// Abre la pantalla del código desde las que se ven antes de entrar a una
/// clínica.
void abrirVinculacion(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => const PantallaDeVinculacion()));
