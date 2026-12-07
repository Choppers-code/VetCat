import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../../sesion/controlador_de_sesion.dart';
import '../sesion/controlador_de_clinica.dart';
import 'repositorio_de_agenda.dart';

/// Cuántos días hacia adelante busca la bandeja. Una solicitud más lejana
/// aparece cuando entra en la ventana.
const diasDeLaBandeja = 60;

/// Transiciones de estado de una cita (contrato `docs/api/v1/openapi.yaml`).
/// El backend solo las permite al veterinario de la cita.
class RepositorioDeSolicitudes {
  RepositorioDeSolicitudes(this._api);

  final ApiCliente _api;

  /// Confirma una cita pendiente (AGE-004).
  Future<CitaResponse> confirmar(int id) => _transicion(id, 'confirmar');

  /// Marca como no asistida una cita confirmada que ya empezó.
  Future<CitaResponse> marcarNoAsistio(int id) => _transicion(id, 'no-asistio');

  /// Cancela la cita con motivo (AGE-007). También sirve para rechazar una
  /// que pidió el cliente. El motivo lo ve el propietario.
  Future<CitaResponse> cancelar(int id, String motivo) => _api.enviar(
    '/citas/$id/cancelar',
    cuerpo: {'motivo': motivo},
    convertir: (d) => CitaResponse.fromJson(d! as Map<String, Object?>),
  );

  Future<CitaResponse> _transicion(int id, String accion) => _api.enviar(
    '/citas/$id/$accion',
    convertir: (d) => CitaResponse.fromJson(d! as Map<String, Object?>),
  );
}

final repositorioDeSolicitudesProvider = Provider<RepositorioDeSolicitudes>(
  (ref) => RepositorioDeSolicitudes(ref.watch(apiProvider)),
);

/// Identificador del usuario que tiene la sesión abierta, o `null`.
final sujetoProvider = Provider.autoDispose<String?>(
  (ref) => switch (ref.watch(sesionProvider)) {
    ConSesion(:final tokens) => tokens.sujeto,
    _ => null,
  },
);

/// Texto de un fallo al cambiar el estado: en 409 y 422 el mensaje del sobre
/// es del dominio y explica por qué (la cita ya cambió de estado, no ha
/// empezado…); el resto lleva el texto fijo de su tipo.
String textoDeSolicitud(Object error) => switch (error) {
  ErrorDeApi(
    tipo: TipoDeError.conflicto || TipoDeError.entradaInvalida,
    :final mensaje,
  ) =>
    mensaje,
  ErrorDeApi(:final tipo) => ErrorDeApi.mensajePorTipo(tipo),
  _ => ErrorDeApi.mensajePorTipo(TipoDeError.desconocido),
};

/// Citas pendientes de confirmar desde hoy, la más próxima primero. Otra
/// clínica no hereda la lista (IDA-003).
final solicitudesPendientesProvider = FutureProvider.autoDispose
    .family<List<CitaResponse>, DateTime>((ref, desde) async {
      ref.watch(clinicaIdProvider);
      final citas = await ref.watch(repositorioDeAgendaProvider).consultar((
        desde: desde,
        hasta: desde.add(const Duration(days: diasDeLaBandeja)),
      ));
      return [
        for (final c in citas)
          if (c.estado == EstadoDeCita.pendiente) c,
      ]..sort((a, b) => a.inicio.compareTo(b.inicio));
    });
