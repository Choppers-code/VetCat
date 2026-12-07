import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../sesion/controlador_de_clinica.dart';

/// Llamadas del formulario de cita (contrato `docs/api/v1/openapi.yaml`).
class RepositorioDeNuevaCita {
  RepositorioDeNuevaCita(this._api);

  final ApiCliente _api;

  static List<T> _lista<T>(
    Object? datos,
    T Function(Map<String, Object?>) desde,
  ) => [
    for (final e in datos! as List<Object?>) desde(e! as Map<String, Object?>),
  ];

  Future<List<ConsultorioResponse>> consultorios() => _api.obtener(
    '/consultorios',
    convertir: (d) => _lista(d, ConsultorioResponse.fromJson),
  );

  Future<List<VeterinarioResponse>> veterinarios() => _api.obtener(
    '/veterinarios',
    convertir: (d) => _lista(d, VeterinarioResponse.fromJson),
  );

  /// Franjas libres del día (AGE-013). [fecha] es `aaaa-mm-dd`.
  Future<List<FranjaDisponible>> franjas({
    required String fecha,
    required int veterinarioId,
    required int consultorioId,
    required int duracionMinutos,
  }) => _api.obtener(
    '/disponibilidad',
    parametros: {
      'fecha': fecha,
      'veterinarioId': veterinarioId,
      'consultorioId': consultorioId,
      'duracionMinutos': duracionMinutos,
    },
    convertir: (d) => _lista(d, FranjaDisponible.fromJson),
  );

  /// Crea la cita (AGE-001). Responde 409 si otra persona tomó la franja.
  Future<CitaResponse> crear(CitaRequest datos) => _api.enviar(
    '/citas',
    cuerpo: datos.toJson(),
    convertir: (d) => CitaResponse.fromJson(d! as Map<String, Object?>),
  );

  /// Reprograma la cita (AGE-006): la original se cancela y nace una nueva
  /// `PENDIENTE`. Mismas validaciones que [crear]; 409 si la franja se ocupó.
  Future<CitaResponse> reprogramar(int id, CitaRequest datos) => _api.enviar(
    '/citas/$id/reprogramar',
    cuerpo: datos.toJson(),
    convertir: (d) => CitaResponse.fromJson(d! as Map<String, Object?>),
  );
}

final repositorioDeNuevaCitaProvider = Provider<RepositorioDeNuevaCita>(
  (ref) => RepositorioDeNuevaCita(ref.watch(apiProvider)),
);

/// Consultorios activos. Otra clínica no hereda la lista (IDA-003).
final consultoriosProvider =
    FutureProvider.autoDispose<List<ConsultorioResponse>>((ref) async {
      ref.watch(clinicaIdProvider);
      final todos = await ref
          .watch(repositorioDeNuevaCitaProvider)
          .consultorios();
      return [
        for (final c in todos)
          if (c.activo) c,
      ];
    });

final veterinariosProvider =
    FutureProvider.autoDispose<List<VeterinarioResponse>>((ref) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDeNuevaCitaProvider).veterinarios();
    });
