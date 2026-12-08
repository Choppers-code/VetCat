import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../expediente/repositorio_de_expediente.dart';
import '../sesion/controlador_de_clinica.dart';

/// Una vacuna del catálogo de la clínica (VAC-001). El backend manda dos
/// formas: veterinario y administrador reciben `id` e `intervaloDias`; la
/// recepción solo nombre, especie y, con inventario, la existencia (VAC-008).
/// Por eso `id`, `intervaloDias` y `existencia` pueden faltar.
class VacunaDelCatalogo {
  const VacunaDelCatalogo({
    required this.nombre,
    required this.especie,
    this.id,
    this.intervaloDias,
    this.existencia,
    this.activo = true,
  });

  factory VacunaDelCatalogo.fromJson(Map<String, Object?> json) =>
      VacunaDelCatalogo(
        id: (json['id'] as num?)?.toInt(),
        nombre: json['nombre']! as String,
        especie: Especie.values.firstWhere(
          (e) => e.name.toUpperCase() == json['especie'],
          orElse: () => Especie.otra,
        ),
        intervaloDias: (json['intervaloDias'] as num?)?.toInt(),
        existencia: (json['existencia'] as num?)?.toInt(),
        activo: json['activo'] as bool? ?? true,
      );

  final int? id;
  final String nombre;
  final Especie especie;

  /// Días entre una dosis y la siguiente; la recepción no lo recibe.
  final int? intervaloDias;

  /// Unidades en inventario, solo si la clínica lleva inventario.
  final int? existencia;
  final bool activo;
}

/// Fecha en el formato del contrato (`date`: aaaa-mm-dd), sin hora.
String fechaIso(DateTime fecha) =>
    '${fecha.year.toString().padLeft(4, '0')}-'
    '${fecha.month.toString().padLeft(2, '0')}-'
    '${fecha.day.toString().padLeft(2, '0')}';

/// Una aplicación del carnet (`VacunaAplicadaResponse`, VAC-005). No trae el
/// nombre de la vacuna: se resuelve con el catálogo. `proximaDosis` es la
/// efectiva (puede estar ajustada) y `proximaDosisCalculada` la del intervalo.
class VacunaAplicada {
  const VacunaAplicada({
    required this.id,
    required this.mascotaId,
    required this.vacunaId,
    required this.fechaAplicacion,
    required this.veterinarioId,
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
    fechaAplicacion: DateTime.parse(json['fechaAplicacion']! as String),
    veterinarioId: (json['veterinarioId']! as num).toInt(),
    lote: json['lote'] as String?,
    observaciones: json['observaciones'] as String?,
    proximaDosisCalculada: DateTime.parse(
      json['proximaDosisCalculada']! as String,
    ),
    proximaDosis: DateTime.parse(json['proximaDosis']! as String),
    proximaDosisAjustada: json['proximaDosisAjustada'] as bool? ?? false,
    version: (json['version']! as num).toInt(),
  );

  final int id;
  final int mascotaId;
  final int vacunaId;
  final DateTime fechaAplicacion;
  final int veterinarioId;
  final String? lote;
  final String? observaciones;
  final DateTime proximaDosisCalculada;
  final DateTime proximaDosis;
  final bool proximaDosisAjustada;

  /// Última versión conocida: se manda como `versionBase` al corregir.
  final int version;
}

/// Llamadas del catálogo (contrato `docs/api/v1/openapi.yaml`). Crear y
/// editar son del `clinica_admin` y del `veterinario`; `conceptoId`, que solo
/// asocia el administrador, no se manda desde la app.
class RepositorioDeVacunas {
  RepositorioDeVacunas(this._api);

  final ApiCliente _api;

  /// Solo las vacunas activas: una desactivada deja de ofrecerse.
  Future<List<VacunaDelCatalogo>> catalogo() => _api.obtener(
    '/vacunas/catalogo',
    convertir: (d) => [
      for (final e in d! as List<Object?>)
        VacunaDelCatalogo.fromJson(e! as Map<String, Object?>),
    ],
  );

  Map<String, Object?> _cuerpo(
    String nombre,
    Especie especie,
    int intervaloDias,
  ) => {
    'nombre': nombre,
    'especie': especie.name.toUpperCase(),
    'intervaloDias': intervaloDias,
  };

