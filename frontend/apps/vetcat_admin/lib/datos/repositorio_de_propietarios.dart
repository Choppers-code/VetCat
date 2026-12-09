import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'proveedores.dart';

/// Propietarios de la clínica activa (PRO-001, PRO-002, PRO-009). Los modelos
/// son los de `vetcat_core`, los mismos que usa la app.
class RepositorioDePropietarios {
  RepositorioDePropietarios(this._api);

  final ApiCliente _api;

  /// No hay lista completa: solo búsqueda, de 3 caracteres o más.
  Future<Pagina<ResultadoDeBusqueda>> buscar(String texto) =>
      _api.obtenerPagina(
        '/busqueda',
        parametros: {'q': texto, 'page': 0, 'size': 20},
        convertir: (e) =>
            ResultadoDeBusqueda.fromJson(e! as Map<String, Object?>),
      );

  Future<PropietarioResponse> ficha(int id) =>
      _api.obtener('/propietarios/$id', convertir: _propietario);

  Future<PropietarioResponse> registrar(PropietarioRequest datos) => _api
      .enviar('/propietarios', cuerpo: datos.toJson(), convertir: _propietario);

  Future<PropietarioResponse> editar(int id, PropietarioRequest datos) =>
      _api.actualizar(
        '/propietarios/$id',
        cuerpo: datos.toJson(),
        convertir: _propietario,
      );

  static PropietarioResponse _propietario(Object? datos) =>
      PropietarioResponse.fromJson(datos! as Map<String, Object?>);
}

final repositorioDePropietariosProvider = Provider<RepositorioDePropietarios>(
  (ref) => RepositorioDePropietarios(ref.watch(apiProvider)),
);
