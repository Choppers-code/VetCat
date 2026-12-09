import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../sesion/controlador_de_clinica.dart';

/// Llamadas para abrir la cita que menciona un aviso (NOT-005). El mismo id se
/// pide al endpoint del personal o al del portal según quién lo abra: el del
/// portal no devuelve consultorio, veterinario ni datos internos del cliente.
class RepositorioDeCitaDelAviso {
  RepositorioDeCitaDelAviso(this._api);

  final ApiCliente _api;

  /// Una cita de la agenda por su id. Solo personal; una cita de otra clínica
  /// responde 404.
  Future<CitaResponse> delPersonal(int id) => _api.obtener(
    '/citas/$id',
    convertir: (datos) => CitaResponse.fromJson(datos! as Map<String, Object?>),
  );

  /// Una cita propia del cliente por su id; una ajena o inexistente responde
  /// 404.
  Future<CitaPortalResponse> delCliente(int id) => _api.obtener(
    '/portal/citas/$id',
    convertir: (datos) =>
        CitaPortalResponse.fromJson(datos! as Map<String, Object?>),
  );
}

final repositorioDeCitaDelAvisoProvider = Provider<RepositorioDeCitaDelAviso>(
  (ref) => RepositorioDeCitaDelAviso(ref.watch(apiProvider)),
);

/// La cita de un aviso para el personal. Otra clínica no la hereda (IDA-003).
final citaDelAvisoDelPersonalProvider =
    FutureProvider.autoDispose.family<CitaResponse, int>((ref, id) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDeCitaDelAvisoProvider).delPersonal(id);
    });

/// La cita de un aviso para el cliente, sin datos internos. Otra clínica no la
/// hereda (IDA-003).
final citaDelAvisoDelClienteProvider =
    FutureProvider.autoDispose.family<CitaPortalResponse, int>((ref, id) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDeCitaDelAvisoProvider).delCliente(id);
    });
