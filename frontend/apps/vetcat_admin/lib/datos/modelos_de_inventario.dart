// Modelos del inventario de la clínica (INV-001, INV-002) y del catálogo de
// conceptos, que aporta los nombres de los productos.

int _entero(Map<String, Object?> json, String campo) =>
    (json[campo]! as num).toInt();

String _texto(Map<String, Object?> json, String campo) =>
    json[campo]! as String;

class ConceptoDeCaja {
  const ConceptoDeCaja({
    required this.id,
    required this.nombre,
    required this.tipo,
    required this.activo,
  });

  factory ConceptoDeCaja.desdeJson(Map<String, Object?> json) => ConceptoDeCaja(
    id: _entero(json, 'id'),
    nombre: _texto(json, 'nombre'),
    tipo: _texto(json, 'tipo'),
    activo: json['activo'] as bool? ?? true,
  );

  final int id;
  final String nombre;
  final String tipo;
  final bool activo;

  bool get esProducto => tipo == 'PRODUCTO';
}

class ProductoDeInventario {
  const ProductoDeInventario({
    required this.productoId,
    required this.unidad,
    required this.stockMinimo,
    required this.tieneCaducidad,
    required this.existencia,
  });

  factory ProductoDeInventario.desdeJson(Map<String, Object?> json) =>
      ProductoDeInventario(
        productoId: _entero(json, 'productoId'),
        unidad: _texto(json, 'unidad'),
        stockMinimo: _entero(json, 'stockMinimo'),
        tieneCaducidad: json['tieneCaducidad']! as bool,
        existencia: _entero(json, 'existencia'),
      );

  final int productoId;
  final String unidad;
  final int stockMinimo;
  final bool tieneCaducidad;

  /// Stock vigente que calcula el backend: aquí no se recalcula.
  final int existencia;

  bool get stockBajo => existencia <= stockMinimo;
}

/// Movimiento inmutable del historial.
class MovimientoDeInventario {
  const MovimientoDeInventario({
    required this.id,
    required this.productoId,
    required this.tipo,
    required this.cantidad,
    required this.saldo,
    required this.autor,
    required this.ocurridoEn,
    this.entradaId,
    this.motivo,
  });

  factory MovimientoDeInventario.desdeJson(Map<String, Object?> json) =>
      MovimientoDeInventario(
        id: _entero(json, 'id'),
        productoId: _entero(json, 'productoId'),
        entradaId: (json['entradaId'] as num?)?.toInt(),
        tipo: _texto(json, 'tipo'),
        cantidad: _entero(json, 'cantidad'),
        saldo: _entero(json, 'saldo'),
        autor: _texto(json, 'autor'),
        ocurridoEn: _texto(json, 'ocurridoEn'),
        motivo: json['motivo'] as String?,
      );

  final int id;
  final int productoId;
  final int? entradaId;

  /// ENTRADA, VENTA, DEVOLUCION o AJUSTE.
  final String tipo;
  final int cantidad;

  /// Existencia después del movimiento, tal como la guardó el backend.
  final int saldo;
  final String autor;
  final String ocurridoEn;
  final String? motivo;

  String get tipoLegible => switch (tipo) {
    'ENTRADA' => 'Entrada',
    'VENTA' => 'Venta',
    'DEVOLUCION' => 'Devolución',
    'AJUSTE' => 'Ajuste',
    _ => tipo,
  };
}

/// Producto en o bajo su mínimo (INV-007).
class AlertaDeStockBajo {
  const AlertaDeStockBajo({
    required this.productoId,
    required this.existencia,
    required this.stockMinimo,
  });

  factory AlertaDeStockBajo.desdeJson(Map<String, Object?> json) =>
      AlertaDeStockBajo(
        productoId: _entero(json, 'productoId'),
        existencia: _entero(json, 'existencia'),
        stockMinimo: _entero(json, 'stockMinimo'),
      );

  final int productoId;
  final int existencia;
  final int stockMinimo;
}

/// Entrada con existencias caducada o que caduca en 30 días (INV-008).
class AlertaDeCaducidad {
  const AlertaDeCaducidad({
    required this.productoId,
    required this.entradaId,
    required this.fechaCaducidad,
    required this.restante,
    required this.diasRestantes,
  });

  factory AlertaDeCaducidad.desdeJson(Map<String, Object?> json) =>
      AlertaDeCaducidad(
        productoId: _entero(json, 'productoId'),
        entradaId: _entero(json, 'entradaId'),
        fechaCaducidad: _texto(json, 'fechaCaducidad'),
        restante: _entero(json, 'restante'),
        diasRestantes: _entero(json, 'diasRestantes'),
      );

  final int productoId;
  final int entradaId;
  final String fechaCaducidad;
  final int restante;

  /// Negativo si ya caducó; lo calcula el backend.
  final int diasRestantes;

  bool get caducada => diasRestantes < 0;

  String get estado => caducada
      ? 'Caducada hace ${-diasRestantes} día(s)'
      : diasRestantes == 0
      ? 'Caduca hoy'
      : 'Vence en $diasRestantes día(s)';
}

/// Nombre del producto, o su identificador si ya no está en el catálogo.
String nombreDeProducto(Iterable<ConceptoDeCaja> conceptos, int productoId) {
  for (final concepto in conceptos) {
    if (concepto.id == productoId) return concepto.nombre;
  }
  return 'Producto #$productoId';
}

/// Cantidad con su unidad, sin inventar una cuando el producto no se cargó.
String conUnidad(int cantidad, String unidad) =>
    unidad.isEmpty ? '$cantidad' : '$cantidad $unidad';
