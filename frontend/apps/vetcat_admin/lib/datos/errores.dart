import 'package:vetcat_core/vetcat_core.dart';

/// Texto de un error para la consola (Guía de interfaz §4): los códigos que la
/// persona no puede arreglar usan un texto fijo; 409 y 422 muestran el del
/// backend, que está escrito para ella.
String mensajeDeError(Object error) {
  if (error is! ErrorDeApi) {
    return ErrorDeApi.mensajePorTipo(TipoDeError.desconocido);
  }
  return switch (error.tipo) {
    TipoDeError.noAutenticado =>
      'Tu sesión no es válida. Inicia sesión de nuevo.',
    TipoDeError.prohibido => 'No tienes permiso para hacer esto.',
    TipoDeError.conflicto || TipoDeError.entradaInvalida => error.mensaje,
    TipoDeError.noEncontrado => 'No se encontró lo que buscas.',
    TipoDeError.servidor ||
    TipoDeError.sinConexion ||
    TipoDeError.desconocido => ErrorDeApi.mensajePorTipo(error.tipo),
  };
}

/// Fecha del contrato (AAAA-MM-DD) como DD/MM/AAAA. Si no se puede leer, se
/// devuelve el texto original.
String fechaCorta(String? fecha) {
  if (fecha == null || fecha.isEmpty) return 'sin fecha';
  final partes = fecha.split('T').first.split('-');
  if (partes.length != 3) return fecha;
  return '${partes[2]}/${partes[1]}/${partes[0]}';
}
