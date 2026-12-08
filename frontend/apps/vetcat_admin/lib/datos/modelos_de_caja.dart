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

class LineaDeTicket {
  const LineaDeTicket({
    required this.nombre,
    required this.cantidad,
    required this.precioUnitario,
    required this.subtotal,
  });

  factory LineaDeTicket.desdeJson(Map<String, Object?> json) => LineaDeTicket(
    nombre: json['nombre']! as String,
    cantidad: (json['cantidad']! as num).toInt(),
    precioUnitario: Dinero.desdeJson(json['precioUnitario']),
    subtotal: Dinero.desdeJson(json['subtotal']),
  );

  final String nombre;
  final int cantidad;
  final Dinero precioUnitario;
  final Dinero subtotal;
}

class Ticket {
  const Ticket({
    required this.id,
    required this.folio,
    required this.estado,
    required this.total,
    required this.lineas,
    required this.recibido,
    required this.cambio,
    required this.propietarioId,
    required this.consultaId,
    required this.mascotaId,
  });

  factory Ticket.desdeJson(Map<String, Object?> json) => Ticket(
    id: (json['id']! as num).toInt(),
    folio: (json['folio'] as num?)?.toInt(),
    estado: json['estado']! as String,
    total: Dinero.desdeJson(json['total']),
    lineas: [
      for (final linea in (json['lineas'] as List<Object?>? ?? const []))
        LineaDeTicket.desdeJson(linea! as Map<String, Object?>),
    ],
    recibido: json['recibido'] == null
        ? null
        : Dinero.desdeJson(json['recibido']),
    cambio: json['cambio'] == null ? null : Dinero.desdeJson(json['cambio']),
    propietarioId: (json['propietarioId'] as num?)?.toInt(),
    consultaId: (json['consultaId'] as num?)?.toInt(),
    mascotaId: (json['mascotaId'] as num?)?.toInt(),
  );

  final int id;
  final int? folio;
  final String estado;
  final Dinero total;
  final List<LineaDeTicket> lineas;
  final Dinero? recibido;
  final Dinero? cambio;
  final int? propietarioId;
  final int? consultaId;
  final int? mascotaId;

  String get nombreCorto => folio == null ? 'Borrador #$id' : 'Ticket #$folio';
}

class ResumenDeTicket {
  const ResumenDeTicket({
    required this.id,
    required this.folio,
    required this.estado,
    required this.total,
    required this.creadoEn,
    required this.propietarioId,
  });

  factory ResumenDeTicket.desdeJson(Map<String, Object?> json) =>
      ResumenDeTicket(
        id: (json['id']! as num).toInt(),
        folio: (json['folio'] as num?)?.toInt(),
        estado: json['estado']! as String,
        total: Dinero.desdeJson(json['total']),
        creadoEn: json['creadoEn'] as String?,
        propietarioId: (json['propietarioId'] as num?)?.toInt(),
      );

  final int id;
  final int? folio;
  final String estado;
  final Dinero total;
  final String? creadoEn;
  final int? propietarioId;

  String get nombreCorto => folio == null ? 'Borrador #$id' : 'Ticket #$folio';
}

class ListadoDeTickets {
  const ListadoDeTickets({required this.tickets, required this.total});

  factory ListadoDeTickets.desdeJson(Map<String, Object?> json) =>
      ListadoDeTickets(
        tickets: [
          for (final ticket in (json['tickets'] as List<Object?>? ?? const []))
            ResumenDeTicket.desdeJson(ticket! as Map<String, Object?>),
        ],
        total: Dinero.desdeJson(json['total']),
      );

  final List<ResumenDeTicket> tickets;

  /// Total del periodo filtrado, sin cancelados ni borradores.
  final Dinero total;
}

/// Línea de un cargo pendiente: el nombre y el precio que se copiaron del
/// concepto al abrir el borrador.
class ConceptoPendiente {
  const ConceptoPendiente({
    required this.nombre,
    required this.cantidad,
    required this.precioUnitario,
    required this.subtotal,
  });

  factory ConceptoPendiente.desdeJson(Map<String, Object?> json) =>
      ConceptoPendiente(
        nombre: json['nombre']! as String,
        cantidad: (json['cantidad']! as num).toInt(),
        precioUnitario: Dinero.desdeJson(json['precioUnitario']),
        subtotal: Dinero.desdeJson(json['subtotal']),
      );

  final String nombre;
  final int cantidad;
  final Dinero precioUnitario;
  final Dinero subtotal;
}

