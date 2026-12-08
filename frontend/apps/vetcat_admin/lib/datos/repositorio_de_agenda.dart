import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'proveedores.dart';

/// Rango de la agenda en hora de la clínica: [desde] inclusivo, [hasta]
/// exclusivo. Mismo contrato que la agenda de la app.
typedef RangoDeAgenda = ({DateTime desde, DateTime hasta});

/// Citas de la agenda (AGE-012), con el modelo de `vetcat_core`.
class RepositorioDeAgenda {
  RepositorioDeAgenda(this._api);

  final ApiCliente _api;

  static const _hora = HoraDeClinica();

  /// Las fechas van en hora de pared de la clínica, que es como el backend
  /// las interpreta. Los filtros vacíos no se mandan.
  Future<List<CitaResponse>> consultar(
    RangoDeAgenda rango, {
    int? veterinarioId,
    int? consultorioId,
  }) => _api.obtener(
    '/citas',
    parametros: {
      'desde': _hora.toJson(rango.desde),
      'hasta': _hora.toJson(rango.hasta),
      'veterinarioId': ?veterinarioId,
      'consultorioId': ?consultorioId,
    },
    convertir: (datos) => [
      for (final e in datos! as List<Object?>)
        CitaResponse.fromJson(e! as Map<String, Object?>),
    ],
  );
}

final repositorioDeAgendaProvider = Provider<RepositorioDeAgenda>(
  (ref) => RepositorioDeAgenda(ref.watch(apiProvider)),
);
