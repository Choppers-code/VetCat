import 'dart:convert';
import 'dart:math';

import 'package:openid_client/openid_client.dart';

import 'credencial.dart';
import 'navegador.dart';

/// Inicio de sesión de la consola. Ningún widget conoce la librería OIDC.
abstract interface class Autenticador {
  /// Arranca el flujo. En web redirige y la página se va; `null` si no hubo
  /// redirección.
  Future<SesionOidc?> iniciar();

  /// Recoge el código del callback si la URL lo trae. `null` si no hay nada
  /// que recoger.
  Future<SesionOidc?> procesarCallback();
}

/// Authorization Code + PKCE contra el cliente público `vetcat-admin`
/// (ADR-0004), con `openid_client`, la única librería del stack que funciona
/// en Flutter Web.
///
/// La configuración llega por `--dart-define`: nada de la máquina de quien
/// desarrolla queda escrito en el código.
class AutenticadorOpenId implements Autenticador {
  AutenticadorOpenId(
    this._navegador, {
    String? emisor,
    String? origen,
    Future<Issuer> Function(Uri)? descubrir,
  }) : _emisor = emisor ?? const String.fromEnvironment('KEYCLOAK_EMISOR'),
       _origen =
           origen ??
           const String.fromEnvironment(
             'CONSOLA_ORIGEN',
             defaultValue: 'http://localhost:8081',
           ),
       _descubrir = descubrir ?? Issuer.discover;

  static const cliente = 'vetcat-admin';
  static const alcances = ['openid', 'profile'];

  /// Solo el estado y el verificador: son efímeros y no son credenciales.
  static const claveEstado = 'vetcat.oidc.estado';
  static const claveVerificador = 'vetcat.oidc.verificador';

  final Navegador _navegador;
  final String _emisor;
  final String _origen;
  final Future<Issuer> Function(Uri) _descubrir;

  Uri get redireccion => Uri.parse('$_origen/admin/callback');

  Future<Client> _cliente() async {
    if (_emisor.isEmpty) {
      throw StateError('Falta --dart-define=KEYCLOAK_EMISOR');
    }
    return Client(await _descubrir(Uri.parse(_emisor)), cliente);
  }

  @override
  Future<SesionOidc?> iniciar() async {
    final cliente = await _cliente();
    final verificador = _verificador();
    final flujo = Flow.authorizationCodeWithPKCE(
      cliente,
      scopes: alcances,
      codeVerifier: verificador,
    )..redirectUri = redireccion;
    _navegador
      ..guardarEnSesion(claveEstado, flujo.state)
      ..guardarEnSesion(claveVerificador, verificador)
      ..redirigir(flujo.authenticationUri);
    return null;
  }

  @override
  Future<SesionOidc?> procesarCallback() async {
    final parametros = _navegador.ubicacion.queryParameters;
    if (!parametros.containsKey('code') && !parametros.containsKey('error')) {
      return null;
    }
    // El código es de un solo uso: no se deja en la barra del navegador.
    _navegador.reemplazarUrl(Uri.parse('$_origen/admin/'));
    final estado = _navegador.leerDeSesion(claveEstado);
    final verificador = _navegador.leerDeSesion(claveVerificador);
    _limpiar();
    // Cancelar en Keycloak no es un fallo: se vuelve al acceso.
    if (parametros['error'] != null) return null;
    if (estado == null ||
        verificador == null ||
        parametros['state'] != estado) {
      throw StateError(
        'La respuesta de Keycloak no corresponde a esta sesión.',
      );
    }
    final cliente = await _cliente();
    final flujo = Flow.authorizationCodeWithPKCE(
      cliente,
      scopes: alcances,
      state: estado,
      codeVerifier: verificador,
    )..redirectUri = redireccion;
    final credencial = await flujo.callback(parametros);
    return CredencialOpenId.crear(
      credencial,
      _navegador,
      Uri.parse('$_origen/admin/'),
    );
  }

  void _limpiar() {
    _navegador
      ..borrarDeSesion(claveEstado)
      ..borrarDeSesion(claveVerificador);
  }

  static String _verificador() {
    final azar = Random.secure();
    final bytes = List<int>.generate(32, (_) => azar.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }
}

/// La credencial de `openid_client`, escondida tras la interfaz de sesión.
class CredencialOpenId extends SesionOidc {
  CredencialOpenId._(
    this._credencial,
    this._navegador,
    this._redireccion,
    this._tokens,
  );

  static Future<CredencialOpenId> crear(
    Credential credencial,
    Navegador navegador,
    Uri redireccion,
  ) async {
    final tokens = await credencial.getTokenResponse();
    return CredencialOpenId._(credencial, navegador, redireccion, tokens);
  }

  final Credential _credencial;
  final Navegador _navegador;
  final Uri _redireccion;
  TokenResponse _tokens;

  @override
  String get acceso => _tokens.accessToken ?? '';

  @override
  String? get idToken {
    try {
      return _credencial.idToken.toCompactSerialization();
    } on Object {
      return null;
    }
  }

  @override
  DateTime get vence => _tokens.expiresAt ?? DateTime.now();

  @override
  Set<String> get roles => rolesDelToken(acceso);

  @override
  Future<bool> renovar() async {
    try {
      _tokens = await _credencial.getTokenResponse(true);
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> cerrar() async {
    try {
      final url = _credencial.generateLogoutUrl(redirectUri: _redireccion);
      if (url != null) _navegador.redirigir(url);
    } on Object {
      // La sesión local ya se borró; la de Keycloak vence sola.
    }
  }
}
