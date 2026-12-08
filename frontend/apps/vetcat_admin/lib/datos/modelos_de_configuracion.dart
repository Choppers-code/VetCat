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

/// Horario semanal, excepción por fecha o cierre de un consultorio
/// (`/horarios`, CON-006).
class Horario {
  const Horario({
    required this.id,
    required this.consultorioId,
    required this.esCierre,
    required this.activo,
    this.diaSemana,
    this.fecha,
    this.horaInicio,
    this.horaFin,
  });

  factory Horario.desdeJson(Map<String, Object?> json) => Horario(
    id: json['id']! as int,
    consultorioId: json['consultorioId']! as int,
    esCierre: json['esCierre']! as bool,
    activo: json['activo']! as bool,
    diaSemana: json['diaSemana'] as int?,
    fecha: json['fecha'] as String?,
    horaInicio: json['horaInicio'] as String?,
    horaFin: json['horaFin'] as String?,
  );

  final int id;
  final int consultorioId;
  final bool esCierre;
  final bool activo;
  final int? diaSemana;
  final String? fecha;
  final String? horaInicio;
  final String? horaFin;
}

/// Cuerpo de `POST/PUT /horarios`.
class HorarioRequest {
  const HorarioRequest({
    required this.consultorioId,
    required this.esCierre,
    this.activo,
    this.diaSemana,
    this.fecha,
    this.horaInicio,
    this.horaFin,
  });

  final int consultorioId;
  final bool esCierre;
  final bool? activo;
  final int? diaSemana;
  final String? fecha;
  final String? horaInicio;
  final String? horaFin;

  Map<String, Object?> aJson() => {
    'consultorioId': consultorioId,
    'esCierre': esCierre,
    'activo': activo,
    'diaSemana': diaSemana,
    'fecha': fecha,
    'horaInicio': horaInicio,
    'horaFin': horaFin,
  };
}

/// Horario semanal de un veterinario (`/horarios-veterinario`, CON-006).
class HorarioVeterinario {
  const HorarioVeterinario({
    required this.id,
    required this.veterinarioId,
    required this.diaSemana,
    required this.horaInicio,
    required this.horaFin,
    required this.activo,
  });

  factory HorarioVeterinario.desdeJson(Map<String, Object?> json) =>
      HorarioVeterinario(
        id: json['id']! as int,
        veterinarioId: json['veterinarioId']! as int,
        diaSemana: json['diaSemana']! as int,
        horaInicio: json['horaInicio']! as String,
        horaFin: json['horaFin']! as String,
        activo: json['activo']! as bool,
      );

  final int id;
  final int veterinarioId;
  final int diaSemana;
  final String horaInicio;
  final String horaFin;
  final bool activo;
}

/// Cuerpo de `POST/PUT /horarios-veterinario`.
class HorarioVeterinarioRequest {
  const HorarioVeterinarioRequest({
    required this.veterinarioId,
    required this.diaSemana,
    required this.horaInicio,
    required this.horaFin,
    this.activo,
  });

  final int veterinarioId;
  final int diaSemana;
  final String horaInicio;
  final String horaFin;
  final bool? activo;

  Map<String, Object?> aJson() => {
    'veterinarioId': veterinarioId,
    'diaSemana': diaSemana,
    'horaInicio': horaInicio,
    'horaFin': horaFin,
    'activo': activo,
  };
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

/// Veterinario activo de la clínica (`GET /veterinarios`). `nombre` puede
/// faltar en membresías antiguas; la consola lo busca en el personal por
/// `keycloakId`.
class Veterinario {
  const Veterinario({required this.id, required this.keycloakId, this.nombre});

  factory Veterinario.desdeJson(Map<String, Object?> json) => Veterinario(
    id: json['id']! as int,
    keycloakId: json['keycloakId'] as String? ?? '',
    nombre: json['nombre'] as String?,
  );

  final int id;
  final String keycloakId;
  final String? nombre;
}