/// Cargo en borrador pendiente de cobro (FAC-002 y VAC-006): lo que dejó una
/// vacuna o lo abierto a mano. No lleva datos clínicos; el importe es el del
/// backend y no se recalcula aquí.
class CargoPendiente {
  const CargoPendiente({
    required this.id,
    required this.estado,
    required this.origen,
    required this.conceptos,
    required this.importe,
    required this.mascotaId,
    required this.propietarioId,
    required this.creadoEn,
  });

  factory CargoPendiente.desdeJson(Map<String, Object?> json) => CargoPendiente(
    id: (json['id']! as num).toInt(),
    estado: json['estado']! as String,
    origen: json['origen']! as String,
    conceptos: [
      for (final concepto in (json['conceptos'] as List<Object?>? ?? const []))
        ConceptoPendiente.desdeJson(concepto! as Map<String, Object?>),
    ],
    importe: Dinero.desdeJson(json['importe']),
    mascotaId: (json['mascotaId'] as num?)?.toInt(),
    propietarioId: (json['propietarioId'] as num?)?.toInt(),
    creadoEn: json['creadoEn'] as String?,
  );

  final int id;
  final String estado;
  final String origen;
  final List<ConceptoPendiente> conceptos;
  final Dinero importe;
  final int? mascotaId;
  final int? propietarioId;
  final String? creadoEn;

  String get origenVisible => switch (origen) {
    'VACUNA' => 'Vacuna',
    'RECEPCION' => 'Recepción',
    _ => origen,
  };

  /// Conceptos anotados, con la cantidad solo cuando no es uno.
  String get conceptosResumen => conceptos.isEmpty
      ? 'Sin conceptos'
      : conceptos
            .map(
              (concepto) => concepto.cantidad == 1
                  ? concepto.nombre
                  : '${concepto.nombre} ×${concepto.cantidad}',
            )
            .join(', ');

  String get nombreCorto => 'Cargo #$id';
}

/// Filtros de los cargos pendientes: propietario y/o mascota, como los acepta
/// la API. Es un record para que el provider se refresque solo cuando cambian.
typedef FiltrosDeCargosPendientes = ({int? propietarioId, int? mascotaId});

const FiltrosDeCargosPendientes sinFiltrosDeCargos = (
  propietarioId: null,
  mascotaId: null,
);

extension ParametrosDeCargosPendientes on FiltrosDeCargosPendientes {
  Map<String, Object?> aParametros() => {
    if (propietarioId != null) 'propietarioId': propietarioId,
    if (mascotaId != null) 'mascotaId': mascotaId,
  };
}

/// Filtros de FAC-008. Es un record para que el provider se refresque solo
/// cuando cambian de verdad.
typedef FiltrosDeTickets = ({
  String? desde,
  String? hasta,
  int? folio,
  String? estado,
  int? propietarioId,
});

const FiltrosDeTickets sinFiltros = (
  desde: null,
  hasta: null,
  folio: null,
  estado: null,
  propietarioId: null,
);

extension ParametrosDeTickets on FiltrosDeTickets {
  Map<String, Object?> aParametros() => {
    if (desde != null) 'desde': desde,
    if (hasta != null) 'hasta': hasta,
    if (folio != null) 'folio': folio,
    if (estado != null) 'estado': estado,
    if (propietarioId != null) 'propietarioId': propietarioId,
  };
}

class LineaDeTicketRequest {
  const LineaDeTicketRequest({
    required this.conceptoId,
    required this.cantidad,
  });

  final int conceptoId;
  final int cantidad;

  Map<String, Object?> aJson() => {
    'conceptoId': conceptoId,
    'cantidad': cantidad,
  };
}

class TicketRequest {
  const TicketRequest({
    required this.lineas,
    this.propietarioId,
    this.consultaId,
    this.mascotaId,
  });

  final List<LineaDeTicketRequest> lineas;
  final int? propietarioId;
  final int? consultaId;
  final int? mascotaId;

  Map<String, Object?> aJson() => {
    'lineas': [for (final linea in lineas) linea.aJson()],
    'propietarioId': propietarioId,
    'consultaId': consultaId,
    'mascotaId': mascotaId,
  };
}

String nombreDeEstadoDeTicket(String estado) => switch (estado) {
  'BORRADOR' => 'Borrador',
  'PAGADO' => 'Pagado',
  'CANCELADO' => 'Cancelado',
  _ => estado,
};
