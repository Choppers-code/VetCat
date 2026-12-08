import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../sesion/controlador_de_clinica.dart';

String _dosCifras(int n) => n.toString().padLeft(2, '0');

/// Datos generales de una mascota como los pide el contrato, sin el
/// propietario. Los campos opcionales vacíos no se mandan.
Map<String, Object?> _datosGenerales({
  required String nombre,
  required Especie especie,
  required String? raza,
  required Sexo? sexo,
  required DateTime? fechaNacimiento,
  required num? pesoKg,
  required String? notas,
}) {
  final f = fechaNacimiento;
  return {
    'nombre': nombre,
    // Los valores del contrato son el nombre del enum en mayúsculas.
    'especie': especie.name.toUpperCase(),
    'raza': ?raza,
    'sexo': ?sexo?.name.toUpperCase(),
    if (f != null)
      'fechaNacimiento':
          '${f.year}-${_dosCifras(f.month)}-${_dosCifras(f.day)}',
    'pesoKg': ?pesoKg,
    'notas': ?notas,
  };
}

/// Alta de una mascota (`MascotaRequest` del contrato, PRO-005). Los campos
/// opcionales vacíos no se mandan.
class MascotaRequest {
  const MascotaRequest({
    required this.propietarioId,
    required this.nombre,
    required this.especie,
    this.raza,
    this.sexo,
    this.fechaNacimiento,
    this.pesoKg,
    this.notas,
  });

  final int propietarioId;
  final String nombre;
  final Especie especie;
  final String? raza;
  final Sexo? sexo;
  final DateTime? fechaNacimiento;
  final num? pesoKg;
  final String? notas;

  Map<String, Object?> toJson() => {
    'propietarioId': propietarioId,
    ..._datosGenerales(
      nombre: nombre,
      especie: especie,
      raza: raza,
      sexo: sexo,
      fechaNacimiento: fechaNacimiento,
      pesoKg: pesoKg,
      notas: notas,
    ),
  };
}

/// Edición de una mascota (`MascotaActualizacionRequest` del contrato,
/// PRO-006). Reemplaza todos los datos generales: un campo opcional que no se
/// manda queda vacío. No lleva propietario: no se cambia (PRO-008) y el
/// backend rechaza el campo.
class MascotaActualizacionRequest {
  const MascotaActualizacionRequest({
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

  Map<String, Object?> toJson() => _datosGenerales(
    nombre: nombre,
    especie: especie,
    raza: raza,
    sexo: sexo,
    fechaNacimiento: fechaNacimiento,
    pesoKg: pesoKg,
    notas: notas,
  );
}

/// Llamadas del módulo de mascotas (contrato `docs/api/v1/openapi.yaml`).
class RepositorioDeMascotas {
  RepositorioDeMascotas(this._api);

  final ApiCliente _api;

  Future<MascotaResponse> ficha(int id) =>
      _api.obtener('/mascotas/$id', convertir: _mascota);

  Future<MascotaResponse> registrar(MascotaRequest datos) =>
      _api.enviar('/mascotas', cuerpo: datos.toJson(), convertir: _mascota);

  Future<MascotaResponse> editar(int id, MascotaActualizacionRequest datos) =>
      _api.actualizar(
        '/mascotas/$id',
        cuerpo: datos.toJson(),
        convertir: _mascota,
      );

  static MascotaResponse _mascota(Object? datos) =>
      MascotaResponse.fromJson(datos! as Map<String, Object?>);
}

final repositorioDeMascotasProvider = Provider<RepositorioDeMascotas>(
  (ref) => RepositorioDeMascotas(ref.watch(apiProvider)),
);

final mascotaProvider = FutureProvider.autoDispose.family<MascotaResponse, int>(
  (ref, id) {
    ref.watch(clinicaIdProvider); // otra clínica no hereda la ficha (IDA-003)
    return ref.watch(repositorioDeMascotasProvider).ficha(id);
  },
);
