import 'navegador.dart';

/// Navegador en memoria: lo usan las pruebas y cualquier compilación que no
/// sea web. No escribe nada fuera del proceso.
class NavegadorEnMemoria implements Navegador {
  NavegadorEnMemoria({Uri? ubicacion})
    : _ubicacion = ubicacion ?? Uri.parse('http://localhost:8081/admin/');

  Uri _ubicacion;
  final Map<String, String> _sesion = {};
  final List<Uri> redirecciones = [];

  /// Lo que se guardó en el almacén de sesión, para comprobar qué se escribe.
  Map<String, String> get sesion => Map.unmodifiable(_sesion);

  @override
  Uri get ubicacion => _ubicacion;

  @override
  void redirigir(Uri url) {
    redirecciones.add(url);
    _ubicacion = url;
  }

  @override
  void reemplazarUrl(Uri url) => _ubicacion = url;

  @override
  String? leerDeSesion(String clave) => _sesion[clave];

  @override
  void guardarEnSesion(String clave, String valor) => _sesion[clave] = valor;

  @override
  void borrarDeSesion(String clave) => _sesion.remove(clave);
}

Navegador crearNavegador() => NavegadorEnMemoria();
