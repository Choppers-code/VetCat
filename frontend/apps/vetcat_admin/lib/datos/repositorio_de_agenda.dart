import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'proveedores.dart';

/// Rango de la agenda en hora de la clínica: [desde] inclusivo, [hasta]
/// exclusivo. Mismo contrato que la agenda de la app.
typedef RangoDeAgenda = ({DateTime desde, DateTime hasta});

/// Citas de la agenda (AGE-012), con el modelo de `vetcat_core`.
class RepositorioDeAgenda {
  RepositorioDeAgenda(this._api);

  final ApiCliente _api;

  static const _hora = HoraDeClinica();

  /// Las fechas van en hora de pared de la clínica, que es como el backend
  /// las interpreta. Los filtros vacíos no se mandan.
  Future<List<CitaResponse>> consultar(
    RangoDeAgenda rango, {
    int? veterinarioId,
    int? consultorioId,
  }) => _api.obtener(
    '/citas',
    parametros: {
      'desde': _hora.toJson(rango.desde),
      'hasta': _hora.toJson(rango.hasta),
      'veterinarioId': ?veterinarioId,
      'consultorioId': ?consultorioId,
    },
    convertir: (datos) => [
      for (final e in datos! as List<Object?>)
        CitaResponse.fromJson(e! as Map<String, Object?>),
    ],
  );

  /// Franjas libres de un día (AGE-013). [fecha] es `AAAA-MM-DD`.
  Future<List<FranjaDisponible>> franjas({
    required String fecha,
    required int veterinarioId,
    required int consultorioId,
    required int duracionMinutos,
  }) => _api.obtener(
    '/disponibilidad',
    parametros: {
      'fecha': fecha,
      'veterinarioId': veterinarioId,
      'consultorioId': consultorioId,
      'duracionMinutos': duracionMinutos,
    },
    convertir: (datos) => [
      for (final e in datos! as List<Object?>)
        FranjaDisponible.fromJson(e! as Map<String, Object?>),
    ],
  );

  /// Mascotas activas de propietarios activos que coinciden con [texto]
  /// (`GET /busqueda`, 3 letras o más), con el nombre del propietario.
  Future<List<MascotaParaCita>> buscarMascotas(String texto) async {
    final pagina = await _api.obtenerPagina(
      '/busqueda',
      parametros: {'q': texto, 'page': 0, 'size': 20},
      convertir: (e) =>
          ResultadoDeBusqueda.fromJson(e! as Map<String, Object?>),
    );
    return [
      for (final r in pagina.contenido)
        if (r.mascota case final mascota?
            when mascota.activo && r.propietario.activo)
          (mascota: mascota, propietario: r.propietario.nombre),
    ];
  }

  /// Crea la cita (AGE-001). 409 si otra persona tomó la franja.
  Future<CitaResponse> crear(CitaRequest datos) =>
      _api.enviar('/citas', cuerpo: datos.toJson(), convertir: _cita);

  /// Reprograma (AGE-006): la original se cancela y nace una nueva
  /// `PENDIENTE`, con las mismas validaciones que [crear].
  Future<CitaResponse> reprogramar(int id, CitaRequest datos) => _api.enviar(
    '/citas/$id/reprogramar',
    cuerpo: datos.toJson(),
    convertir: _cita,
  );

  /// Cancela la cita (AGE-007) con un motivo obligatorio. 409 si su estado
  /// ya no lo permite.
  Future<CitaResponse> cancelar(int id, String motivo) => _api.enviar(
    '/citas/$id/cancelar',
    cuerpo: {'motivo': motivo},
    convertir: _cita,
  );

  static CitaResponse _cita(Object? datos) =>
      CitaResponse.fromJson(datos! as Map<String, Object?>);
}

/// Mascota elegible para una cita y el nombre de su propietario.
typedef MascotaParaCita = ({MascotaResponse mascota, String propietario});

final repositorioDeAgendaProvider = Provider<RepositorioDeAgenda>(
  (ref) => RepositorioDeAgenda(ref.watch(apiProvider)),
);
