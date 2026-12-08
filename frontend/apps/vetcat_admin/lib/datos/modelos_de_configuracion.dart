/// Datos generales de la clínica activa (`GET/PUT /clinica/datos`, CON-001).
/// La zona horaria solo se lee: la fija la plataforma (CLI-003).
class DatosDeClinica {
  const DatosDeClinica({
    required this.nombre,
    required this.zonaHoraria,
    this.direccion,
    this.telefono,
    this.correo,
    this.horarioAtencion,
  });

  factory DatosDeClinica.desdeJson(Map<String, Object?> json) => DatosDeClinica(
    nombre: json['nombre']! as String,
    direccion: json['direccion'] as String?,
    telefono: json['telefono'] as String?,
    correo: json['correo'] as String?,
    horarioAtencion: json['horarioAtencion'] as String?,
    zonaHoraria: json['zonaHoraria']! as String,
  );

  final String nombre;
  final String? direccion;
  final String? telefono;
  final String? correo;
  final String? horarioAtencion;
  final String zonaHoraria;
}

/// Cuerpo de `PUT /clinica/datos`. Un opcional vacío viaja como `null`, que
/// para el backend significa «sin dato».
class DatosDeClinicaRequest {
  const DatosDeClinicaRequest({
    required this.nombre,
    this.direccion,
    this.telefono,
    this.correo,
    this.horarioAtencion,
  });

  final String nombre;
  final String? direccion;
  final String? telefono;
  final String? correo;
  final String? horarioAtencion;

  Map<String, Object?> aJson() => {
    'nombre': nombre,
    'direccion': direccion,
    'telefono': telefono,
    'correo': correo,
    'horarioAtencion': horarioAtencion,
  };
}

/// Logo vigente de la clínica (`GET /clinica/logo`, CON-010).
class LogoDeClinica {
  const LogoDeClinica({required this.bytes, required this.tipo});

  final List<int> bytes;
  final String tipo;
}
/// Consultorio de la clínica (`/consultorios`, CON-005).
class Consultorio {
  const Consultorio({
    required this.id,
    required this.nombre,
    required this.activo,
  });

  factory Consultorio.desdeJson(Map<String, Object?> json) => Consultorio(
    id: json['id']! as int,
    nombre: json['nombre']! as String,
    activo: json['activo']! as bool,
  );

  final int id;
  final String nombre;
  final bool activo;
}

/// Cita futura afectada por desactivar un consultorio o cambiar un horario
/// (`/consultorios/{id}/citas-afectadas`).
class CitaAfectada {
  const CitaAfectada({
    required this.id,
    required this.mascotaId,
    required this.inicio,
    required this.fin,
    required this.estado,
  });

  factory CitaAfectada.desdeJson(Map<String, Object?> json) => CitaAfectada(
    id: json['id']! as int,
    mascotaId: json['mascotaId']! as int,
    inicio: json['inicio']! as String,
    fin: json['fin']! as String,
    estado: json['estado']! as String,
  );

  final int id;
  final int mascotaId;
  final String inicio;
  final String fin;
  final String estado;
}
