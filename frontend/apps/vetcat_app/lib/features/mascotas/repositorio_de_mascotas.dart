import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../sesion/controlador_de_clinica.dart';

/// Llamadas del módulo de mascotas (contrato `docs/api/v1/openapi.yaml`).
class RepositorioDeMascotas {
  RepositorioDeMascotas(this._api);

  final ApiCliente _api;

  Future<MascotaResponse> ficha(int id) => _api.obtener(
    '/mascotas/$id',
    convertir: (datos) =>
        MascotaResponse.fromJson(datos! as Map<String, Object?>),
  );
}

final repositorioDeMascotasProvider = Provider<RepositorioDeMascotas>(
  (ref) => RepositorioDeMascotas(ref.watch(apiProvider)),
);

final mascotaProvider = FutureProvider.autoDispose.family<MascotaResponse, int>(
  (ref, id) {
    ref.watch(clinicaIdProvider); // otra clínica no hereda la ficha (IDA-003)
    return ref.watch(repositorioDeMascotasProvider).ficha(id);
  },
);
