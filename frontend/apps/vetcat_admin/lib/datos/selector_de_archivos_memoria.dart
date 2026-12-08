import 'selector_de_archivos.dart';

class _SelectorSinArchivos implements SelectorDeArchivos {
  @override
  Future<ArchivoElegido?> elegir({required String acepta}) async => null;
}

SelectorDeArchivos crearSelectorDeArchivos() => _SelectorSinArchivos();
