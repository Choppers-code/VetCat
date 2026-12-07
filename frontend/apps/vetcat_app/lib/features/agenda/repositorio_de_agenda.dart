import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../sesion/controlador_de_clinica.dart';

/// Rango de la agenda en hora de la clínica: [desde] inclusivo, [hasta]
/// exclusivo.
typedef RangoDeAgenda = ({DateTime desde, DateTime hasta});

/// Llamadas de la agenda (contrato `docs/api/v1/openapi.yaml`).
class RepositorioDeAgenda {
  RepositorioDeAgenda(this._api);

  final ApiCliente _api;

  static const _hora = HoraDeClinica();

  /// Citas del rango (AGE-012). Las fechas van en hora de pared de la clínica,
  /// que es como el backend las interpreta.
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

/// Citas de un rango. Otra clínica no hereda la agenda (IDA-003).
final agendaProvider = FutureProvider.autoDispose
    .family<List<CitaResponse>, RangoDeAgenda>((ref, rango) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDeAgendaProvider).consultar(rango);
    });

/// «Hoy» según el dispositivo; las pruebas lo sustituyen. Se descarta cuando
/// nadie lo lee, para que la hora no se quede en la de la primera lectura.
final ahoraProvider = Provider.autoDispose<DateTime>((ref) => DateTime.now());
