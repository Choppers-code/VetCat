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
