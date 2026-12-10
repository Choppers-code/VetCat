import 'package:web/web.dart' as web;

import 'enlace_externo.dart';

/// Navega a la URL en la misma pestaña; Keycloak se encarga del resto.
class EnlaceExternoWeb implements EnlaceExterno {
  @override
  void abrir(Uri url) => web.window.location.href = url.toString();
}

EnlaceExterno crearEnlaceExterno() => EnlaceExternoWeb();
