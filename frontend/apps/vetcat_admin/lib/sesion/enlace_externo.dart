import 'enlace_externo_memoria.dart'
    if (dart.library.js_interop) 'enlace_externo_web.dart'
    as implementacion;

/// Abre una URL fuera de la aplicación: solo lo usa el enlace de recuperación de
/// contraseña, que sigue siendo el flujo de Keycloak (IDA-005, ADR-0013).
abstract interface class EnlaceExterno {
  void abrir(Uri url);
}

/// En web, el navegador real; fuera de web, uno en memoria para las pruebas.
EnlaceExterno crearEnlaceExterno() => implementacion.crearEnlaceExterno();
