import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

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

final repositorioDeVacunasProvider = Provider<RepositorioDeVacunas>(
  (ref) => RepositorioDeVacunas(ref.watch(apiProvider)),
);

/// Catálogo activo. Otra clínica no hereda la lista (IDA-003).
final catalogoDeVacunasProvider =
    FutureProvider.autoDispose<List<VacunaDelCatalogo>>((ref) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDeVacunasProvider).catalogo();
    });
