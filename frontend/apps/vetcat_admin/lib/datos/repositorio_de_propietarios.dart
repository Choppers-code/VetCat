import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'proveedores.dart';

/// Propietarios de la clínica activa (PRO-001, PRO-002, PRO-009). Los modelos
/// son los de `vetcat_core`, los mismos que usa la app.
class RepositorioDePropietarios {
  RepositorioDePropietarios(this._api);

  final ApiCliente _api;

  /// No hay lista completa: solo búsqueda, de 3 caracteres o más. Con
  /// [incluirInactivos] trae también lo dado de baja; solo lo admite el
  /// `clinica_admin` (a los demás el backend se lo niega).
  Future<Pagina<ResultadoDeBusqueda>> buscar(
    String texto, {
    bool incluirInactivos = false,
  }) => _api.obtenerPagina(
    '/busqueda',
    parametros: {
      'q': texto,
      'page': 0,
      'size': 20,
      if (incluirInactivos) 'incluirInactivos': true,
    },
    convertir: (e) => ResultadoDeBusqueda.fromJson(e! as Map<String, Object?>),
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

  /// Baja lógica del propietario y de sus mascotas activas (PRO-004). 409
  /// si alguna mascota tiene citas futuras.
  Future<PropietarioResponse> darDeBaja(int id) =>
      _api.enviar('/propietarios/$id/baja', convertir: _propietario);

  /// Reactiva solo al propietario: sus mascotas siguen de baja.
  Future<PropietarioResponse> reactivar(int id) =>
      _api.enviar('/propietarios/$id/reactivar', convertir: _propietario);

  /// Citas pendientes o confirmadas de [mascotaIds] desde [ahora] (hora de
  /// pared) y durante un año, para avisar antes de una baja. Es solo un
  /// aviso: el backend vuelve a comprobarlo y responde 409.
  Future<List<CitaResponse>> citasFuturas(
    Set<int> mascotaIds,
    DateTime ahora,
  ) async {
    const hora = HoraDeClinica();
    final citas = await _api.obtener(
      '/citas',
      parametros: {
        'desde': hora.toJson(ahora),
        'hasta': hora.toJson(ahora.add(const Duration(days: 366))),
      },
      convertir: (datos) => [
        for (final e in datos! as List<Object?>)
          CitaResponse.fromJson(e! as Map<String, Object?>),
      ],
    );
    return [
      for (final c in citas)
        if (mascotaIds.contains(c.mascotaId) &&
            (c.estado == EstadoDeCita.pendiente ||
                c.estado == EstadoDeCita.confirmada))
          c,
    ]..sort((a, b) => a.inicio.compareTo(b.inicio));
  }

  static PropietarioResponse _propietario(Object? datos) =>
      PropietarioResponse.fromJson(datos! as Map<String, Object?>);
}

final repositorioDePropietariosProvider = Provider<RepositorioDePropietarios>(
  (ref) => RepositorioDePropietarios(ref.watch(apiProvider)),
);
