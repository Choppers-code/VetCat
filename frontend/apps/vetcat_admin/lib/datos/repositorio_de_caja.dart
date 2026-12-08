import 'package:vetcat_core/vetcat_core.dart';

import 'modelos_de_caja.dart';

/// Llamadas de la caja a la API. La interfaz nunca llama a la API
/// directamente.
class RepositorioDeCaja {
  RepositorioDeCaja(this._api);

  final ApiCliente _api;

  Future<List<Concepto>> conceptos({bool incluirInactivos = false}) =>
      _api.obtener(
        '/conceptos',
        parametros: {'incluirInactivos': incluirInactivos},
        convertir: (datos) => [
          for (final concepto in datos! as List<Object?>)
            Concepto.desdeJson(concepto! as Map<String, Object?>),
        ],
      );

  Future<Concepto> crearConcepto(ConceptoRequest concepto) => _api.enviar(
    '/conceptos',
    cuerpo: concepto.aJson(),
    convertir: (datos) => Concepto.desdeJson(datos! as Map<String, Object?>),
  );

  Future<Concepto> editarConcepto(int id, ConceptoRequest concepto) =>
      _api.actualizar(
        '/conceptos/$id',
        cuerpo: concepto.aJson(),
        convertir: (datos) =>
            Concepto.desdeJson(datos! as Map<String, Object?>),
      );
}
