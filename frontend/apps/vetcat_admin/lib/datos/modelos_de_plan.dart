/// Plan de la clínica activa (`GET /clinica/plan`), con vigencia y uso.
class PlanDeClinica {
  const PlanDeClinica({
    required this.nombre,
    required this.funciones,
    required this.vigencia,
    required this.limites,
  });

  factory PlanDeClinica.desdeJson(Map<String, Object?> json) => PlanDeClinica(
    nombre: json['nombre']! as String,
    funciones: [
      for (final funcion in (json['funciones'] as List<Object?>? ?? const []))
        funcion! as String,
    ],
    vigencia: VigenciaDePlan.desdeJson(
      json['vigencia']! as Map<String, Object?>,
    ),
    limites: [
      for (final limite in (json['limites'] as List<Object?>? ?? const []))
        UsoDeLimite.desdeJson(limite! as Map<String, Object?>),
    ],
  );

  final String nombre;
  final List<String> funciones;
  final VigenciaDePlan vigencia;
  final List<UsoDeLimite> limites;
}

class VigenciaDePlan {
  const VigenciaDePlan({
    required this.diasRestantes,
    required this.enGracia,
    required this.vencida,
    this.hasta,
  });

  factory VigenciaDePlan.desdeJson(Map<String, Object?> json) => VigenciaDePlan(
    hasta: json['hasta'] as String?,
    diasRestantes: (json['diasRestantes'] as num?)?.toInt() ?? 0,
    enGracia: json['enGracia'] as bool? ?? false,
    vencida: json['vencida'] as bool? ?? false,
  );

  final String? hasta;
  final int diasRestantes;
  final bool enGracia;
  final bool vencida;
}

class UsoDeLimite {
  const UsoDeLimite({
    required this.recurso,
    required this.maximo,
    required this.uso,
  });

  factory UsoDeLimite.desdeJson(Map<String, Object?> json) => UsoDeLimite(
    recurso: json['recurso']! as String,
    maximo: (json['maximo'] as num?)?.toInt() ?? 0,
    uso: (json['uso'] as num?)?.toInt() ?? 0,
  );

  final String recurso;
  final int maximo;
  final int uso;

  /// `null` si el plan no pone tope a este recurso.
  double? get avance {
    if (maximo <= 0) return null;
    return (uso / maximo).clamp(0.0, 1.0);
  }
}
