import 'package:vetcat_core/vetcat_core.dart';

/// Proveedor de token para las llamadas que no llevan sesión: el login, la
/// renovación y el cierre usan las credenciales o el refresco del cuerpo
/// (ADR-0013).
///
/// No guarda nada y no intenta recuperar nada: un 401 del login es una
/// respuesta esperada (credenciales malas), no una sesión vencida.
class SinToken implements ProveedorDeToken {
  const SinToken();

  @override
  Future<String?> token(String ruta) async => null;

  @override
  Future<bool> renovar(String ruta) async => false;

  @override
  void sesionExpirada() {}
}
