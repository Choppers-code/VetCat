import 'package:vetcat_core/vetcat_core.dart';

import 'modelos_de_configuracion.dart';

/// Configuración de la clínica activa (CON). Solo `clinica_admin`; el backend
/// lo vuelve a comprobar con el token de la clínica.
class RepositorioDeConfiguracion {
  RepositorioDeConfiguracion(this._api);

  final ApiCliente _api;

  Future<DatosDeClinica> datos() => _api.obtener(
    '/clinica/datos',
    convertir: (datos) =>
        DatosDeClinica.desdeJson(datos! as Map<String, Object?>),
  );

  Future<DatosDeClinica> guardarDatos(DatosDeClinicaRequest datos) =>
      _api.actualizar(
        '/clinica/datos',
        cuerpo: datos.aJson(),
        convertir: (respuesta) =>
            DatosDeClinica.desdeJson(respuesta! as Map<String, Object?>),
      );

  /// Logo vigente, o `null` si la clínica no tiene (el backend responde 404).
  Future<LogoDeClinica?> logo() async {
    try {
      final bytes = await _api.descargar('/clinica/logo');
      return LogoDeClinica(bytes: bytes, tipo: tipoDeImagen(bytes));
    } on ErrorDeApi catch (error) {
      if (error.tipo == TipoDeError.noEncontrado) return null;
      rethrow;
    }
  }

  Future<void> subirLogo(List<int> bytes, String tipo) =>
      _api.enviarBytes('/clinica/logo', bytes: bytes, tipo: tipo);

  Future<void> quitarLogo() => _api.borrar('/clinica/logo');

  Future<List<Consultorio>> consultorios() => _api.obtener(
    '/consultorios',
    convertir: (datos) => _lista(datos, Consultorio.desdeJson),
  );

  Future<Consultorio> crearConsultorio(String nombre) => _api.enviar(
    '/consultorios',
    cuerpo: {'nombre': nombre},
    convertir: (datos) =>
        Consultorio.desdeJson(datos! as Map<String, Object?>),
  );

  Future<Consultorio> editarConsultorio(
    int id,
    String nombre,
    bool activo,
  ) => _api.actualizar(
    '/consultorios/$id',
    cuerpo: {'nombre': nombre, 'activo': activo},
    convertir: (datos) =>
        Consultorio.desdeJson(datos! as Map<String, Object?>),
  );

  Future<List<CitaAfectada>> citasAfectadasDeConsultorio(int consultorioId) =>
      _api.obtener(
        '/consultorios/$consultorioId/citas-afectadas',
        convertir: (datos) => _lista(datos, CitaAfectada.desdeJson),
      );

  static List<T> _lista<T>(
    Object? datos,
    T Function(Map<String, Object?> json) convertir,
  ) => [
    for (final elemento in datos! as List)
      convertir(elemento as Map<String, Object?>),
  ];
}

/// Tipo de la imagen por su firma: PNG o JPG (CON-010).
String tipoDeImagen(List<int> bytes) =>
    bytes.length > 3 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47
    ? 'image/png'
    : 'image/jpeg';
