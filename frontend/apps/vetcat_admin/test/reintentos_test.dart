import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/main.dart';
import 'package:vetcat_core/vetcat_core.dart';

void main() {
  group('reintentar', () {
    test('sin conexión y 5xx vuelven a intentar con tope', () {
      expect(
        reintentar(
          0,
          const ErrorDeApi(
            tipo: TipoDeError.sinConexion,
            mensaje: 'Sin red',
          ),
        ),
        const Duration(milliseconds: 200),
      );
      expect(
        reintentar(
          1,
          const ErrorDeApi(tipo: TipoDeError.servidor, mensaje: '5xx'),
        ),
        const Duration(milliseconds: 400),
      );
      expect(
        reintentar(
          10,
          const ErrorDeApi(tipo: TipoDeError.servidor, mensaje: '5xx'),
        ),
        const Duration(milliseconds: 6400),
      );
    });

    test('403, 404, 409, 422 y 401 no se reintentan', () {
      for (final tipo in [
        TipoDeError.prohibido,
        TipoDeError.noEncontrado,
        TipoDeError.conflicto,
        TipoDeError.entradaInvalida,
        TipoDeError.noAutenticado,
      ]) {
        expect(
          reintentar(0, ErrorDeApi(tipo: tipo, mensaje: 'No cambia')),
          isNull,
        );
      }
      expect(reintentar(0, Exception('otro')), isNull);
    });

    test('un provider con 403 se llama una sola vez', () async {
      var llamadas = 0;
      final contenedor = ProviderContainer(retry: reintentar);
      addTearDown(contenedor.dispose);
      final provider = FutureProvider<int>((ref) async {
        llamadas++;
        throw const ErrorDeApi(
          tipo: TipoDeError.prohibido,
          mensaje: 'Sin permiso',
        );
      });

      await expectLater(
        contenedor.read(provider.future),
        throwsA(isA<ErrorDeApi>()),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(llamadas, 1);
    });
  });
}
