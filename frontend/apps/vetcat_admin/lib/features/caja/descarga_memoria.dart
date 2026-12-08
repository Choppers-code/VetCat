/// Descargas en memoria: lo usan las pruebas y cualquier compilación que no
/// sea web. No escribe nada fuera del proceso.
final List<({List<int> bytes, String nombre})> _descargas = [];

List<({List<int> bytes, String nombre})> get descargasDePrueba =>
    List.unmodifiable(_descargas);

void descargarArchivo(List<int> bytes, String nombre) =>
    _descargas.add((bytes: bytes, nombre: nombre));
