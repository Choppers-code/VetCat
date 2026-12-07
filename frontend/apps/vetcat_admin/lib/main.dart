import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'app.dart';
import 'navegacion/url_estrategia.dart';

/// Reintenta solo cuando el error puede cambiar: no hubo respuesta o fue 5xx.
/// Un 403, 404 o 422 no cambia al repetir y la persona vería cargando de más.
Duration? reintentar(int reintento, Object error) {
  if (error is! ErrorDeApi) return null;
  if (error.tipo != TipoDeError.sinConexion &&
      error.tipo != TipoDeError.servidor) {
    return null;
  }
  final espera = 200 * (1 << reintento);
  return Duration(milliseconds: espera > 6400 ? 6400 : espera);
}

void main() {
  configurarUrl();
  runApp(ProviderScope(retry: reintentar, child: const VetcatAdmin()));
}
