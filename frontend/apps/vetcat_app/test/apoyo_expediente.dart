import 'dart:async';

import 'package:vetcat_app/features/expediente/repositorio_de_expediente.dart';
import 'package:vetcat_core/vetcat_core.dart';

/// Expediente en memoria para las pruebas.
class ExpedienteFalso implements RepositorioDeExpediente {
  List<ConsultaResumenResponse> consultas = [];
  Object? errorAlLeer;
  Object? errorAlAbrir;
  final leidos = <int>[];
  final abiertas = <int>[];

  /// Lo que devuelve la lectura de una consulta.
  ConsultaResponse? contenido;
  Object? errorAlLeerConsulta;
  Object? errorAlGuardar;
  Object? errorAlCerrar;
  final guardadas = <ConsultaVersionRequest>[];
  final cerradas = <int>[];
  int _numero = 0;

  /// Si está, el guardado no responde hasta que se complete.
  Completer<void>? esperaAlGuardar;

  @override
  Future<Pagina<ConsultaResumenResponse>> historial(
    int mascotaId, {
    int pagina = 0,
  }) async {
    leidos.add(mascotaId);
    if (errorAlLeer != null) throw errorAlLeer!;
    return Pagina(
      contenido: consultas,
      pagina: 0,
      tamano: 20,
      total: consultas.length,
    );
  }

  @override
  Future<ConsultaEscrituraResponse> abrir(int mascotaId) async {
    abiertas.add(mascotaId);
    if (errorAlAbrir != null) throw errorAlAbrir!;
    return const ConsultaEscrituraResponse(
      id: 1,
      estado: EstadoDeConsulta.abierta,
      numeroVersion: 1,
    );
  }

  @override
  Future<ConsultaResponse> consulta(int id) async {
    if (errorAlLeerConsulta != null) throw errorAlLeerConsulta!;
    final c = contenido!;
    _numero = c.version?.numero ?? 0;
    return c;
  }

  @override
  Future<ConsultaEscrituraResponse> guardar(
    int id,
    ConsultaVersionRequest cuerpo,
  ) async {
    guardadas.add(cuerpo);
    await esperaAlGuardar?.future;
    if (errorAlGuardar != null) throw errorAlGuardar!;
    _numero++;
    return ConsultaEscrituraResponse(
      id: id,
      estado: EstadoDeConsulta.abierta,
      numeroVersion: _numero,
    );
  }

  @override
  Future<ConsultaEscrituraResponse> cerrar(int id) async {
    cerradas.add(id);
    if (errorAlCerrar != null) throw errorAlCerrar!;
    return ConsultaEscrituraResponse(
      id: id,
      estado: EstadoDeConsulta.cerrada,
      numeroVersion: _numero,
    );
  }
}