  Future<void> crear({
    required String nombre,
    required Especie especie,
    required int intervaloDias,
  }) => _api.enviar<void>(
    '/vacunas/catalogo',
    cuerpo: _cuerpo(nombre, especie, intervaloDias),
    convertir: (_) {},
  );

  /// Editar no recalcula las próximas dosis ya registradas. Con
  /// `activo: false` la vacuna se desactiva sin borrar sus aplicaciones.
  Future<void> editar(
    int id, {
    required String nombre,
    required Especie especie,
    required int intervaloDias,
    bool activo = true,
  }) => _api.actualizar<void>(
    '/vacunas/catalogo/$id',
    cuerpo: {..._cuerpo(nombre, especie, intervaloDias), 'activo': activo},
    convertir: (_) {},
  );
}

/// Aplicaciones clínicas del carnet: cartilla, alta y corrección (VAC-002 a
/// VAC-005). El catálogo vive en [RepositorioDeVacunas]; solo el veterinario
/// escribe y la recepción no lee.
class RepositorioDeAplicaciones {
  RepositorioDeAplicaciones(this._api);

  final ApiCliente _api;

  /// Cartilla de la mascota (VAC-005): todas sus aplicaciones. Cada lectura
  /// queda auditada en el backend.
  Future<List<VacunaAplicada>> cartilla(int mascotaId) => _api.obtener(
    '/mascotas/$mascotaId/vacunas',
    convertir: (d) => [
      for (final e in d! as List<Object?>)
        VacunaAplicada.fromJson(e! as Map<String, Object?>),
    ],
  );

  /// Registra una aplicación (VAC-002). Solo el veterinario. La próxima dosis
  /// la calcula el backend; `proximaDosis` solo se manda cuando se ajusta.
  Future<VacunaAplicada> aplicar({
    required int mascotaId,
    required int vacunaId,
    required DateTime fechaAplicacion,
    String? lote,
    String? observaciones,
    DateTime? proximaDosis,
  }) => _api.enviar(
    '/vacunas/aplicaciones',
    cuerpo: {
      'mascotaId': mascotaId,
      'vacunaId': vacunaId,
      'fechaAplicacion': fechaIso(fechaAplicacion),
      'lote': lote,
      'observaciones': observaciones,
      'proximaDosis': proximaDosis == null ? null : fechaIso(proximaDosis),
    },
    convertir: (d) => VacunaAplicada.fromJson(d! as Map<String, Object?>),
  );

  /// Corrige una aplicación con la versión conocida (VAC-002, EXP-006). Un
  /// 409 significa que otra persona guardó antes; un 422, que los datos no
  /// pasan la validación. Mascota y vacuna no cambian.
  Future<VacunaAplicada> corregir(
    int id, {
    required int mascotaId,
    required int vacunaId,
    required int versionBase,
    required DateTime fechaAplicacion,
    String? lote,
    String? observaciones,
    DateTime? proximaDosis,
  }) => _api.actualizar(
    '/vacunas/aplicaciones/$id',
    cuerpo: {
      'mascotaId': mascotaId,
      'vacunaId': vacunaId,
      'versionBase': versionBase,
      'fechaAplicacion': fechaIso(fechaAplicacion),
      'lote': lote,
      'observaciones': observaciones,
      'proximaDosis': proximaDosis == null ? null : fechaIso(proximaDosis),
    },
    convertir: (d) => VacunaAplicada.fromJson(d! as Map<String, Object?>),
  );
}

final repositorioDeVacunasProvider = Provider<RepositorioDeVacunas>(
  (ref) => RepositorioDeVacunas(ref.watch(apiProvider)),
);

final repositorioDeAplicacionesProvider = Provider<RepositorioDeAplicaciones>(
  (ref) => RepositorioDeAplicaciones(ref.watch(apiProvider)),
);

/// Catálogo activo. Otra clínica no hereda la lista (IDA-003).
final catalogoDeVacunasProvider =
    FutureProvider.autoDispose<List<VacunaDelCatalogo>>((ref) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDeVacunasProvider).catalogo();
    });

/// Cartilla de una mascota. Otra clínica no hereda la lista (IDA-003).
final cartillaDeVacunasProvider = FutureProvider.autoDispose
    .family<List<VacunaAplicada>, int>((ref, mascotaId) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDeAplicacionesProvider).cartilla(mascotaId);
    });

