import 'dart:async';
import 'dart:typed_data';

import 'package:vetcat_app/features/expediente/compartidor_de_pdf.dart';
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

  // Versiones y receta.
  List<ConsultaVersionResumenResponse> versionesLista = [];
  Object? errorAlLeerVersiones;
  ConsultaVersionResponse? versionContenido;
  Object? errorAlLeerVersion;
  Uint8List receta = Uint8List.fromList([37, 80, 68, 70]);
  Object? errorAlReceta;
  final versionesLeidas = <int>[];
  final versionesDetalleLeidas = <({int consultaId, int numero})>[];
  int recetasPedidas = 0;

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
  Future<List<ConsultaVersionResumenResponse>> versiones(int id) async {
    versionesLeidas.add(id);
    if (errorAlLeerVersiones != null) throw errorAlLeerVersiones!;
    return versionesLista;
  }

  @override
  Future<ConsultaVersionResponse> version(int id, int numero) async {
    versionesDetalleLeidas.add((consultaId: id, numero: numero));
    if (errorAlLeerVersion != null) throw errorAlLeerVersion!;
    return versionContenido!;
  }

  @override
  Future<Uint8List> recetaPdf(int id) async {
    recetasPedidas++;
    if (errorAlReceta != null) throw errorAlReceta!;
    return receta;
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

/// Compartidor de PDF falso: apunta lo que se le entrega, sin plugin.
class CompartidorFalso implements CompartidorDePdf {
  final compartidos = <({Uint8List bytes, String nombre})>[];
  Object? errorAlCompartir;

  @override
  Future<void> compartir(Uint8List bytes, String nombre) async {
    if (errorAlCompartir != null) throw errorAlCompartir!;
    compartidos.add((bytes: bytes, nombre: nombre));
  }
}
