import 'navegador_memoria.dart'
    if (dart.library.js_interop) 'navegador_web.dart'
    as implementacion;

/// Lo que el inicio de sesión necesita del navegador: la URL actual, redirigir
/// y un almacén de sesión para el estado y el verificador de PKCE. Nunca
/// guarda tokens.
abstract interface class Navegador {
  Uri get ubicacion;
  void redirigir(Uri url);
  void reemplazarUrl(Uri url);
  String? leerDeSesion(String clave);
  void guardarEnSesion(String clave, String valor);
  void borrarDeSesion(String clave);
}

/// En web, el navegador real; fuera de web, uno en memoria para las pruebas.
Navegador crearNavegador() => implementacion.crearNavegador();