/// Roles que reciben las alertas de dosis (VAC-007). La recepción no las pide
/// y el backend también le responde 403.
const rolesQueLeenLasAlertas = {'veterinario', 'clinica_admin'};

/// Estado de una dosis en la lista de alertas (VAC-007).
enum EstadoDeAlerta { vencida, proxima }

/// Una dosis vencida o próxima de una mascota activa (`VacunaAlertaResponse`,
/// VAC-007). El backend la calcula en la zona horaria de la clínica; la app no
/// recalcula fechas.
class AlertaDeVacuna {
  const AlertaDeVacuna({
    required this.mascotaId,
    required this.mascotaNombre,
    required this.propietarioNombre,
    required this.vacunaId,
    required this.vacunaNombre,
    required this.proximaDosis,
    required this.diasRestantes,
    required this.estado,
  });

  factory AlertaDeVacuna.fromJson(Map<String, Object?> json) => AlertaDeVacuna(
    mascotaId: (json['mascotaId']! as num).toInt(),
    mascotaNombre: json['mascotaNombre']! as String,
    propietarioNombre: json['propietarioNombre']! as String,
    vacunaId: (json['vacunaId']! as num).toInt(),
    vacunaNombre: json['vacunaNombre']! as String,
    proximaDosis: DateTime.parse(json['proximaDosis']! as String),
    diasRestantes: (json['diasRestantes']! as num).toInt(),
    estado: EstadoDeAlerta.values.firstWhere(
      (e) => e.name.toUpperCase() == json['estado'],
      orElse: () => EstadoDeAlerta.proxima,
    ),
  );

  final int mascotaId;
  final String mascotaNombre;
  final String propietarioNombre;
  final int vacunaId;
  final String vacunaNombre;
  final DateTime proximaDosis;

  /// Días que faltan (positivo) o que pasaron desde la fecha (negativo), en la
  /// zona de la clínica.
  final int diasRestantes;
  final EstadoDeAlerta estado;

  bool get vencida => estado == EstadoDeAlerta.vencida;
}

/// Vencidas primero, la más atrasada arriba; después las próximas, la más
/// cercana arriba (VAC-007). Empates: fecha y nombre de la mascota.
List<AlertaDeVacuna> ordenarAlertas(Iterable<AlertaDeVacuna> alertas) {
  final lista = [...alertas];
  lista.sort((a, b) {
    if (a.vencida != b.vencida) return a.vencida ? -1 : 1;
    final porDias = a.diasRestantes.compareTo(b.diasRestantes);
    if (porDias != 0) return porDias;
    final porFecha = a.proximaDosis.compareTo(b.proximaDosis);
    return porFecha != 0
        ? porFecha
        : a.mascotaNombre.compareTo(b.mascotaNombre);
  });
  return lista;
}

/// Alertas de vacunas de la clínica activa (VAC-007). Solo el veterinario y
/// el administrador; la recepción no llega a la API.
class RepositorioDeAlertas {
  RepositorioDeAlertas(this._api);

  final ApiCliente _api;

  /// Lista completa: el contrato devuelve un arreglo, no una página.
  Future<List<AlertaDeVacuna>> alertas() => _api.obtener(
    '/vacunas/alertas',
    convertir: (d) => [
      for (final e in d! as List<Object?>)
        AlertaDeVacuna.fromJson(e! as Map<String, Object?>),
    ],
  );
}

final repositorioDeAlertasProvider = Provider<RepositorioDeAlertas>(
  (ref) => RepositorioDeAlertas(ref.watch(apiProvider)),
);

/// Dosis vencidas y próximas de la clínica activa. Sin rol de lectura no se
/// llama a la API: devuelve una lista vacía. Otra clínica no hereda la lista
/// (IDA-003).
final alertasDeVacunasProvider =
    FutureProvider.autoDispose<List<AlertaDeVacuna>>((ref) async {
      ref.watch(clinicaIdProvider);
      final roles = ref.watch(rolesProvider);
      if (!roles.any(rolesQueLeenLasAlertas.contains)) return const [];
      final lista = await ref.watch(repositorioDeAlertasProvider).alertas();
      return ordenarAlertas(lista);
    });
