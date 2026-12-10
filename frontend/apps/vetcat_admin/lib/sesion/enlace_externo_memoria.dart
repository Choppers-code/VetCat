import 'enlace_externo.dart';

/// En memoria: no navega y anota las URLs, para las pruebas y las compilaciones
/// que no son web.
class EnlaceExternoEnMemoria implements EnlaceExterno {
  final List<Uri> abiertos = [];

  @override
  void abrir(Uri url) => abiertos.add(url);
}

EnlaceExterno crearEnlaceExterno() => EnlaceExternoEnMemoria();
