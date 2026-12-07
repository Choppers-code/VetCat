import 'url_estrategia_memoria.dart'
    if (dart.library.js_interop) 'url_estrategia_web.dart'
    as implementacion;

/// En web usa URLs con ruta (el redirect de Keycloak es /admin/callback); en
/// pruebas y fuera de web no hace nada.
void configurarUrl() => implementacion.configurarUrl();
