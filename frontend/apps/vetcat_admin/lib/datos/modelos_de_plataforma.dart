int _entero(Object? valor) => (valor! as num).toInt();

List<String> _textos(Object? valor) => [
  for (final elemento in (valor as List<Object?>? ?? const []))
    elemento! as String,
];

Map<String, int> _enteros(Object? valor) {
  final mapa = valor as Map<Object?, Object?>? ?? const {};
  return {
    for (final entrada in mapa.entries)
      entrada.key! as String: (entrada.value! as num).toInt(),
  };
}

/// Un plan del catálogo de la plataforma.
class PlanDePlataforma {
  const PlanDePlataforma({
    required this.id,
    required this.nombre,
    required this.activo,
    required this.funciones,
    required this.limites,
    this.descripcion,
  });

  factory PlanDePlataforma.desdeJson(Map<String, Object?> json) =>
      PlanDePlataforma(
        id: _entero(json['id']),
        nombre: json['nombre']! as String,
        descripcion: json['descripcion'] as String?,
        activo: json['activo'] as bool? ?? true,
        funciones: _textos(json['funciones']),
        limites: _enteros(json['limites']),
      );

  final int id;
  final String nombre;
  final String? descripcion;
  final bool activo;
  final List<String> funciones;
  final Map<String, int> limites;

  String get resumenDeLimites => limites.isEmpty
      ? 'sin límite'
      : limites.entries.map((e) => '${e.key}: ${e.value}').join(', ');
}

/// Cuerpo de `POST/PUT /plataforma/planes`.
class PlanRequest {
  const PlanRequest({
    required this.nombre,
    this.descripcion,
    this.activo = true,
    this.funciones = const [],
    this.limites = const {},
  });

  final String nombre;
  final String? descripcion;
  final bool activo;
  final List<String> funciones;
  final Map<String, int> limites;

  Map<String, Object?> aJson() => {
    'nombre': nombre,
    'descripcion': descripcion,
    'activo': activo,
    'funciones': funciones,
    'limites': limites,
  };
}

/// Una clínica en la lista de la plataforma (datos administrativos, no
/// clínicos).
class ClinicaDePlataforma {
  const ClinicaDePlataforma({
    required this.id,
    required this.nombre,
    required this.estado,
    required this.usuariosActivos,
    required this.mascotasActivas,
    this.plan,
    this.vigenteHasta,
    this.creadaEn,
  });

  factory ClinicaDePlataforma.desdeJson(Map<String, Object?> json) =>
      ClinicaDePlataforma(
        id: _entero(json['id']),
        nombre: json['nombre']! as String,
        estado: json['estado']! as String,
        plan: json['plan'] as String?,
        vigenteHasta: json['vigenteHasta'] as String?,
        creadaEn: json['creadaEn'] as String?,
        usuariosActivos: _entero(json['usuariosActivos']),
        mascotasActivas: _entero(json['mascotasActivas']),
      );

  final int id;
  final String nombre;
  final String estado;
  final String? plan;
  final String? vigenteHasta;
  final String? creadaEn;
  final int usuariosActivos;
  final int mascotasActivas;

  bool get activa => estado == 'ACTIVA';
}

/// Resultado de asignar un plan.
class PlanAsignado {
  const PlanAsignado({
    required this.clinicaId,
    required this.clinicaNombre,
    required this.planId,
    required this.planNombre,
  });

  factory PlanAsignado.desdeJson(Map<String, Object?> json) => PlanAsignado(
    clinicaId: _entero(json['clinicaId']),
    clinicaNombre: json['clinicaNombre']! as String,
    planId: _entero(json['planId']),
    planNombre: json['planNombre']! as String,
  );

  final int clinicaId;
  final String clinicaNombre;
  final int planId;
  final String planNombre;
}

/// Cuerpo de `POST /plataforma/clinicas/{id}/pagos`.
class PagoPlanRequest {
  const PagoPlanRequest({
    required this.monto,
    required this.periodoDesde,
    required this.periodoHasta,
  });

  final double monto;

  /// Fechas del contrato: AAAA-MM-DD.
  final String periodoDesde;
  final String periodoHasta;

  Map<String, Object?> aJson() => {
    'monto': monto,
    'periodoDesde': periodoDesde,
    'periodoHasta': periodoHasta,
  };
}

/// Pago registrado y vigencia resultante.
class PagoPlan {
  const PagoPlan({
    required this.clinicaId,
    required this.monto,
    required this.periodoDesde,
    required this.periodoHasta,
    required this.vigenteHasta,
    required this.reactivada,
  });

  factory PagoPlan.desdeJson(Map<String, Object?> json) => PagoPlan(
    clinicaId: _entero(json['clinicaId']),
    monto: (json['monto']! as num).toDouble(),
    periodoDesde: json['periodoDesde']! as String,
    periodoHasta: json['periodoHasta']! as String,
    vigenteHasta: json['vigenteHasta']! as String,
    reactivada: json['reactivada'] as bool? ?? false,
  );

  final int clinicaId;
  final double monto;
  final String periodoDesde;
  final String periodoHasta;
  final String vigenteHasta;
  final bool reactivada;
}

/// Cuerpo de `POST /plataforma/clinicas` (CLI-001, CLI-002): la clínica y su
/// primer administrador. Los datos de contacto vacíos no se mandan.
class AltaClinicaRequest {
  const AltaClinicaRequest({
    required this.nombre,
    required this.zonaHoraria,
    required this.nombreAdministrador,
    required this.correoAdministrador,
    required this.planId,
    this.correoContacto,
    this.telefonoContacto,
  });

  final String nombre;
  final String? correoContacto;
  final String? telefonoContacto;

  /// Zona IANA, p. ej. `America/Mexico_City`.
  final String zonaHoraria;
  final String nombreAdministrador;
  final String correoAdministrador;
  final int planId;

  Map<String, Object?> aJson() => {
    'nombre': nombre,
    if (correoContacto case final correo? when correo.isNotEmpty)
      'correoContacto': correo,
    if (telefonoContacto case final telefono? when telefono.isNotEmpty)
      'telefonoContacto': telefono,
    'zonaHoraria': zonaHoraria,
    'nombreAdministrador': nombreAdministrador,
    'correoAdministrador': correoAdministrador,
    'planId': planId,
  };
}

/// Clínica recién creada (`ClinicaResponse`).
class ClinicaCreada {
  const ClinicaCreada({
    required this.id,
    required this.nombre,
    required this.estado,
  });

  factory ClinicaCreada.desdeJson(Map<String, Object?> json) => ClinicaCreada(
    id: _entero(json['id']),
    nombre: json['nombre']! as String,
    estado: json['estado'] as String? ?? '',
  );

  final int id;
  final String nombre;
  final String estado;
}
