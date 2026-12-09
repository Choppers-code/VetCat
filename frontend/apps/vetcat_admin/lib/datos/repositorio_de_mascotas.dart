import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'proveedores.dart';

String _dosCifras(int n) => n.toString().padLeft(2, '0');

/// Datos generales de una mascota (`MascotaRequest` y
/// `MascotaActualizacionRequest` del contrato, sin el propietario). Los
/// opcionales vacíos no se mandan.
class MascotaRequest {
  const MascotaRequest({
    required this.nombre,
    required this.especie,
    this.raza,
    this.sexo,
    this.fechaNacimiento,
    this.pesoKg,
    this.notas,
  });

  final String nombre;
  final Especie especie;
  final String? raza;
  final Sexo? sexo;
  final DateTime? fechaNacimiento;
  final num? pesoKg;
  final String? notas;

  Map<String, Object?> aJson() {
    final fecha = fechaNacimiento;
    return {
      'nombre': nombre,
      // Los valores del contrato son el nombre del enum en mayúsculas.
      'especie': especie.name.toUpperCase(),
      'raza': ?raza,
      'sexo': ?sexo?.name.toUpperCase(),
      if (fecha != null)
        'fechaNacimiento':
            '${fecha.year}-${_dosCifras(fecha.month)}-${_dosCifras(fecha.day)}',
      'pesoKg': ?pesoKg,
      'notas': ?notas,
    };
  }
}

/// Alta y edición de mascotas (PRO-005, PRO-006). La edición nunca manda el
/// propietario: no se cambia (PRO-008).
class RepositorioDeMascotas {
  RepositorioDeMascotas(this._api);

  final ApiCliente _api;

  Future<MascotaResponse> registrar(int propietarioId, MascotaRequest datos) =>
      _api.enviar(
        '/mascotas',
        cuerpo: {'propietarioId': propietarioId, ...datos.aJson()},
        convertir: _mascota,
      );

  Future<MascotaResponse> editar(int id, MascotaRequest datos) => _api
      .actualizar('/mascotas/$id', cuerpo: datos.aJson(), convertir: _mascota);

  /// Baja lógica (PRO-007). 409 si tiene citas futuras.
  Future<MascotaResponse> darDeBaja(int id) =>
      _api.enviar('/mascotas/$id/baja', convertir: _mascota);

  /// 409 si su propietario está de baja; cuenta para el límite del plan.
  Future<MascotaResponse> reactivar(int id) =>
      _api.enviar('/mascotas/$id/reactivar', convertir: _mascota);

  static MascotaResponse _mascota(Object? datos) =>
      MascotaResponse.fromJson(datos! as Map<String, Object?>);
}

final repositorioDeMascotasProvider = Provider<RepositorioDeMascotas>(
  (ref) => RepositorioDeMascotas(ref.watch(apiProvider)),
);
