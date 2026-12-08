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
}
