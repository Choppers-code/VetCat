import 'package:vetcat_core/vetcat_core.dart';

import 'modelos_de_reporte.dart';

/// Llamadas de los reportes de la clínica
/// (contrato `docs/api/v1/openapi.yaml`).
class RepositorioDeReportes {
  RepositorioDeReportes(this._api);

  final ApiCliente _api;

  Future<ReporteDeCitas> citas({
    required String desde,
    required String hasta,
    int? veterinarioId,
  }) => _api.obtener(
    '/reportes/citas',
    parametros: {
      'desde': desde,
      'hasta': hasta,
      'veterinarioId': ?veterinarioId,
    },
    convertir: (datos) =>
        ReporteDeCitas.desdeJson(datos! as Map<String, Object?>),
  );

  Future<ReporteDeVentas> ventas({
    required String desde,
    required String hasta,
  }) => _api.obtener(
    '/reportes/ventas',
    parametros: {'desde': desde, 'hasta': hasta},
    convertir: (datos) =>
        ReporteDeVentas.desdeJson(datos! as Map<String, Object?>),
  );

  Future<ReporteDeVacunas> vacunas({
    required String desde,
    required String hasta,
  }) => _api.obtener(
    '/reportes/vacunas',
    parametros: {'desde': desde, 'hasta': hasta},
    convertir: (datos) =>
        ReporteDeVacunas.desdeJson(datos! as Map<String, Object?>),
  );

  Future<ReporteDeProductos> productos({
    required String desde,
    required String hasta,
  }) => _api.obtener(
    '/reportes/productos',
    parametros: {'desde': desde, 'hasta': hasta},
    convertir: (datos) =>
        ReporteDeProductos.desdeJson(datos! as Map<String, Object?>),
  );

  /// Veterinarios activos para el filtro del reporte de citas (REP-001).
  Future<List<VeterinarioResponse>> veterinarios() => _api.obtener(
    '/veterinarios',
    convertir: (datos) => [
      for (final elemento in datos! as List<Object?>)
        VeterinarioResponse.fromJson(elemento! as Map<String, Object?>),
    ],
  );
}
