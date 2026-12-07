import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../sesion/controlador_de_clinica.dart';

/// Llamadas del expediente clínico (contrato `docs/api/v1/openapi.yaml`).
class RepositorioDeExpediente {
  RepositorioDeExpediente(this._api);

  final ApiCliente _api;

  /// Historial de la mascota, de la más reciente a la más antigua (EXP-007).
  /// Cada lectura queda auditada en el backend.
  Future<Pagina<ConsultaResumenResponse>> historial(
    int mascotaId, {
    int pagina = 0,
  }) => _api.obtenerPagina(
    '/mascotas/$mascotaId/consultas',
    parametros: {'page': pagina, 'size': 20},
    convertir: (e) =>
        ConsultaResumenResponse.fromJson(e! as Map<String, Object?>),
  );

  /// Abre una consulta sin cita para la mascota (EXP-003). Solo veterinario.
  Future<ConsultaEscrituraResponse> abrir(int mascotaId) => _api.enviar(
    '/consultas',
    cuerpo: {'mascotaId': mascotaId},
    convertir: (d) =>
        ConsultaEscrituraResponse.fromJson(d! as Map<String, Object?>),
  );

  /// Última versión de la consulta (EXP-008). Cada lectura queda auditada.
  Future<ConsultaResponse> consulta(int id) => _api.obtener(
    '/consultas/$id',
    convertir: (d) => ConsultaResponse.fromJson(d! as Map<String, Object?>),
  );

  /// Guarda una versión nueva (EXP-002). 409 si `versionBase` ya no es la última.
  Future<ConsultaEscrituraResponse> guardar(
    int id,
    ConsultaVersionRequest cuerpo,
  ) => _api.actualizar(
    '/consultas/$id',
    cuerpo: cuerpo.toJson(),
    convertir: (d) =>
        ConsultaEscrituraResponse.fromJson(d! as Map<String, Object?>),
  );

  /// Cierra la consulta (EXP-005). 422 sin diagnóstico o tratamiento.
  Future<ConsultaEscrituraResponse> cerrar(int id) => _api.enviar(
    '/consultas/$id/cerrar',
    convertir: (d) =>
        ConsultaEscrituraResponse.fromJson(d! as Map<String, Object?>),
  );

  /// Versiones de la consulta, de la más reciente a la más antigua
  /// (EXP-006). Cada lectura queda auditada en el backend.
  Future<List<ConsultaVersionResumenResponse>> versiones(int id) =>
      _api.obtener(
        '/consultas/$id/versiones',
        convertir: (d) => [
          for (final e in d! as List<Object?>)
            ConsultaVersionResumenResponse.fromJson(e! as Map<String, Object?>),
        ],
      );

  /// Una versión concreta con su contenido completo, de solo lectura
  /// (EXP-006). Cada lectura queda auditada en el backend.
  Future<ConsultaVersionResponse> version(int id, int numero) => _api.obtener(
    '/consultas/$id/versiones/$numero',
    convertir: (d) =>
        ConsultaVersionResponse.fromJson(d! as Map<String, Object?>),
  );

  /// Receta de la última versión en PDF (EXP-009). La genera la API al
  /// momento: la app solo recibe los bytes, no los guarda.
  Future<Uint8List> recetaPdf(int id) =>
      _api.descargar('/consultas/$id/receta.pdf');
}

final repositorioDeExpedienteProvider = Provider<RepositorioDeExpediente>(
  (ref) => RepositorioDeExpediente(ref.watch(apiProvider)),
);

/// Otra clínica no hereda el historial abierto (IDA-003).
final historialProvider = FutureProvider.autoDispose
    .family<Pagina<ConsultaResumenResponse>, int>((ref, mascotaId) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDeExpedienteProvider).historial(mascotaId);
    });

/// La consulta abierta en pantalla. Otra clínica no hereda lo clínico (IDA-003)
/// y al salir de la pantalla no queda nada en memoria.
final consultaProvider = FutureProvider.autoDispose
    .family<ConsultaResponse, int>((ref, id) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDeExpedienteProvider).consulta(id);
    });

/// Versiones de la consulta abierta en pantalla (EXP-006). Otra clínica no
/// hereda lo clínico (IDA-003) y al salir de la pantalla no queda nada.
final versionesProvider = FutureProvider.autoDispose
    .family<List<ConsultaVersionResumenResponse>, int>((ref, id) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDeExpedienteProvider).versiones(id);
    });

/// Una versión concreta, de solo lectura. Se identifica por consulta y número.
final versionProvider = FutureProvider.autoDispose
    .family<ConsultaVersionResponse, ({int consultaId, int numero})>((
      ref,
      clave,
    ) {
      ref.watch(clinicaIdProvider);
      return ref
          .watch(repositorioDeExpedienteProvider)
          .version(clave.consultaId, clave.numero);
    });

/// Roles de la persona en la clínica activa.
final rolesProvider = Provider.autoDispose<List<String>>(
  (ref) => switch (ref.watch(clinicaProvider)) {
    EnClinica(:final sesion) => sesion.roles,
    _ => const [],
  },
);
