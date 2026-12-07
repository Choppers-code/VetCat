import 'package:web/web.dart' as web;

import 'navegador.dart';

/// El navegador real. El estado y el verificador de PKCE viven en
/// `sessionStorage`; los tokens, nunca.
class NavegadorWeb implements Navegador {
  @override
  Uri get ubicacion => Uri.parse(web.window.location.href);

  @override
  void redirigir(Uri url) => web.window.location.href = url.toString();

  @override
  void reemplazarUrl(Uri url) =>
      web.window.history.replaceState(null, '', url.toString());

  @override
  String? leerDeSesion(String clave) =>
      web.window.sessionStorage.getItem(clave);

  @override
  void guardarEnSesion(String clave, String valor) =>
      web.window.sessionStorage.setItem(clave, valor);

  @override
  void borrarDeSesion(String clave) =>
      web.window.sessionStorage.removeItem(clave);
}

Navegador crearNavegador() => NavegadorWeb();
