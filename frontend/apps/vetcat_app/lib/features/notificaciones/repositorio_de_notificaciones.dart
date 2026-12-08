import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../expediente/repositorio_de_expediente.dart';
import '../sesion/controlador_de_clinica.dart';

/// Roles con bandeja propia (NOT-009). El backend responde 403 al resto.
const rolesConNotificaciones = {'cliente', 'veterinario'};

/// Si [roles] puede usar la bandeja de avisos.
bool tieneNotificaciones(Iterable<String> roles) =>
    roles.any(rolesConNotificaciones.contains);

/// Tamaño máximo de la bandeja: el mayor `limite` que acepta el backend. El
/// contrato no tiene paginación ni total, así que una respuesta llena puede
/// significar que hay avisos más antiguos fuera de la lista.
const limiteDeLaBandeja = 100;

/// Un aviso de la bandeja (`NotificacionResponse`, NOT-005). El texto es
/// general: el backend no manda datos clínicos. La referencia interna se
/// vuelve a autorizar al abrir el destino.
class Notificacion {
  const Notificacion({
    required this.id,
    required this.tipo,
    required this.titulo,
    required this.texto,
    required this.leida,
    required this.creadaEn,
    this.referenciaTipo,
    this.referenciaId,
  });

  factory Notificacion.fromJson(Map<String, Object?> json) => Notificacion(
    id: (json['id']! as num).toInt(),
    tipo: json['tipo']! as String,
    titulo: json['titulo']! as String,
    texto: json['texto']! as String,
    referenciaTipo: json['referenciaTipo'] as String?,
    referenciaId: (json['referenciaId'] as num?)?.toInt(),
    leida: json['leida']! as bool,
    creadaEn: DateTime.parse(json['creadaEn']! as String),
  );

  final int id;
  final String tipo;
  final String titulo;

  /// Texto general del aviso, sin datos clínicos.
  final String texto;
  final String? referenciaTipo;
  final int? referenciaId;
  final bool leida;

  /// Momento en que se creó, en UTC; se muestra en la hora del dispositivo.
  final DateTime creadaEn;
}

/// Bandeja reciente con el total de no leídas (`BandejaResponse`). El total
/// lo calcula el backend: la app no lo recalcula.
class BandejaDeNotificaciones {
  const BandejaDeNotificaciones({
    required this.notificaciones,
    required this.noLeidas,
  });

  const BandejaDeNotificaciones.vacia()
    : notificaciones = const [],
      noLeidas = 0;

  factory BandejaDeNotificaciones.fromJson(Map<String, Object?> json) =>
      BandejaDeNotificaciones(
        notificaciones: [
          for (final e in json['notificaciones']! as List<Object?>)
            Notificacion.fromJson(e! as Map<String, Object?>),
        ],
        noLeidas: (json['noLeidas']! as num).toInt(),
      );

  final List<Notificacion> notificaciones;
  final int noLeidas;
}

/// Llamadas de la bandeja (contrato `docs/api/v1/openapi.yaml`, NOT-005).
class RepositorioDeNotificaciones {
  RepositorioDeNotificaciones(this._api);

  final ApiCliente _api;

  /// Avisos de la clínica activa, del más reciente al más antiguo, con el
  /// contador de no leídas. El backend ya descarta los de más de 90 días.
  Future<BandejaDeNotificaciones> bandeja({int limite = limiteDeLaBandeja}) =>
      _api.obtener(
        '/notificaciones',
        parametros: {'limite': limite},
        convertir: (d) =>
            BandejaDeNotificaciones.fromJson(d! as Map<String, Object?>),
      );

  /// Avisos sin leer de la bandeja vigente.
  Future<int> contador() => _api.obtener(
    '/notificaciones/contador',
    convertir: (d) =>
        ((d! as Map<String, Object?>)['noLeidas']! as num).toInt(),
  );

  /// Marca un aviso como leído. Idempotente; 404 si no es de este usuario.
  Future<void> marcarLeida(int id) =>
      _api.actualizar<void>('/notificaciones/$id/leida', convertir: (_) {});

  /// Marca todos como leídos y devuelve el contador del backend.
  Future<int> marcarTodasLeidas() => _api.actualizar(
    '/notificaciones/leidas',
    convertir: (d) =>
        ((d! as Map<String, Object?>)['noLeidas']! as num).toInt(),
  );
}

final repositorioDeNotificacionesProvider =
    Provider<RepositorioDeNotificaciones>(
      (ref) => RepositorioDeNotificaciones(ref.watch(apiProvider)),
    );

/// Bandeja de la clínica activa (NOT-005). Sin un rol con bandeja no se llama
/// a la API. Otra clínica no hereda la lista (IDA-003).
final bandejaDeNotificacionesProvider =
    FutureProvider.autoDispose<BandejaDeNotificaciones>((ref) async {
      ref.watch(clinicaIdProvider);
      if (!tieneNotificaciones(ref.watch(rolesProvider))) {
        return const BandejaDeNotificaciones.vacia();
      }
      return ref.watch(repositorioDeNotificacionesProvider).bandeja();
    });

/// Avisos sin leer para la campana. Un fallo no se convierte en un número:
/// quien lo muestra enseña solo la campana.
final contadorDeNotificacionesProvider = FutureProvider.autoDispose<int>((
  ref,
) async {
  ref.watch(clinicaIdProvider);
  if (!tieneNotificaciones(ref.watch(rolesProvider))) return 0;
  return ref.watch(repositorioDeNotificacionesProvider).contador();
});

/// Texto de un fallo de la bandeja: en 404, 409 y 422 el mensaje del sobre es
/// del dominio y se muestra; el resto lleva el texto fijo de su tipo.
String textoDeNotificacion(Object error) => switch (error) {
  ErrorDeApi(
    tipo: TipoDeError.noEncontrado ||
        TipoDeError.conflicto ||
        TipoDeError.entradaInvalida,
    :final mensaje,
  ) =>
    mensaje,
  ErrorDeApi(:final tipo) => ErrorDeApi.mensajePorTipo(tipo),
  _ => ErrorDeApi.mensajePorTipo(TipoDeError.desconocido),
};
