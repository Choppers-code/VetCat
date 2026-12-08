import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../sesion/controlador_de_clinica.dart';

/// Roles con bandeja de avisos (NOT-005). El backend rechaza al resto.
const rolesConNotificaciones = ['cliente', 'veterinario'];

/// Si con [roles] hay bandeja de avisos.
bool recibeNotificaciones(Iterable<String> roles) =>
    roles.any(rolesConNotificaciones.contains);

/// Un aviso de la bandeja. El texto es general: nunca trae datos clínicos.
class Notificacion {
  const Notificacion({
    required this.id,
    required this.titulo,
    required this.texto,
    required this.leida,
    required this.creadaEn,
    this.referenciaTipo,
    this.referenciaId,
  });

  factory Notificacion.fromJson(Map<String, Object?> json) => Notificacion(
    id: json['id']! as int,
    titulo: json['titulo']! as String,
    texto: json['texto']! as String,
    leida: json['leida']! as bool,
    creadaEn: DateTime.parse(json['creadaEn']! as String).toLocal(),
    referenciaTipo: json['referenciaTipo'] as String?,
    referenciaId: json['referenciaId'] as int?,
  );

  final int id;
  final String titulo;
  final String texto;
  final bool leida;
  final DateTime creadaEn;
  final String? referenciaTipo;
  final int? referenciaId;
}

/// Tope de avisos por consulta: el máximo que acepta la API (1 a 100).
const limiteDeBandeja = 100;

/// Llamadas de la bandeja (contrato `docs/api/v1/openapi.yaml`). Son los
/// avisos del usuario en la clínica del token.
class RepositorioDeNotificaciones {
  RepositorioDeNotificaciones(this._api);

  final ApiCliente _api;

  /// Los más recientes primero, hasta [limiteDeBandeja].
  Future<List<Notificacion>> bandeja() => _api.obtener(
    '/notificaciones',
    parametros: {'limite': limiteDeBandeja},
    convertir: (d) => [
      for (final e
          in (d! as Map<String, Object?>)['notificaciones']! as List<Object?>)
        Notificacion.fromJson(e! as Map<String, Object?>),
    ],
  );

  Future<int> noLeidas() => _api.obtener(
    '/notificaciones/contador',
    convertir: (d) => (d! as Map<String, Object?>)['noLeidas']! as int,
  );

  Future<void> marcarLeida(int id) =>
      _api.actualizar<void>('/notificaciones/$id/leida', convertir: (_) {});

  Future<void> marcarTodasLeidas() =>
      _api.actualizar<void>('/notificaciones/leidas', convertir: (_) {});
}

final repositorioDeNotificacionesProvider =
    Provider<RepositorioDeNotificaciones>(
      (ref) => RepositorioDeNotificaciones(ref.watch(apiProvider)),
    );

/// Bandeja de la clínica activa. Otra clínica no la hereda (IDA-003).
final bandejaProvider = FutureProvider.autoDispose<List<Notificacion>>((ref) {
  ref.watch(clinicaIdProvider);
  return ref.watch(repositorioDeNotificacionesProvider).bandeja();
});

/// Avisos sin leer de la clínica activa. Mientras no haya push (NOT-008) se
/// vuelve a pedir cada minuto, como la hora del tablero.
final noLeidasProvider = FutureProvider.autoDispose<int>((ref) {
  ref.watch(clinicaIdProvider);
  final cadaMinuto = Timer(const Duration(minutes: 1), ref.invalidateSelf);
  ref.onDispose(cadaMinuto.cancel);
  return ref.watch(repositorioDeNotificacionesProvider).noLeidas();
});
