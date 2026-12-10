import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/proveedores.dart';
import 'package:vetcat_admin/datos/repositorio_de_sesion.dart';
import 'package:vetcat_admin/sesion/controlador_de_sesion.dart';
import 'package:vetcat_admin/sesion/token_en_memoria.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';

/// Repositorio que, como la API real, pide el token a la sesión y responde
/// 401 si no lo hay. El falso de `apoyo.dart` no lo pide y por eso no vería
/// el fallo al entrar.
class RepositorioQuePideToken implements RepositorioDeSesion {
  late ProveedorDeToken tokens;
  final List<String?> enviados = [];

  Future<void> _autenticar(String ruta) async {
    final token = await tokens.token(ruta);
    enviados.add(token);
    if (token == null) {
      throw errorDeApi(401, 'No autenticado o sesión caducada');
    }
  }

  @override
  Future<List<ClinicaDelUsuario>> clinicas() async {
    await _autenticar('/sesion/clinicas');
    return [clinica(1), clinica(2)];
  }

  @override
  Future<SesionResponse> abrir(int clinicaId) async {
    await _autenticar('/sesion/clinicas/$clinicaId');
    return sesionDe(clinicaId);
  }
}

void main() {
  test('al entrar, la lista de clínicas va con el token', () async {
    final auth = AutenticadorFalso()
      ..alIniciar = SesionFalsa(rolesDePrueba: {'clinica_admin'});
    final repositorio = RepositorioQuePideToken();
    final contenedor = ProviderContainer(
      overrides: [
        autenticadorProvider.overrideWithValue(auth),
        repositorioDeSesionProvider.overrideWithValue(repositorio),
      ],
    );
    addTearDown(contenedor.dispose);
    repositorio.tokens = contenedor.read(tokenEnMemoriaProvider);

    await contenedor.read(sesionProvider.notifier).iniciar('demo', 'clave');
    await pumpEventQueue();

    expect(repositorio.enviados.first, 'token-identidad');
    final estado = contenedor.read(sesionProvider);
    expect(estado, isA<ConSesion>());
    expect((estado as ConSesion).clinicas, hasLength(2));
  });
}
