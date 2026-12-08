import 'dart:typed_data';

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

  /// Logo actual (CON-010), o `null` si la clínica no tiene (el backend
  /// responde 404).
  Future<Uint8List?> logo() async {
    try {
      return await _api.descargar(
        '/clinica/logo',
        acepta: 'image/png, image/jpeg',
      );
    } on ErrorDeApi catch (error) {
      if (error.tipo == TipoDeError.noEncontrado) return null;
      rethrow;
    }
  }

  /// Sube o reemplaza el logo: PNG o JPG de hasta 500 KB.
  Future<void> subirLogo(Uint8List bytes, {required String tipo}) =>
      _api.subirArchivo('/clinica/logo', bytes, tipo: tipo);

  Future<void> quitarLogo() => _api.borrar('/clinica/logo');
}
