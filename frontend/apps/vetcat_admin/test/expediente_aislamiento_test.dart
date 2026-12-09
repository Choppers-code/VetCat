import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/modelos_de_configuracion.dart';
import 'package:vetcat_admin/datos/proveedores.dart';
import 'package:vetcat_admin/datos/repositorio_de_configuracion.dart';
import 'package:vetcat_admin/datos/repositorio_de_expediente.dart';
import 'package:vetcat_admin/features/propietarios/expediente.dart';
import 'package:vetcat_core/vetcat_core.dart';

/// La clínica activa de la prueba, que se cambia a mano.
class _ClinicaDePrueba extends Notifier<int?> {
  @override
  int? build() => 1;

  void cambiarA(int id) => state = id;
}

final _clinicaDePrueba = NotifierProvider<_ClinicaDePrueba, int?>(
  _ClinicaDePrueba.new,
);

/// Dos clínicas con los **mismos** ids de mascota y de consulta: si algún
/// provider conservara lo de la anterior, la prueba lo vería.
class _ExpedientePorClinica implements RepositorioDeExpediente {
  _ExpedientePorClinica(this._clinica);

  final int Function() _clinica;
  final List<(String, int)> pedidos = [];

  static const _motivo = {1: 'Vómito', 2: 'Tos'};
  static const _vigente = {1: 'Gastritis', 2: 'Bronquitis'};
  static const _anterior = {1: 'Sin diagnóstico', 2: 'Tos leve'};

  @override
  Future<Pagina<ConsultaResumenResponse>> historial(
    int mascotaId,
    int pagina,
  ) async {
    pedidos.add(('historial', _clinica()));
    return Pagina(
      contenido: [
        ConsultaResumenResponse(
          id: 3,
          abiertaEn: DateTime.utc(2026, 11, 20, 18),
          veterinarioKeycloakId: _clinica() == 1 ? 'ana' : 'beto',
          motivo: _motivo[_clinica()],
        ),
      ],
      pagina: pagina,
      tamano: consultasPorPagina,
      total: 1,
    );
  }

  @override
  Future<ConsultaResponse> consulta(int id) async {
    pedidos.add(('consulta', _clinica()));
    return ConsultaResponse(
      id: id,
      mascotaId: 10,
      estado: EstadoDeConsulta.cerrada,
      abiertaEn: DateTime.utc(2026, 11, 20, 18),
      version: ConsultaVersionResponse(
        numero: 2,
        diagnosticos: [_vigente[_clinica()]!],
      ),
    );
  }

  @override
  Future<List<ConsultaVersionResumenResponse>> versiones(int id) async {
    pedidos.add(('versiones', _clinica()));
    return [
      ConsultaVersionResumenResponse(numero: 2),
      ConsultaVersionResumenResponse(numero: 1),
    ];
  }

  @override
  Future<ConsultaVersionResponse> version(int id, int numero) async {
    pedidos.add(('version', _clinica()));
    return ConsultaVersionResponse(
      numero: numero,
      diagnosticos: [_anterior[_clinica()]!],
    );
  }

  @override
  Future<List<VacunaAplicada>> carnet(int mascotaId) async => const [];

  @override
  Future<Map<int, String>> nombresDeVacunas({bool incluirInactivas = false}) =>
      throw UnimplementedError();
}

class _ConfiguracionPorClinica implements RepositorioDeConfiguracion {
  _ConfiguracionPorClinica(this._clinica);

  final int Function() _clinica;

  @override
  Future<List<Veterinario>> veterinarios() async => _clinica() == 1
      ? const [Veterinario(id: 1, keycloakId: 'ana', nombre: 'Dra. Ana')]
      : const [Veterinario(id: 1, keycloakId: 'beto', nombre: 'Dr. Beto')];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  late ProviderContainer contenedor;
  late _ExpedientePorClinica expediente;

  setUp(() {
    late final int Function() clinica;
    contenedor = ProviderContainer(
      overrides: [
        clinicaActivaProvider.overrideWith(
          (ref) => ref.watch(_clinicaDePrueba),
        ),
        repositorioDeExpedienteProvider.overrideWith(
          (ref) => _ExpedientePorClinica(() => clinica()),
        ),
        repositorioDeConfiguracionProvider.overrideWith(
          (ref) => _ConfiguracionPorClinica(() => clinica()),
        ),
      ],
    );
    clinica = () => contenedor.read(_clinicaDePrueba)!;
    addTearDown(contenedor.dispose);
    expediente = contenedor.read(
      repositorioDeExpedienteProvider,
    ) as _ExpedientePorClinica;
  });

  /// Mantiene vivo el provider, como una pantalla abierta mientras se cambia
  /// de clínica.
  void mantener(ProviderListenable<Object?> provider) {
    contenedor.listen(provider, (_, _) {}, fireImmediately: true);
  }

  Future<T> leer<T>(FutureProvider<T> provider) =>
      contenedor.read(provider.future);

  test('el historial de la clínica anterior no se conserva', () async {
    mantener(historialProvider((10, 0)));
    final antes = await leer(historialProvider((10, 0)));
    expect(antes.contenido.single.motivo, 'Vómito');

    contenedor.read(_clinicaDePrueba.notifier).cambiarA(2);
    final despues = await leer(historialProvider((10, 0)));

    expect(despues.contenido.single.motivo, 'Tos');
    expect(expediente.pedidos, [('historial', 1), ('historial', 2)]);
  });

  test('la consulta y sus versiones se vuelven a pedir en la nueva', () async {
    mantener(consultaProvider(3));
    mantener(versionesProvider(3));
    mantener(versionProvider((3, 1)));
    expect((await leer(consultaProvider(3))).version!.diagnosticos, [
      'Gastritis',
    ]);
    await leer(versionesProvider(3));
    expect((await leer(versionProvider((3, 1)))).diagnosticos, [
      'Sin diagnóstico',
    ]);

    contenedor.read(_clinicaDePrueba.notifier).cambiarA(2);

    expect((await leer(consultaProvider(3))).version!.diagnosticos, [
      'Bronquitis',
    ]);
    await leer(versionesProvider(3));
    expect((await leer(versionProvider((3, 1)))).diagnosticos, ['Tos leve']);
    expect(
      expediente.pedidos.where((p) => p.$2 == 2).map((p) => p.$1),
      unorderedEquals(['consulta', 'versiones', 'version']),
    );
  });

  test('los nombres de veterinarios son los de la clínica activa', () async {
    mantener(nombresDeVeterinariosProvider);
    final antes = await leer(nombresDeVeterinariosProvider);
    expect(antes.porKeycloak, {'ana': 'Dra. Ana'});

    contenedor.read(_clinicaDePrueba.notifier).cambiarA(2);
    final despues = await leer(nombresDeVeterinariosProvider);

    expect(despues.porKeycloak, {'beto': 'Dr. Beto'});
    expect(despues.porKeycloak.containsKey('ana'), isFalse);
    expect(despues.porId, {1: 'Dr. Beto'});
  });
}
