/// Modelos de los reportes de la clínica (REP-001 a REP-004).
library;

int _entero(Object? valor) => (valor! as num).toInt();

String _texto(Object? valor) => valor! as String;

double _decimal(Object? valor) => (valor! as num).toDouble();

List<T> _lista<T>(Object? valor, T Function(Map<String, Object?>) desde) => [
  for (final elemento in (valor as List<Object?>? ?? const []))
    desde(elemento! as Map<String, Object?>),
];

/// Rango de fechas inclusivo, en días del calendario de la clínica.
typedef RangoDeFechas = ({DateTime desde, DateTime hasta});

/// Fecha del contrato (`AAAA-MM-DD`) de un día del calendario.
String fechaDeContrato(DateTime fecha) {
  String dos(int valor) => valor.toString().padLeft(2, '0');
  return '${fecha.year.toString().padLeft(4, '0')}-'
      '${dos(fecha.month)}-${dos(fecha.day)}';
}

/// Importe con los dos decimales de `NUMERIC(12,2)`, tal como lo manda el
/// backend: la consola no suma ni recalcula nada.
String importe(num valor) => valor.toStringAsFixed(2);

/// `GET /reportes/citas`: citas por estado y por veterinario (REP-001).
class ReporteDeCitas {
  const ReporteDeCitas({
    required this.total,
    required this.porEstado,
    required this.porVeterinario,
  });

  factory ReporteDeCitas.desdeJson(Map<String, Object?> json) => ReporteDeCitas(
    total: _entero(json['total']),
    porEstado: _lista(json['porEstado'], ConteoPorEstado.desdeJson),
    porVeterinario: _lista(
      json['porVeterinario'],
      ConteoPorVeterinario.desdeJson,
    ),
  );

  final int total;
  final List<ConteoPorEstado> porEstado;
  final List<ConteoPorVeterinario> porVeterinario;
}

/// Citas de un estado y su porcentaje del total, calculado en el backend.
class ConteoPorEstado {
  const ConteoPorEstado({
    required this.estado,
    required this.citas,
    required this.porcentaje,
  });

  factory ConteoPorEstado.desdeJson(Map<String, Object?> json) =>
      ConteoPorEstado(
        estado: _texto(json['estado']),
        citas: _entero(json['citas']),
        porcentaje: _decimal(json['porcentaje']),
      );

  final String estado;
  final int citas;
  final double porcentaje;
}

/// Citas de un veterinario.
class ConteoPorVeterinario {
  const ConteoPorVeterinario({
    required this.veterinarioId,
    required this.citas,
  });

  factory ConteoPorVeterinario.desdeJson(Map<String, Object?> json) =>
      ConteoPorVeterinario(
        veterinarioId: _entero(json['veterinarioId']),
        citas: _entero(json['citas']),
      );

  final int veterinarioId;
  final int citas;
}

/// `GET /reportes/ventas`: tickets pagados y total por día (REP-002).
class ReporteDeVentas {
  const ReporteDeVentas({
    required this.tickets,
    required this.total,
    required this.porDia,
  });

  factory ReporteDeVentas.desdeJson(Map<String, Object?> json) =>
      ReporteDeVentas(
        tickets: _entero(json['tickets']),
        total: (json['total']! as num),
        porDia: _lista(json['porDia'], VentaDelDia.desdeJson),
      );

  final int tickets;
  final num total;
  final List<VentaDelDia> porDia;
}

/// Tickets pagados y total de un día.
class VentaDelDia {
  const VentaDelDia({
    required this.dia,
    required this.tickets,
    required this.total,
  });

  factory VentaDelDia.desdeJson(Map<String, Object?> json) => VentaDelDia(
    dia: _texto(json['dia']),
    tickets: _entero(json['tickets']),
    total: (json['total']! as num),
  );

  final String dia;
  final int tickets;
  final num total;
}

/// `GET /reportes/vacunas`: dosis aplicadas por vacuna (REP-003).
class ReporteDeVacunas {
  const ReporteDeVacunas({required this.porVacuna});

  factory ReporteDeVacunas.desdeJson(Map<String, Object?> json) =>
      ReporteDeVacunas(
        porVacuna: _lista(json['porVacuna'], DosisPorVacuna.desdeJson),
      );

  final List<DosisPorVacuna> porVacuna;
}

/// Dosis aplicadas de una vacuna; sin mascota, propietario ni lote.
class DosisPorVacuna {
  const DosisPorVacuna({
    required this.vacunaId,
    required this.nombre,
    required this.dosis,
  });

  factory DosisPorVacuna.desdeJson(Map<String, Object?> json) => DosisPorVacuna(
    vacunaId: _entero(json['vacunaId']),
    nombre: _texto(json['nombre']),
    dosis: _entero(json['dosis']),
  );

  final int vacunaId;
  final String nombre;
  final int dosis;
}

/// `GET /reportes/productos`: más vendidos y stock bajo (REP-004).
class ReporteDeProductos {
  const ReporteDeProductos({
    required this.masVendidos,
    required this.stockBajo,
  });

  factory ReporteDeProductos.desdeJson(Map<String, Object?> json) =>
      ReporteDeProductos(
        masVendidos: _lista(json['masVendidos'], ProductoVendido.desdeJson),
        stockBajo: _lista(json['stockBajo'], ProductoEnStockBajo.desdeJson),
      );

  final List<ProductoVendido> masVendidos;
  final List<ProductoEnStockBajo> stockBajo;
}

/// Producto y cantidad vendida en el rango.
class ProductoVendido {
  const ProductoVendido({
    required this.productoId,
    required this.nombre,
    required this.cantidadVendida,
  });

  factory ProductoVendido.desdeJson(Map<String, Object?> json) =>
      ProductoVendido(
        productoId: _entero(json['productoId']),
        nombre: _texto(json['nombre']),
        cantidadVendida: _entero(json['cantidadVendida']),
      );

  final int productoId;
  final String nombre;
  final int cantidadVendida;
}

/// Producto con existencia igual o menor a su mínimo (INV-007).
class ProductoEnStockBajo {
  const ProductoEnStockBajo({
    required this.productoId,
    required this.existencia,
    required this.stockMinimo,
  });

  factory ProductoEnStockBajo.desdeJson(Map<String, Object?> json) =>
      ProductoEnStockBajo(
        productoId: _entero(json['productoId']),
        existencia: _entero(json['existencia']),
        stockMinimo: _entero(json['stockMinimo']),
      );

  final int productoId;
  final int existencia;
  final int stockMinimo;
}
