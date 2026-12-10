import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/modelos_de_acceso.dart';
import 'package:vetcat_admin/datos/repositorio_de_acceso.dart';
import 'package:vetcat_admin/sesion/autenticador.dart';
import 'package:vetcat_core/vetcat_core.dart';

/// El repositorio real sin red: anota qué se le pidió y responde lo fijado.
class RepositorioDeAccesoFalso implements RepositorioDeAcceso {
  TokensDeAcceso? alIniciar;
  TokensDeAcceso? alRenovar;
  Object? errorAlIniciar;
  Object? errorAlRenovar;
  final List<(String, String)> credenciales = [];
  final List<String> renovados = [];
  final List<String> cerrados = [];

  @override
  Future<TokensDeAcceso> iniciar({
    required String correo,
    required String contrasena,
  }) async {
    credenciales.add((correo, contrasena));
    if (errorAlIniciar != null) throw errorAlIniciar!;
    return alIniciar ?? tokens();
  }

  @override
  Future<TokensDeAcceso> renovar(String refresco) async {
    renovados.add(refresco);
    if (errorAlRenovar != null) throw errorAlRenovar!;
    return alRenovar ?? tokens(acceso: 'acceso-renovado');
  }

  @override
  Future<void> cerrar(String refresco) async => cerrados.add(refresco);
}

TokensDeAcceso tokens({
  String acceso = 'acceso-1',
  String refresco = 'refresco-1',
  String? idToken = 'id-1',
}) => TokensDeAcceso(
  acceso: acceso,
  refresco: refresco,
  idToken: idToken,
  segundosDeVida: 300,
);

/// JWT de mentira con los roles de realm; la firma no se valida en la consola.
String tokenConRoles(Set<String> roles) {
  String parte(Map<String, Object?> carga) =>
      base64Url.encode(utf8.encode(jsonEncode(carga))).replaceAll('=', '');
  return '${parte({'alg': 'none'})}.${parte({
    'realm_access': {'roles': roles.toList()},
  })}.firma';
}

void main() {
  test('inicia con correo y contraseña y guarda los tokens', () async {
    final repositorio = RepositorioDeAccesoFalso()
      ..alIniciar = tokens(acceso: tokenConRoles({'super_admin'}));
    final autenticador = AutenticadorDeApi(repositorio);

    final sesion = await autenticador.iniciar(
      correo: 'plataforma@vetcat.dev',
      contrasena: 'Demo-solo-local-2026',
    );

    expect(repositorio.credenciales, [
      ('plataforma@vetcat.dev', 'Demo-solo-local-2026'),
    ]);
    expect(sesion.acceso, isNotEmpty);
    expect(sesion.idToken, 'id-1');
    expect(sesion.roles, {'super_admin'});
  });

  test(
    'un error del repositorio sube tal cual (el formulario no lo detalla)',
    () {
      final repositorio = RepositorioDeAccesoFalso()
        ..errorAlIniciar = const ErrorDeApi(
          tipo: TipoDeError.noAutenticado,
          mensaje: 'Correo o contraseña incorrectos',
        );
      final autenticador = AutenticadorDeApi(repositorio);

      expect(
        () => autenticador.iniciar(correo: 'x@vetcat.dev', contrasena: 'mala'),
        throwsA(isA<ErrorDeApi>()),
      );
    },
  );

  test('renueva con el refresco y actualiza el acceso', () async {
    final repositorio = RepositorioDeAccesoFalso();
    final sesion = await AutenticadorDeApi(repositorio)
        .iniciar(correo: 'x@vetcat.dev', contrasena: 'clave');

    expect(await sesion.renovar(), isTrue);

    expect(repositorio.renovados, ['refresco-1']);
    expect(sesion.acceso, 'acceso-renovado');
  });

  test('si el refresco ya no vale, renovar devuelve false', () async {
    final repositorio = RepositorioDeAccesoFalso()
      ..errorAlRenovar = const ErrorDeApi(
        tipo: TipoDeError.noAutenticado,
        mensaje: 'La sesión ya no es válida',
      );
    final sesion = await AutenticadorDeApi(repositorio)
        .iniciar(correo: 'x@vetcat.dev', contrasena: 'clave');

    expect(await sesion.renovar(), isFalse);
  });

  test('cerrar revoca el refresco en la API', () async {
    final repositorio = RepositorioDeAccesoFalso();
    final sesion = await AutenticadorDeApi(repositorio)
        .iniciar(correo: 'x@vetcat.dev', contrasena: 'clave');

    await sesion.cerrar();

    expect(repositorio.cerrados, ['refresco-1']);
  });
}
