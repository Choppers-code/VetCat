/// Dinero exacto de la caja (FAC). Los importes llegan como
/// `NUMERIC(12,2)` y se guardan en centavos: nunca se suman `double`.
class Dinero implements Comparable<Dinero> {
  const Dinero.centavos(this.centavos);

  factory Dinero.desdeJson(Object? valor) {
    if (valor is int) return Dinero.centavos(valor * 100);
    if (valor is num) return Dinero.centavos((valor * 100).round());
    return const Dinero.centavos(0);
  }

  /// Lee `1234.5` o `1234,50` escrito por una persona; lanza
  /// [FormatException] si no es un importe con dos decimales como máximo.
  factory Dinero.desdeTexto(String texto) {
    final limpio = texto.trim().replaceAll(',', '.');
    final partes = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(limpio);
    if (partes == null) throw const FormatException('Importe no válido');
    final enteros = int.parse(partes.group(1)!);
    final decimales = (partes.group(2) ?? '').padRight(2, '0');
    return Dinero.centavos(enteros * 100 + int.parse(decimales));
  }

  /// Como [Dinero.desdeTexto], pero devuelve `null` si no se puede leer.
  static Dinero? intentar(String texto) {
    try {
      return Dinero.desdeTexto(texto);
    } on FormatException {
      return null;
    }
  }

  final int centavos;

  bool get negativo => centavos < 0;
  bool get esCero => centavos == 0;

  Dinero operator +(Dinero otro) => Dinero.centavos(centavos + otro.centavos);
  Dinero operator -(Dinero otro) => Dinero.centavos(centavos - otro.centavos);
  Dinero por(int cantidad) => Dinero.centavos(centavos * cantidad);

  @override
  int compareTo(Dinero other) => centavos.compareTo(other.centavos);

  /// Valor decimal sin separador de miles, para la API (`1234.50`).
  String get texto {
    final abs = centavos.abs();
    final signo = centavos < 0 ? '-' : '';
    return '$signo${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
  }

  num get numero => num.parse(texto);

  /// `$1,234.50`, con signo si es negativo.
  String get formato {
    final abs = centavos.abs();
    final enteros = (abs ~/ 100).toString();
    final miles = StringBuffer();
    for (var i = 0; i < enteros.length; i++) {
      if (i > 0 && (enteros.length - i) % 3 == 0) miles.write(',');
      miles.write(enteros[i]);
    }
    final signo = centavos < 0 ? '-' : '';
    return '$signo\$$miles.${(abs % 100).toString().padLeft(2, '0')}';
  }

  @override
  bool operator ==(Object other) =>
      other is Dinero && other.centavos == centavos;

  @override
  int get hashCode => centavos.hashCode;

  @override
  String toString() => formato;
}

/// Fecha y hora del contrato (ISO 8601) como `DD/MM/AAAA HH:MM`.
String fechaYHora(String? iso) {
  final fecha = iso == null ? null : DateTime.tryParse(iso)?.toLocal();
  if (fecha == null) return '—';
  String dos(int valor) => valor.toString().padLeft(2, '0');
  return '${dos(fecha.day)}/${dos(fecha.month)}/${fecha.year} '
      '${dos(fecha.hour)}:${dos(fecha.minute)}';
}

class Concepto {
  const Concepto({
    required this.id,
    required this.nombre,
    required this.tipo,
    required this.precio,
    required this.activo,
  });

  factory Concepto.desdeJson(Map<String, Object?> json) => Concepto(
    id: (json['id']! as num).toInt(),
    nombre: json['nombre']! as String,
    tipo: json['tipo']! as String,
    precio: Dinero.desdeJson(json['precio']),
    activo: json['activo'] as bool? ?? true,
  );

  final int id;
  final String nombre;
  final String tipo;
  final Dinero precio;
  final bool activo;

  String get tipoVisible => tipo == 'PRODUCTO' ? 'Producto' : 'Servicio';
}

class ConceptoRequest {
  const ConceptoRequest({
    required this.nombre,
    required this.tipo,
    required this.precio,
    required this.activo,
  });

  final String nombre;
  final String tipo;
  final Dinero precio;
  final bool activo;

  Map<String, Object?> aJson() => {
    'nombre': nombre,
    'tipo': tipo,
    'precio': precio.numero,
    'activo': activo,
  };
}

class TurnoDeCaja {
  const TurnoDeCaja({
    required this.id,
    required this.abiertoEn,
    required this.fondo,
    required this.cerradoEn,
    required this.contado,
    required this.esperado,
    required this.diferencia,
  });

  factory TurnoDeCaja.desdeJson(Map<String, Object?> json) => TurnoDeCaja(
    id: (json['id']! as num).toInt(),
    abiertoEn: json['abiertoEn'] as String?,
    fondo: Dinero.desdeJson(json['fondo']),
    cerradoEn: json['cerradoEn'] as String?,
    contado: json['contado'] == null ? null : Dinero.desdeJson(json['contado']),
    esperado: json['esperado'] == null
        ? null
        : Dinero.desdeJson(json['esperado']),
    diferencia: json['diferencia'] == null
        ? null
        : Dinero.desdeJson(json['diferencia']),
  );

  final int id;
  final String? abiertoEn;
  final Dinero fondo;
  final String? cerradoEn;
  final Dinero? contado;
  final Dinero? esperado;
  final Dinero? diferencia;

  bool get abierto => cerradoEn == null;
}
