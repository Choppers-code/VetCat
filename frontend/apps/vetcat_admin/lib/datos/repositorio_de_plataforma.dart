import 'package:vetcat_core/vetcat_core.dart';

import 'modelos_de_plataforma.dart';

/// Las llamadas del área de plataforma. Van con el token de identidad.
class RepositorioDePlataforma {
  RepositorioDePlataforma(this._api);

  final ApiCliente _api;

  Future<List<PlanDePlataforma>> planes() => _api.obtener(
    '/plataforma/planes',
    convertir: (datos) => [
      for (final elemento in datos! as List<Object?>)
        PlanDePlataforma.desdeJson(elemento! as Map<String, Object?>),
    ],
  );

  Future<PlanDePlataforma> crearPlan(PlanRequest plan) => _api.enviar(
    '/plataforma/planes',
    cuerpo: plan.aJson(),
    convertir: (datos) =>
        PlanDePlataforma.desdeJson(datos! as Map<String, Object?>),
  );

  Future<PlanDePlataforma> editarPlan(int id, PlanRequest plan) =>
      _api.actualizar(
        '/plataforma/planes/$id',
        cuerpo: plan.aJson(),
        convertir: (datos) =>
            PlanDePlataforma.desdeJson(datos! as Map<String, Object?>),
      );

  Future<List<ClinicaDePlataforma>> clinicas() => _api.obtener(
    '/plataforma/clinicas',
    convertir: (datos) => [
      for (final elemento in datos! as List<Object?>)
        ClinicaDePlataforma.desdeJson(elemento! as Map<String, Object?>),
    ],
  );

  /// Alta de una clínica con su administrador (CLI-001, CLI-002).
  Future<ClinicaCreada> darDeAlta(AltaClinicaRequest alta) => _api.enviar(
    '/plataforma/clinicas',
    cuerpo: alta.aJson(),
    convertir: (datos) =>
        ClinicaCreada.desdeJson(datos! as Map<String, Object?>),
  );

  /// Detalle administrativo de una clínica (CLI-003, CLI-008).
  Future<ClinicaDetalle> detalle(int clinicaId) =>
      _api.obtener('/plataforma/clinicas/$clinicaId', convertir: _detalle);

  /// Cambia nombre, contacto y zona horaria (CLI-003).
  Future<ClinicaDetalle> editar(int clinicaId, EditarClinicaRequest datos) =>
      _api.actualizar(
        '/plataforma/clinicas/$clinicaId',
        cuerpo: datos.aJson(),
        convertir: _detalle,
      );

  /// Suspende una clínica activa (CLI-004).
  Future<ClinicaDetalle> suspender(int clinicaId) => _api.enviar(
    '/plataforma/clinicas/$clinicaId/suspender',
    convertir: _detalle,
  );

  /// Reactiva una clínica suspendida (CLI-005).
  Future<ClinicaDetalle> reactivar(int clinicaId) => _api.enviar(
    '/plataforma/clinicas/$clinicaId/reactivar',
    convertir: _detalle,
  );

  /// Baja definitiva (CLI-006). El backend exige que [nombre] coincida con el
  /// de la clínica.
  Future<ClinicaDetalle> darDeBaja(int clinicaId, String nombre) => _api.enviar(
    '/plataforma/clinicas/$clinicaId/baja',
    cuerpo: {'nombre': nombre},
    convertir: _detalle,
  );

  static ClinicaDetalle _detalle(Object? datos) =>
      ClinicaDetalle.desdeJson(datos! as Map<String, Object?>);

  Future<PlanAsignado> asignarPlan({
    required int clinicaId,
    required int planId,
  }) => _api.actualizar(
    '/plataforma/clinicas/$clinicaId/plan',
    cuerpo: {'planId': planId},
    convertir: (datos) =>
        PlanAsignado.desdeJson(datos! as Map<String, Object?>),
  );

  Future<PagoPlan> registrarPago(int clinicaId, PagoPlanRequest pago) =>
      _api.enviar(
        '/plataforma/clinicas/$clinicaId/pagos',
        cuerpo: pago.aJson(),
        convertir: (datos) =>
            PagoPlan.desdeJson(datos! as Map<String, Object?>),
      );
}
