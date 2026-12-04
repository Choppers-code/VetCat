import 'package:vetcat_app/features/expediente/repositorio_de_expediente.dart';
import 'package:vetcat_core/vetcat_core.dart';

/// Expediente en memoria para las pruebas.
class ExpedienteFalso implements RepositorioDeExpediente {
  List<ConsultaResumenResponse> consultas = [];
  Object? errorAlLeer;
  Object? errorAlAbrir;
  final leidos = <int>[];
  final abiertas = <int>[];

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
}
