import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'proveedores.dart';

/// Consultas por página del historial.
const consultasPorPagina = 20;

/// Una aplicación del carnet (`VacunaAplicadaResponse`, VAC-005). No trae el
/// nombre de la vacuna: se resuelve con el catálogo. [proximaDosis] es la
/// efectiva; si un veterinario la ajustó, [proximaDosisAjustada] lo dice.
class VacunaAplicada {
  const VacunaAplicada({
    required this.id,
    required this.vacunaId,
    required this.fechaAplicacion,
    required this.proximaDosis,
    this.veterinarioId,
    this.proximaDosisAjustada = false,
    this.lote,
    this.observaciones,
  });

  factory VacunaAplicada.desdeJson(Map<String, Object?> json) => VacunaAplicada(
    id: (json['id']! as num).toInt(),
    vacunaId: (json['vacunaId']! as num).toInt(),
    fechaAplicacion: json['fechaAplicacion']! as String,
    proximaDosis: json['proximaDosis'] as String?,
    veterinarioId: (json['veterinarioId'] as num?)?.toInt(),
    proximaDosisAjustada: json['proximaDosisAjustada'] as bool? ?? false,
    lote: json['lote'] as String?,
    observaciones: json['observaciones'] as String?,
  );

  final int id;
  final int vacunaId;

  /// Fechas del contrato (AAAA-MM-DD), sin hora.
  final String fechaAplicacion;
  final String? proximaDosis;

  /// Veterinario que la aplicó (`id` de `GET /veterinarios`).
  final int? veterinarioId;
  final bool proximaDosisAjustada;
  final String? lote;
  final String? observaciones;
}

/// Expediente de una mascota en la consola (EXP-007, EXP-008, VAC-005). Solo
/// lo leen el `clinica_admin` y el veterinario; cada lectura del historial y
/// de una consulta queda auditada en el backend.
class RepositorioDeExpediente {
  RepositorioDeExpediente(this._api);

  final ApiCliente _api;

  Future<Pagina<ConsultaResumenResponse>> historial(
    int mascotaId,
    int pagina,
  ) => _api.obtenerPagina(
    '/mascotas/$mascotaId/consultas',
    parametros: {'page': pagina, 'size': consultasPorPagina},
    convertir: (e) =>
        ConsultaResumenResponse.fromJson(e! as Map<String, Object?>),
  );

  Future<ConsultaResponse> consulta(int id) => _api.obtener(
    '/consultas/$id',
    convertir: (datos) =>
        ConsultaResponse.fromJson(datos! as Map<String, Object?>),
  );

  /// Versiones de la consulta, de la más reciente a la más antigua (EXP-006).
  /// Cada lectura queda auditada en el backend.
  Future<List<ConsultaVersionResumenResponse>> versiones(int id) =>
      _api.obtener(
        '/consultas/$id/versiones',
        convertir: (datos) => [
          for (final e in datos! as List<Object?>)
            ConsultaVersionResumenResponse.fromJson(e! as Map<String, Object?>),
        ],
      );

  /// Una versión concreta con su contenido completo, de solo lectura.
  Future<ConsultaVersionResponse> version(int id, int numero) => _api.obtener(
    '/consultas/$id/versiones/$numero',
    convertir: (datos) =>
        ConsultaVersionResponse.fromJson(datos! as Map<String, Object?>),
  );

  Future<List<VacunaAplicada>> carnet(int mascotaId) => _api.obtener(
    '/mascotas/$mascotaId/vacunas',
    convertir: (datos) => [
      for (final e in datos! as List<Object?>)
        VacunaAplicada.desdeJson(e! as Map<String, Object?>),
    ],
  );

  /// Nombres del catálogo por `id`. Sin [incluirInactivas] solo trae las
  /// activas y una desactivada se muestra por su número. Pedir las inactivas es
  /// solo del administrador: a los demás roles el backend les responde 403.
  Future<Map<int, String>> nombresDeVacunas({bool incluirInactivas = false}) =>
      _api.obtener(
        '/vacunas/catalogo',
        parametros: incluirInactivas ? const {'incluirInactivos': true} : null,
        convertir: (datos) => {
          for (final e in datos! as List<Object?>)
            if (e case {'id': final num id, 'nombre': final String nombre})
              id.toInt(): nombre,
        },
      );
}

final repositorioDeExpedienteProvider = Provider<RepositorioDeExpediente>(
  (ref) => RepositorioDeExpediente(ref.watch(apiProvider)),
);
