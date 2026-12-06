import 'hora_de_clinica.dart';

/// Franja libre de `GET /disponibilidad` (AGE-013).
///
/// [inicioTexto] es la hora tal como la mandó el backend, con su desplazamiento:
/// `POST /citas` pide un `date-time` con desplazamiento y el cliente no conoce
/// la zona de la clínica, así que devuelve el texto de la franja sin tocarlo.
class FranjaDisponible {
  const FranjaDisponible({
    required this.inicioTexto,
    required this.inicio,
    required this.fin,
  });

  factory FranjaDisponible.fromJson(Map<String, Object?> json) {
    const hora = HoraDeClinica();
    final inicio = json['inicio']! as String;
    return FranjaDisponible(
      inicioTexto: inicio,
      inicio: hora.fromJson(inicio),
      fin: hora.fromJson(json['fin']! as String),
    );
  }

  final String inicioTexto;

  /// Hora de pared de la clínica (ver [HoraDeClinica]).
  final DateTime inicio;
  final DateTime fin;
}

/// Cuerpo de `POST /citas` (AGE-001) y `POST /citas/solicitudes` (AGE-017).
class CitaRequest {
  const CitaRequest({
    required this.mascotaId,
    required this.veterinarioId,
    required this.inicio,
    required this.duracionMinutos,
    this.tipo = TipoDeCitaRequest.consultorio,
    this.consultorioId,
    this.direccion,
    this.motivo,
  });

  final int mascotaId;
  final int veterinarioId;

  /// Fecha y hora con desplazamiento, como la devolvió la franja elegida.
  final String inicio;
  final int duracionMinutos;
  final TipoDeCitaRequest tipo;
  final int? consultorioId;
  final String? direccion;
  final String? motivo;

  Map<String, Object?> toJson() => {
    'mascotaId': mascotaId,
    'veterinarioId': veterinarioId,
    'tipo': tipo.valor,
    'consultorioId': ?consultorioId,
    'direccion': ?direccion,
    'inicio': inicio,
    'duracionMinutos': duracionMinutos,
    'motivo': ?motivo,
  };
}

enum TipoDeCitaRequest {
  consultorio('CONSULTORIO'),
  domicilio('DOMICILIO');

  const TipoDeCitaRequest(this.valor);
  final String valor;
}
