import '../citas/hora_de_clinica.dart';

/// Franja libre del portal (`GET /portal/disponibilidad`, AGE-017). El
/// cliente no elige consultorio: el backend pone en cada franja uno libre y
/// ese id se manda tal cual en la solicitud.
///
/// [inicioTexto] es la hora como la mandó el backend, con su desplazamiento:
/// la solicitud la reenvía sin tocarla. [inicio] y [fin] se leen como hora de
/// pared de la clínica (ver [HoraDeClinica]) para mostrarla y compararla.
class FranjaPortalResponse {
  const FranjaPortalResponse({
    required this.inicioTexto,
    required this.inicio,
    required this.fin,
    required this.consultorioId,
  });

  factory FranjaPortalResponse.fromJson(Map<String, Object?> json) {
    const hora = HoraDeClinica();
    final inicio = json['inicio']! as String;
    return FranjaPortalResponse(
      inicioTexto: inicio,
      inicio: hora.fromJson(inicio),
      fin: hora.fromJson(json['fin']! as String),
      consultorioId: (json['consultorioId']! as num).toInt(),
    );
  }

  final String inicioTexto;
  final DateTime inicio;
  final DateTime fin;
  final int consultorioId;
}
