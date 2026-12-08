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

/// Hora de pared tal como la manda la API (citas afectadas, ya en la zona de la
/// clínica): no se convierte a la del navegador.
String fechaHoraDePared(String? iso) {
  if (iso == null || iso.isEmpty) return 'sin fecha';
  final partes = iso.split('T');
  if (partes.length != 2) return iso;
  final fecha = partes[0].split('-');
  if (fecha.length != 3) return iso;
  final hora = partes[1].length >= 5 ? partes[1].substring(0, 5) : partes[1];
  return '${fecha[2]}/${fecha[1]}/${fecha[0]} $hora';
}

String _dos(int n) => n.toString().padLeft(2, '0');

/// Instante del contrato en la hora del navegador (bloqueos, que llegan en UTC).
String fechaHoraLocal(String? iso) {
  if (iso == null || iso.isEmpty) return 'sin fecha';
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return iso;
  return '${_dos(d.day)}/${_dos(d.month)}/${d.year} '
      '${_dos(d.hour)}:${_dos(d.minute)}';
}
