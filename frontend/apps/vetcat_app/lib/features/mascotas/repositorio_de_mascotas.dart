import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../sesion/controlador_de_clinica.dart';

String _dosCifras(int n) => n.toString().padLeft(2, '0');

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

  Map<String, Object?> toJson() {
    final f = fechaNacimiento;
    return {
      'propietarioId': propietarioId,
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
}

/// Llamadas del módulo de mascotas (contrato `docs/api/v1/openapi.yaml`).
class RepositorioDeMascotas {
  RepositorioDeMascotas(this._api);

  final ApiCliente _api;

  Future<MascotaResponse> ficha(int id) => _api.obtener(
    '/mascotas/$id',
    convertir: (datos) =>
        MascotaResponse.fromJson(datos! as Map<String, Object?>),
  );

  Future<MascotaResponse> registrar(MascotaRequest datos) => _api.enviar(
    '/mascotas',
    cuerpo: datos.toJson(),
    convertir: (datos) =>
        MascotaResponse.fromJson(datos! as Map<String, Object?>),
  );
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
