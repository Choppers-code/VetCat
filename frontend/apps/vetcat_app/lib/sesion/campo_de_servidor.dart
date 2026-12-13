import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'servidor.dart';

/// Dirección de la computadora con VetCat, en la pantalla de acceso. Va dentro
/// de la pantalla y no en un diálogo: sin sesión, «atrás» sale de la app.
class CampoDeServidor extends ConsumerStatefulWidget {
  const CampoDeServidor({super.key});

  @override
  ConsumerState<CampoDeServidor> createState() => _CampoDeServidorState();
}

class _CampoDeServidorState extends ConsumerState<CampoDeServidor> {
  final _texto = TextEditingController();
  bool _editando = false;
  String? _error;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  void _editar() => setState(() {
    _texto.text = ref.read(servidorProvider)?.host ?? '';
    _error = null;
    _editando = true;
  });

  Future<void> _guardar() async {
    final servidor = Servidor.desdeTexto(_texto.text);
    if (servidor == null) {
      setState(() => _error = 'Escribe una dirección como 192.168.1.20');
      return;
    }
    await ref.read(servidorProvider.notifier).cambiar(servidor);
    if (mounted) setState(() => _editando = false);
  }

  @override
  Widget build(BuildContext context) {
    final servidor = ref.watch(servidorProvider);
    if (!_editando) {
      return TextButton(
        onPressed: _editar,
        child: Text(
          servidor == null
              ? 'Configurar servidor'
              : 'Servidor: ${servidor.host}',
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: VetcatEspaciado.s),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TextField(
              controller: _texto,
              autofocus: true,
              keyboardType: TextInputType.url,
              autocorrect: false,
              onSubmitted: (_) => _guardar(),
              decoration: InputDecoration(
                labelText: 'Dirección del servidor',
                hintText: '192.168.1.20',
                errorText: _error,
                errorMaxLines: 2,
              ),
            ),
          ),
          TextButton(onPressed: _guardar, child: const Text('Guardar')),
        ],
      ),
    );
  }
}
