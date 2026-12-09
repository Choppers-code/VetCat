import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'modelos_de_inventario.dart';
import 'proveedores.dart';

/// Especie del contrato (`PERRO`, `GATO`…) con el enum de `vetcat_core`.
Especie especieDesdeContrato(Object? valor) =>
    Especie.values.byName((valor! as String).toLowerCase());

String especieAlContrato(Especie especie) => especie.name.toUpperCase();

/// Vacuna del catálogo de la clínica (VAC-001). El administrador y el
/// veterinario reciben `id`, `intervaloDias` y `activo`; la recepción
/// (VAC-008) solo nombre, especie y existencia, así que se toleran nulos como
/// en la app.
class VacunaDelCatalogo {
  const VacunaDelCatalogo({
    required this.id,
    required this.nombre,
    required this.especie,
    required this.intervaloDias,
    required this.activo,
    this.conceptoId,
  });

  factory VacunaDelCatalogo.desdeJson(Map<String, Object?> json) =>
      VacunaDelCatalogo(
        id: (json['id'] as num?)?.toInt(),
        nombre: json['nombre']! as String,
        especie: especieDesdeContrato(json['especie']),
        intervaloDias: (json['intervaloDias'] as num?)?.toInt(),
        // La recepción solo ve las activas.
        activo: json['activo'] as bool? ?? true,
        conceptoId: (json['conceptoId'] as num?)?.toInt(),
      );

  final int? id;
  final String nombre;
  final Especie especie;
  final int? intervaloDias;
  final bool activo;

  /// Concepto de caja con el que se cobra, si lo hay (requiere `ventas`).
  final int? conceptoId;
}

/// Alta y edición. El backend toma `conceptoId: null` como «quitar el
/// concepto», así que la edición siempre manda el que debe quedar.
class VacunaCatalogoRequest {
  const VacunaCatalogoRequest({
    required this.nombre,
    required this.especie,
    required this.intervaloDias,
    required this.activo,
    this.conceptoId,
  });

  final String nombre;
  final Especie especie;
  final int intervaloDias;
  final bool activo;
  final int? conceptoId;

  Map<String, Object?> aJson() => {
    'nombre': nombre,
    'especie': especieAlContrato(especie),
    'intervaloDias': intervaloDias,
    'activo': activo,
    'conceptoId': conceptoId,
  };
}

enum EstadoDeAlerta { vencida, proxima }

/// Dosis vencida o por vencer de una mascota (VAC-007).
class AlertaDeVacuna {
  const AlertaDeVacuna({
    required this.mascotaId,
    required this.propietarioId,
    required this.mascotaNombre,
    required this.propietarioNombre,
    required this.vacunaNombre,
    required this.proximaDosis,
    required this.diasRestantes,
    required this.estado,
  });

  factory AlertaDeVacuna.desdeJson(Map<String, Object?> json) => AlertaDeVacuna(
    mascotaId: (json['mascotaId']! as num).toInt(),
    propietarioId: (json['propietarioId']! as num).toInt(),
    mascotaNombre: json['mascotaNombre']! as String,
    propietarioNombre: json['propietarioNombre']! as String,
    vacunaNombre: json['vacunaNombre']! as String,
    proximaDosis: json['proximaDosis']! as String,
    diasRestantes: (json['diasRestantes']! as num).toInt(),
    estado: json['estado'] == 'VENCIDA'
        ? EstadoDeAlerta.vencida
        : EstadoDeAlerta.proxima,
  );

  final int mascotaId;
  final int propietarioId;
  final String mascotaNombre;
  final String propietarioNombre;
  final String vacunaNombre;

  /// AAAA-MM-DD, en la zona de la clínica.
  final String proximaDosis;

  /// Negativo si ya venció.
  final int diasRestantes;
  final EstadoDeAlerta estado;
}

/// Catálogo y alertas de vacunas (VAC-001, VAC-007).
class RepositorioDeVacunas {
  RepositorioDeVacunas(this._api);

  final ApiCliente _api;

  Future<List<VacunaDelCatalogo>> catalogo() => _api.obtener(
    '/vacunas/catalogo',
    // La pantalla es solo del administrador: pide también las inactivas para
    // que «Activar» sea alcanzable (#602).
    parametros: const {'incluirInactivos': true},
    convertir: (datos) => _lista(datos, VacunaDelCatalogo.desdeJson),
  );

  Future<VacunaDelCatalogo> crear(VacunaCatalogoRequest datos) => _api.enviar(
    '/vacunas/catalogo',
    cuerpo: datos.aJson(),
    convertir: _vacuna,
  );

  Future<VacunaDelCatalogo> editar(int id, VacunaCatalogoRequest datos) =>
      _api.actualizar(
        '/vacunas/catalogo/$id',
        cuerpo: datos.aJson(),
        convertir: _vacuna,
      );

  Future<List<AlertaDeVacuna>> alertas() => _api.obtener(
    '/vacunas/alertas',
    convertir: (datos) => _lista(datos, AlertaDeVacuna.desdeJson),
  );

  /// Conceptos activos para cobrar la vacuna; solo con la función `ventas`.
  Future<List<ConceptoDeCaja>> conceptos() => _api.obtener(
    '/conceptos',
    convertir: (datos) => _lista(datos, ConceptoDeCaja.desdeJson),
  );

  static VacunaDelCatalogo _vacuna(Object? datos) =>
      VacunaDelCatalogo.desdeJson(datos! as Map<String, Object?>);

  static List<T> _lista<T>(
    Object? datos,
    T Function(Map<String, Object?>) convertir,
  ) => [
    for (final elemento in datos! as List<Object?>)
      convertir(elemento! as Map<String, Object?>),
  ];
}

final repositorioDeVacunasProvider = Provider<RepositorioDeVacunas>(
  (ref) => RepositorioDeVacunas(ref.watch(apiProvider)),
);
