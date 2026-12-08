import 'descarga_memoria.dart'
    if (dart.library.js_interop) 'descarga_web.dart'
    as implementacion;

/// Entrega el comprobante al navegador (FAC-005). Fuera de web no descarga:
/// las pruebas guardan lo entregado en memoria.
void descargarArchivo(List<int> bytes, String nombre) =>
    implementacion.descargarArchivo(bytes, nombre);

/// Lo descargado durante la prueba; en web siempre está vacío.
List<({List<int> bytes, String nombre})> get descargasDePrueba =>
    implementacion.descargasDePrueba;
