import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'error_de_api.dart';
import 'interceptor_de_sesion.dart';
import 'pagina.dart';
import 'proveedor_de_token.dart';

/// Cliente HTTP de la API. Habla el sobre `{success, message, data}`: en éxito
/// devuelve `data` convertido y en error lanza un [ErrorDeApi]. Lo usan los
/// repositorios; la interfaz nunca llama a la API directamente.
class ApiCliente {
  ApiCliente({
    required String urlBase,
    required ProveedorDeToken tokens,
    HttpClientAdapter? adaptador,
    Duration tiempoDeConexion = const Duration(seconds: 10),
    Duration tiempoDeRespuesta = const Duration(seconds: 20),
  }) : _dio = Dio(
         BaseOptions(
           baseUrl: urlBase,
           connectTimeout: tiempoDeConexion,
           receiveTimeout: tiempoDeRespuesta,
           headers: {Headers.acceptHeader: Headers.jsonContentType},
           contentType: Headers.jsonContentType,
         ),
       ) {
    if (adaptador != null) _dio.httpClientAdapter = adaptador;
    _dio.interceptors.add(InterceptorDeSesion(_dio, tokens));
  }

  /// URL base de `--dart-define=API_BASE_URL`; nunca hay una fija en el código.
  factory ApiCliente.desdeEntorno({required ProveedorDeToken tokens}) {
    const urlBase = String.fromEnvironment('API_BASE_URL');
    if (urlBase.isEmpty) {
      throw StateError(
        'Falta --dart-define=API_BASE_URL con la URL de la API.',
      );
    }
    return ApiCliente(urlBase: urlBase, tokens: tokens);
  }

  final Dio _dio;

  /// GET que devuelve el `data` de la respuesta convertido con [convertir].
  Future<T> obtener<T>(
    String ruta, {
    Map<String, Object?>? parametros,
    required T Function(Object? datos) convertir,
  }) => solicitar('GET', ruta, parametros: parametros, convertir: convertir);

  /// GET de una colección paginada (`page` y `size` van como parámetros).
  Future<Pagina<T>> obtenerPagina<T>(
    String ruta, {
    Map<String, Object?>? parametros,
    required T Function(Object? elemento) convertir,
  }) => obtener(
    ruta,
    parametros: parametros,
    convertir: (datos) => Pagina<T>.desdeJson(datos, convertir),
  );

  /// POST con cuerpo JSON.
  Future<T> enviar<T>(
    String ruta, {
    Object? cuerpo,
    required T Function(Object? datos) convertir,
  }) => solicitar('POST', ruta, cuerpo: cuerpo, convertir: convertir);

  /// PUT con cuerpo JSON.
  Future<T> actualizar<T>(
    String ruta, {
    Object? cuerpo,
    required T Function(Object? datos) convertir,
  }) => solicitar('PUT', ruta, cuerpo: cuerpo, convertir: convertir);

  /// GET de un archivo binario (por ejemplo la receta en PDF, EXP-009, o el
  /// logo de la clínica, CON-010); [acepta] dice qué tipos se piden.
  /// Devuelve los bytes tal cual llegan; en 4xx/5xx lanza [ErrorDeApi] con el
  /// mensaje del sobre, que el backend manda como JSON aunque el éxito sea
  /// binario. Usa el mismo interceptor de sesión que el resto.
  Future<Uint8List> descargar(
    String ruta, {
    Map<String, Object?>? parametros,
    String acepta = 'application/pdf',
  }) async {
    final Response<Object?> respuesta;
    try {
      respuesta = await _dio.request<Object?>(
        ruta,
        queryParameters: parametros,
        options: Options(
          method: 'GET',
          responseType: ResponseType.bytes,
          headers: {Headers.acceptHeader: acepta},
        ),
      );
    } on DioException catch (e) {
      throw _traducirError(e);
    }
    final datos = respuesta.data;
    if (datos is! List<int>) {
      throw const ErrorDeApi(
        tipo: TipoDeError.desconocido,
        mensaje: 'No se pudo leer la respuesta del servidor.',
      );
    }
    return datos is Uint8List ? datos : Uint8List.fromList(datos);
  }

