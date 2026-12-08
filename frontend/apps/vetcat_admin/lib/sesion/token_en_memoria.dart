import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'controlador_de_sesion.dart';

/// Qué token va en cada ruta y cómo se recupera (ADR-0003): identidad en
/// `/sesion/**` y `/plataforma/**`, token de clínica en el resto.
///
/// Solo lee lo que hay en memoria; no escribe en ningún almacén.
class TokenEnMemoria implements ProveedorDeToken {
  TokenEnMemoria(this._ref);

  final Ref _ref;

  /// El último fallo fue de una ruta de negocio: la identidad sigue buena y
  /// basta con volver al selector, sin pedir credenciales.
  bool _alSelector = false;

  ControladorDeSesion get _sesion => _ref.read(sesionProvider.notifier);

  static bool esDeIdentidad(String ruta) =>
      ruta.startsWith('/sesion/') || ruta.startsWith('/plataforma/');

  @override
  Future<String?> token(String ruta) async {
    final estado = _ref.read(sesionProvider);
    // Al volver de Keycloak la identidad ya existe aunque la sesión siga
    // cargando: la lista de clínicas se pide con ella.
    final identidad = switch (estado) {
      ConSesion(:final identidad) => identidad,
      SesionCargando(:final identidad?) => identidad,
      _ => null,
    };
    if (identidad == null) return null;
    if (!esDeIdentidad(ruta)) {
      return estado is ConSesion ? estado.clinica?.token : null;
    }
    _alSelector = false;
    if (!identidad.vigente) {
      final renovada = estado is ConSesion
          ? await _sesion.renovarIdentidad()
          : await identidad.renovar();
      if (!renovada) return null;
    }
    return identidad.acceso;
  }

  @override
  Future<bool> renovar(String ruta) async {
    if (esDeIdentidad(ruta)) {
      _alSelector = false;
      return _sesion.renovarIdentidad();
    }
    final estado = _ref.read(sesionProvider);
    if (estado is! ConSesion) return false;
    if (!estado.identidad.vigente && !await _sesion.renovarIdentidad()) {
      return false;
    }
    _alSelector = true;
    return _sesion.reabrir();
  }

  @override
  void sesionExpirada() {
    if (_alSelector) {
      _alSelector = false;
      _sesion.volverAlSelector();
    } else {
      _sesion.expirar();
    }
  }
}

final tokenEnMemoriaProvider = Provider<ProveedorDeToken>(
  (ref) => TokenEnMemoria(ref),
);
