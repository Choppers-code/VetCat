import 'package:vetcat_core/vetcat_core.dart';

/// Veterinario que el cliente puede elegir al pedir cita (AGE-017). Solo id y
/// nombre: el portal no expone más del personal. El nombre puede faltar si la
/// cuenta aún no lo tiene; entonces se muestra «Veterinario» y su id.
class VeterinarioDelPortal {
  const VeterinarioDelPortal({required this.id, required this.nombre});

  factory VeterinarioDelPortal.fromJson(Map<String, Object?> json) =>
      VeterinarioDelPortal(
        id: (json['id']! as num).toInt(),
        nombre: json['nombre'] as String?,
      );

  final int id;
  final String? nombre;

  String get etiqueta {
    final n = nombre?.trim();
    return n == null || n.isEmpty ? 'Veterinario $id' : n;
  }
}

/// Horario libre del portal (AGE-017). El cliente no elige consultorio: cada
/// franja trae el primero libre y la solicitud lo devuelve sin cambiarlo.
class FranjaDelPortal {
  const FranjaDelPortal({
    required this.inicioTexto,
    required this.inicio,
    required this.fin,
    required this.consultorioId,
  });

  factory FranjaDelPortal.fromJson(Map<String, Object?> json) {
    const hora = HoraDeClinica();
    final inicio = json['inicio']! as String;
    return FranjaDelPortal(
      inicioTexto: inicio,
      inicio: hora.fromJson(inicio),
      fin: hora.fromJson(json['fin']! as String),
      consultorioId: (json['consultorioId']! as num).toInt(),
    );
  }

  /// Tal como llegó, con su desplazamiento: se manda igual al pedir la cita.
  final String inicioTexto;

  /// Hora de pared de la clínica (ver [HoraDeClinica]).
  final DateTime inicio;
  final DateTime fin;
  final int consultorioId;
}
