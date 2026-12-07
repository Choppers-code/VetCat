import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../sesion/controlador_de_clinica.dart';

/// Solo la fecha, sin hora ni zona: el backend manda y recibe `yyyy-MM-dd`.
DateTime _fecha(Object? json) => DateTime.parse(json! as String);

String _fechaJson(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Una aplicación vigente de la cartilla (VAC-002 a VAC-005). Trae el id de la
/// vacuna, no su nombre: el nombre sale del catálogo.
class VacunaAplicada {
  const VacunaAplicada({
    required this.id,
    required this.mascotaId,
    required this.vacunaId,
    required this.fechaAplicacion,
    required this.proximaDosisCalculada,
    required this.proximaDosis,
    required this.version,
    this.lote,
    this.observaciones,
    this.proximaDosisAjustada = false,
  });

  factory VacunaAplicada.fromJson(Map<String, Object?> json) => VacunaAplicada(
    id: (json['id']! as num).toInt(),
    mascotaId: (json['mascotaId']! as num).toInt(),
    vacunaId: (json['vacunaId']! as num).toInt(),
    fechaAplicacion: _fecha(json['fechaAplicacion']),
    lote: json['lote'] as String?,
    observaciones: json['observaciones'] as String?,
    proximaDosisCalculada: _fecha(json['proximaDosisCalculada']),
    proximaDosis: _fecha(json['proximaDosis']),
    proximaDosisAjustada: json['proximaDosisAjustada'] as bool? ?? false,
    version: (json['version']! as num).toInt(),
  );

  final int id;
  final int mascotaId;
  final int vacunaId;
  final DateTime fechaAplicacion;
  final String? lote;
  final String? observaciones;

  /// Fecha de aplicación más el intervalo que tenía la vacuna al aplicarla.
  final DateTime proximaDosisCalculada;

  /// La que cuenta: la calculada o el ajuste manual (VAC-004).
  final DateTime proximaDosis;
  final bool proximaDosisAjustada;

  /// Última versión; corregir la exige como base.
  final int version;

  /// Días entre la aplicación y la dosis calculada: el intervalo con el que se
  /// registró, que una corrección conserva aunque el catálogo cambie.
  int get intervaloDias =>
      proximaDosisCalculada.difference(fechaAplicacion).inDays;
}

/// Llamadas de la cartilla y de las aplicaciones (contrato
/// `docs/api/v1/openapi.yaml`). Leer es de `veterinario` y `clinica_admin`;
/// aplicar y corregir, solo del `veterinario`.
class RepositorioDeAplicaciones {
  RepositorioDeAplicaciones(this._api);

  final ApiCliente _api;

  Future<List<VacunaAplicada>> cartilla(int mascotaId) => _api.obtener(
    '/mascotas/$mascotaId/vacunas',
    convertir: (d) => [
      for (final e in d! as List<Object?>)
        VacunaAplicada.fromJson(e! as Map<String, Object?>),
    ],
  );

  Map<String, Object?> _cuerpo({
    required int mascotaId,
    required int vacunaId,
    required DateTime fechaAplicacion,
    String? lote,
    String? observaciones,
    DateTime? proximaDosis,
  }) => {
    'mascotaId': mascotaId,
    'vacunaId': vacunaId,
    'fechaAplicacion': _fechaJson(fechaAplicacion),
    'lote': lote,
    'observaciones': observaciones,
    'proximaDosis': proximaDosis == null ? null : _fechaJson(proximaDosis),
  };

  /// Sin [proximaDosis] el backend la calcula con el intervalo de la vacuna.
  Future<VacunaAplicada> aplicar({
    required int mascotaId,
    required int vacunaId,
    required DateTime fechaAplicacion,
    String? lote,
    String? observaciones,
    DateTime? proximaDosis,
  }) => _api.enviar(
    '/vacunas/aplicaciones',
    cuerpo: _cuerpo(
      mascotaId: mascotaId,
      vacunaId: vacunaId,
      fechaAplicacion: fechaAplicacion,
      lote: lote,
      observaciones: observaciones,
      proximaDosis: proximaDosis,
    ),
    convertir: (d) => VacunaAplicada.fromJson(d! as Map<String, Object?>),
  );

  /// Crea una versión nueva; si otra persona corrigió antes, el backend
  /// responde 409.
  Future<VacunaAplicada> corregir(
    VacunaAplicada original, {
    required DateTime fechaAplicacion,
    String? lote,
    String? observaciones,
    DateTime? proximaDosis,
  }) => _api.actualizar(
    '/vacunas/aplicaciones/${original.id}',
    cuerpo: {
      ..._cuerpo(
        mascotaId: original.mascotaId,
        vacunaId: original.vacunaId,
        fechaAplicacion: fechaAplicacion,
        lote: lote,
        observaciones: observaciones,
        proximaDosis: proximaDosis,
      ),
      'versionBase': original.version,
    },
    convertir: (d) => VacunaAplicada.fromJson(d! as Map<String, Object?>),
  );
}

final repositorioDeAplicacionesProvider = Provider<RepositorioDeAplicaciones>(
  (ref) => RepositorioDeAplicaciones(ref.watch(apiProvider)),
);

/// Cartilla de una mascota. Otra clínica no hereda la lista (IDA-003).
final cartillaProvider = FutureProvider.autoDispose
    .family<List<VacunaAplicada>, int>((ref, mascotaId) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDeAplicacionesProvider).cartilla(mascotaId);
    });
