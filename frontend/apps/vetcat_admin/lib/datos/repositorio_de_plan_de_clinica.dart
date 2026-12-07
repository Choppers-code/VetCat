import 'package:vetcat_core/vetcat_core.dart';

import 'modelos_de_plan.dart';

/// `GET /clinica/plan`: solo lectura, con el token de la clínica activa.
class RepositorioDePlanDeClinica {
  RepositorioDePlanDeClinica(this._api);

  final ApiCliente _api;

  Future<PlanDeClinica> miPlan() => _api.obtener(
    '/clinica/plan',
    convertir: (datos) =>
        PlanDeClinica.desdeJson(datos! as Map<String, Object?>),
  );
}
