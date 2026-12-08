import 'package:vetcat_core/vetcat_core.dart';

import 'modelos_de_configuracion.dart';

/// Configuración de la clínica activa (CON). Solo `clinica_admin`; el backend
/// lo vuelve a comprobar con el token de la clínica.
class RepositorioDeConfiguracion {
  RepositorioDeConfiguracion(this._api);

  final ApiCliente _api;

  Future<DatosDeClinica> datos() => _api.obtener(
    '/clinica/datos',
    convertir: (datos) =>
        DatosDeClinica.desdeJson(datos! as Map<String, Object?>),
  );

  Future<DatosDeClinica> guardarDatos(DatosDeClinicaRequest datos) =>
      _api.actualizar(
        '/clinica/datos',
        cuerpo: datos.aJson(),
        convertir: (respuesta) =>
            DatosDeClinica.desdeJson(respuesta! as Map<String, Object?>),
      );

  /// Logo vigente, o `null` si la clínica no tiene (el backend responde 404).
  Future<LogoDeClinica?> logo() async {
    try {
      final bytes = await _api.descargar('/clinica/logo');
      return LogoDeClinica(bytes: bytes, tipo: tipoDeImagen(bytes));
    } on ErrorDeApi catch (error) {
      if (error.tipo == TipoDeError.noEncontrado) return null;
      rethrow;
    }
  }

  Future<void> subirLogo(List<int> bytes, String tipo) =>
      _api.enviarBytes('/clinica/logo', bytes: bytes, tipo: tipo);

  Future<void> quitarLogo() => _api.borrar('/clinica/logo');

  Future<List<Consultorio>> consultorios() => _api.obtener(
    '/consultorios',
    convertir: (datos) => _lista(datos, Consultorio.desdeJson),
  );

  Future<Consultorio> crearConsultorio(String nombre) => _api.enviar(
    '/consultorios',
    cuerpo: {'nombre': nombre},
    convertir: (datos) =>
        Consultorio.desdeJson(datos! as Map<String, Object?>),
  );

  Future<Consultorio> editarConsultorio(
    int id,
    String nombre,
    bool activo,
  ) => _api.actualizar(
    '/consultorios/$id',
    cuerpo: {'nombre': nombre, 'activo': activo},
    convertir: (datos) =>
        Consultorio.desdeJson(datos! as Map<String, Object?>),
  );

  Future<List<CitaAfectada>> citasAfectadasDeConsultorio(int consultorioId) =>
      _api.obtener(
        '/consultorios/$consultorioId/citas-afectadas',
        convertir: (datos) => _lista(datos, CitaAfectada.desdeJson),
      );

  Future<List<CitaAfectada>> citasAfectadasDeVeterinario(int veterinarioId) =>
      _api.obtener(
        '/veterinarios/$veterinarioId/citas-afectadas',
        convertir: (datos) => _lista(datos, CitaAfectada.desdeJson),
      );

  Future<List<Horario>> horarios() => _api.obtener(
    '/horarios',
    convertir: (datos) => _lista(datos, Horario.desdeJson),
  );

  Future<Horario> crearHorario(HorarioRequest horario) => _api.enviar(
    '/horarios',
    cuerpo: horario.aJson(),
    convertir: (datos) => Horario.desdeJson(datos! as Map<String, Object?>),
  );

  Future<Horario> editarHorario(int id, HorarioRequest horario) =>
      _api.actualizar(
        '/horarios/$id',
        cuerpo: horario.aJson(),
        convertir: (datos) =>
            Horario.desdeJson(datos! as Map<String, Object?>),
      );

  /// Horarios semanales de veterinarios; `veterinarioId` filtra por persona.
  Future<List<HorarioVeterinario>> horariosVeterinario({int? veterinarioId}) =>
      _api.obtener(
        '/horarios-veterinario',
        parametros: {'veterinarioId': ?veterinarioId},
        convertir: (datos) => _lista(datos, HorarioVeterinario.desdeJson),
      );

  Future<HorarioVeterinario> crearHorarioVeterinario(
    HorarioVeterinarioRequest horario,
  ) => _api.enviar(
    '/horarios-veterinario',
    cuerpo: horario.aJson(),
    convertir: (datos) =>
        HorarioVeterinario.desdeJson(datos! as Map<String, Object?>),
  );

  Future<HorarioVeterinario> editarHorarioVeterinario(
    int id,
    HorarioVeterinarioRequest horario,
  ) => _api.actualizar(
    '/horarios-veterinario/$id',
    cuerpo: horario.aJson(),
    convertir: (datos) =>
        HorarioVeterinario.desdeJson(datos! as Map<String, Object?>),
  );

  Future<List<Veterinario>> veterinarios() => _api.obtener(
    '/veterinarios',
    convertir: (datos) => _lista(datos, Veterinario.desdeJson),
  );

  Future<List<Bloqueo>> bloqueos(DateTime desde, DateTime hasta) =>
      _api.obtener(
        '/bloqueos',
        parametros: {
          'desde': isoConDesplazamiento(desde),
          'hasta': isoConDesplazamiento(hasta),
        },
        convertir: (datos) => _lista(datos, Bloqueo.desdeJson),
      );

  Future<Bloqueo> crearBloqueo(BloqueoRequest bloqueo) => _api.enviar(
    '/bloqueos',
    cuerpo: bloqueo.aJson(),
    convertir: (datos) => Bloqueo.desdeJson(datos! as Map<String, Object?>),
  );

  Future<Bloqueo> eliminarBloqueo(int id) => _api.solicitar(
    'DELETE',
    '/bloqueos/$id',
    convertir: (datos) => Bloqueo.desdeJson(datos! as Map<String, Object?>),
  );

  /// Citas de la agenda en un rango de fechas (AAAA-MM-DD), con los nombres
  /// que CON-008 pide mostrar antes de confirmar un bloqueo.
  Future<List<CitaDeAgenda>> citasDeAgenda({
    required String desde,
    required String hasta,
    int? veterinarioId,
    int? consultorioId,
  }) => _api.obtener(
    '/citas',
    parametros: {
      'desde': desde,
      'hasta': hasta,
      'veterinarioId': ?veterinarioId,
      'consultorioId': ?consultorioId,
    },
    convertir: (datos) => _lista(datos, CitaDeAgenda.desdeJson),
  );

  static List<T> _lista<T>(
    Object? datos,
    T Function(Map<String, Object?> json) convertir,
  ) => [
    for (final elemento in datos! as List)
      convertir(elemento as Map<String, Object?>),
  ];
}

/// Fecha local con su desplazamiento, como la espera la API en `/bloqueos`
/// (OffsetDateTime). Se asume que quien usa la consola está en la zona de su
/// clínica, igual que `InstanteEnHoraLocal` en la app móvil.
String isoConDesplazamiento(DateTime fecha) {
  final d = fecha.toLocal();
  final offset = d.timeZoneOffset;
  final signo = offset.isNegative ? '-' : '+';
  final abs = offset.abs();
  String dos(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${dos(d.month)}-${dos(d.day)}'
      'T${dos(d.hour)}:${dos(d.minute)}:${dos(d.second)}$signo'
      '${dos(abs.inHours)}:${dos(abs.inMinutes % 60)}';
}

/// Tipo de la imagen por su firma: PNG o JPG (CON-010).
String tipoDeImagen(List<int> bytes) =>
    bytes.length > 3 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47
    ? 'image/png'
    : 'image/jpeg';