  /// PUT de un archivo binario con su [tipo] MIME (por ejemplo el logo de la
  /// clínica). La respuesta es el sobre JSON de siempre.
  Future<void> subirArchivo(
    String ruta,
    Uint8List bytes, {
    required String tipo,
  }) async {
    final Response<Object?> respuesta;
    try {
      respuesta = await _dio.request<Object?>(
        ruta,
        data: bytes,
        options: Options(
          method: 'PUT',
          contentType: tipo,
          headers: {Headers.contentLengthHeader: bytes.length},
        ),
      );
    } on DioException catch (e) {
      throw _traducirError(e);
    }
    _traducirExito(respuesta, (_) {});
  }

  /// DELETE. Un 204 no trae cuerpo; si llega un sobre, se lee como siempre.
  Future<void> borrar(String ruta) async {
    final Response<Object?> respuesta;
    try {
      respuesta = await _dio.request<Object?>(
        ruta,
        options: Options(method: 'DELETE'),
      );
    } on DioException catch (e) {
      throw _traducirError(e);
    }
    final cuerpo = respuesta.data;
    if (respuesta.statusCode == 204 || cuerpo == null || cuerpo == '') return;
    _traducirExito(respuesta, (_) {});
  }

  Future<T> solicitar<T>(
    String metodo,
    String ruta, {
    Object? cuerpo,
    Map<String, Object?>? parametros,
    required T Function(Object? datos) convertir,
  }) async {
    final Response<Object?> respuesta;
    try {
      respuesta = await _dio.request<Object?>(
        ruta,
        data: cuerpo,
        queryParameters: parametros,
        options: Options(method: metodo),
      );
    } on DioException catch (e) {
      throw _traducirError(e);
    }
    return _traducirExito(respuesta, convertir);
  }

  T _traducirExito<T>(
    Response<Object?> respuesta,
    T Function(Object? datos) convertir,
  ) {
    final sobre = respuesta.data;
    if (sobre is! Map<String, Object?> || sobre['success'] != true) {
      throw _errorDeSobre(respuesta.statusCode, sobre);
    }
    try {
      return convertir(sobre['data']);
    } on TypeError {
      throw const ErrorDeApi(
        tipo: TipoDeError.desconocido,
        mensaje: 'No se pudo leer la respuesta del servidor.',
      );
    }
  }

  ErrorDeApi _traducirError(DioException e) {
    return switch (e.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.transformTimeout ||
      DioExceptionType.connectionError ||
      DioExceptionType.badCertificate => ErrorDeApi(
        tipo: TipoDeError.sinConexion,
        mensaje: ErrorDeApi.mensajePorTipo(TipoDeError.sinConexion),
      ),
      DioExceptionType.badResponse => _errorDeSobre(
        e.response?.statusCode,
        e.response?.data,
      ),
      DioExceptionType.cancel || DioExceptionType.unknown => ErrorDeApi(
        tipo: TipoDeError.desconocido,
        mensaje: ErrorDeApi.mensajePorTipo(TipoDeError.desconocido),
      ),
    };
  }

  /// Error a partir del código HTTP y, si lo hay, el mensaje del sobre.
  ErrorDeApi _errorDeSobre(int? estado, Object? cuerpo) {
    final tipo = ErrorDeApi.tipoPorEstado(estado);
    return ErrorDeApi(
      tipo: tipo,
      codigoHttp: estado,
      mensaje: _mensajeDelSobre(cuerpo) ?? ErrorDeApi.mensajePorTipo(tipo),
    );
  }

  /// El sobre llega como mapa en las respuestas JSON y como bytes cuando la
  /// petición pidió un archivo (`ResponseType.bytes`).
  String? _mensajeDelSobre(Object? cuerpo) {
    final sobre = cuerpo is List<int> ? _jsonDeBytes(cuerpo) : cuerpo;
    final mensaje = sobre is Map<String, Object?> ? sobre['message'] : null;
    return mensaje is String && mensaje.isNotEmpty ? mensaje : null;
  }

  Object? _jsonDeBytes(List<int> bytes) {
    try {
      return jsonDecode(utf8.decode(bytes));
    } on FormatException {
      return null;
    }
  }
}
