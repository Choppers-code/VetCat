import 'package:flutter_test/flutter_test.dart';
import 'package:openid_client/openid_client.dart';
import 'package:vetcat_admin/sesion/autenticador.dart';
import 'package:vetcat_admin/sesion/navegador_memoria.dart';

Issuer emisorFalso() => Issuer(
  OpenIdProviderMetadata.fromJson({
    'issuer': 'http://keycloak/realms/vetcat',
    'authorization_endpoint':
        'http://keycloak/realms/vetcat/protocol/openid-connect/auth',
    'token_endpoint':
        'http://keycloak/realms/vetcat/protocol/openid-connect/token',
    'jwks_uri': 'http://keycloak/realms/vetcat/protocol/openid-connect/certs',
    'response_types_supported': ['code'],
    'subject_types_supported': ['public'],
    'id_token_signing_alg_values_supported': ['RS256'],
    'scopes_supported': ['openid', 'profile'],
    'token_endpoint_auth_methods_supported': ['none'],
  }),
);

void main() {
  test(
    'inicia con Authorization Code + PKCE S256 y el cliente vetcat-admin',
    () async {
      final navegador = NavegadorEnMemoria();
      final autenticador = AutenticadorOpenId(
        navegador,
        emisor: 'http://keycloak/realms/vetcat',
        origen: 'http://localhost:8081',
        descubrir: (_) async => emisorFalso(),
      );

      await autenticador.iniciar();

      final url = navegador.redirecciones.single;
      expect(url.queryParameters['client_id'], 'vetcat-admin');
      expect(url.queryParameters['response_type'], 'code');
      expect(url.queryParameters['code_challenge_method'], 'S256');
      expect(url.queryParameters['code_challenge'], isNotEmpty);
      expect(
        url.queryParameters['redirect_uri'],
        'http://localhost:8081/admin/callback',
      );
    },
  );

  test('solo guarda estado y verificador, nunca tokens', () async {
    final navegador = NavegadorEnMemoria();
    final autenticador = AutenticadorOpenId(
      navegador,
      emisor: 'http://keycloak/realms/vetcat',
      descubrir: (_) async => emisorFalso(),
    );

    await autenticador.iniciar();

    expect(navegador.sesion.keys.toSet(), {
      AutenticadorOpenId.claveEstado,
      AutenticadorOpenId.claveVerificador,
    });
  });

  test('sin código en la URL no hay callback que procesar', () async {
    final navegador = NavegadorEnMemoria();
    final autenticador = AutenticadorOpenId(
      navegador,
      emisor: 'http://keycloak/realms/vetcat',
      descubrir: (_) async => emisorFalso(),
    );

    expect(await autenticador.procesarCallback(), isNull);
  });
}
