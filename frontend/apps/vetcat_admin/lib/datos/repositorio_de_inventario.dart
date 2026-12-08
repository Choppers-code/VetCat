import 'package:vetcat_core/vetcat_core.dart';

import 'modelos_de_inventario.dart';

/// Endpoints de inventario (INV-001 a INV-009) y del catálogo de conceptos,
/// que aporta los nombres de los productos.
class RepositorioDeInventario {
  RepositorioDeInventario(this._api);

  final ApiCliente _api;

  /// Activos e inactivos: un producto desactivado en caja sigue en inventario.
  Future<List<ConceptoDeCaja>> conceptos() => _api.obtener(
    '/conceptos',
    parametros: const {'incluirInactivos': true},
    convertir: (datos) => _lista(datos, ConceptoDeCaja.desdeJson),
  );

  Future<List<ProductoDeInventario>> productos() => _api.obtener(
    '/inventario/productos',
    convertir: (datos) => _lista(datos, ProductoDeInventario.desdeJson),
  );

  Future<void> configurarProducto(
    int productoId, {
    required String unidad,
    required int stockMinimo,
    required bool tieneCaducidad,
  }) => _api.actualizar<void>(
    '/inventario/productos/$productoId',
    cuerpo: {
      'unidad': unidad,
      'stockMinimo': stockMinimo,
      'tieneCaducidad': tieneCaducidad,
    },
    convertir: (_) {},
  );

  Future<void> registrarEntrada(
    int productoId, {
    required int cantidad,
    String? fechaCaducidad,
  }) => _api.enviar<void>(
    '/inventario/productos/$productoId/entradas',
    cuerpo: {
      'cantidad': cantidad,
      if (fechaCaducidad != null && fechaCaducidad.isNotEmpty)
        'fechaCaducidad': fechaCaducidad,
    },
    convertir: (_) {},
  );

  Future<void> ajustar(
    int productoId, {
    required int cantidad,
    required String motivo,
  }) => _api.enviar<void>(
    '/inventario/productos/$productoId/ajustes',
    cuerpo: {'cantidad': cantidad, 'motivo': motivo},
    convertir: (_) {},
  );

  Future<List<MovimientoDeInventario>> movimientos(int productoId) =>
      _api.obtener(
        '/inventario/productos/$productoId/movimientos',
        convertir: (datos) => _lista(datos, MovimientoDeInventario.desdeJson),
      );

  Future<List<AlertaDeStockBajo>> stockBajo() => _api.obtener(
    '/inventario/alertas/stock-bajo',
    convertir: (datos) => _lista(datos, AlertaDeStockBajo.desdeJson),
  );

  Future<List<AlertaDeCaducidad>> caducidades() => _api.obtener(
    '/inventario/alertas/caducidades',
    convertir: (datos) => _lista(datos, AlertaDeCaducidad.desdeJson),
  );

  Future<void> retirarEntrada(int entradaId) => _api.enviar<void>(
    '/inventario/entradas/$entradaId/retiro',
    convertir: (_) {},
  );

  static List<T> _lista<T>(
    Object? datos,
    T Function(Map<String, Object?>) convertir,
  ) => [
    for (final elemento in datos! as List<Object?>)
      convertir(elemento! as Map<String, Object?>),
  ];
}
