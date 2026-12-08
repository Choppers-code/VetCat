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
