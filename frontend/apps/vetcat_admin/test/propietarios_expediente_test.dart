import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/modelos_de_configuracion.dart';
import 'package:vetcat_admin/datos/repositorio_de_expediente.dart';
import 'package:vetcat_admin/navegacion/destinos.dart';
import 'package:vetcat_admin/navegacion/permisos.dart';
import 'package:vetcat_admin/sesion/controlador_de_sesion.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';
import 'propietarios_apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  ConsultaResumenResponse resumen(
    int id, {
    String? motivo,
    String? dx,
    String? veterinario,
  }) => ConsultaResumenResponse(
    id: id,
    veterinarioKeycloakId: veterinario,
    abiertaEn: DateTime.utc(2026, 11, 20, 18),
    motivo: motivo,
    diagnostico: dx,
  );

  Future<RepositorioDePropietariosFalso> abrirFicha(
    WidgetTester tester, {
    List<String> roles = const ['clinica_admin'],
    void Function(RepositorioDeExpedienteFalso)? datos,
  }) async {
    final p = await abrirPropietarios(tester, e, roles: roles);
    datos?.call(p.expediente);
    await buscar(tester, 'Ana');
    await tester.tap(find.text('Ana Torres'));
    await tester.pumpAndSettle();
    return p;
  }

  Future<void> tocar(WidgetTester tester, Finder boton) async {
    await tester.tap(boton);
    await tester.pumpAndSettle();
  }

  Future<RepositorioDePropietariosFalso> abrirExpediente(
    WidgetTester tester, {
    void Function(RepositorioDeExpedienteFalso)? datos,
  }) async {
    final p = await abrirFicha(tester, datos: datos);
    await tocar(tester, find.text('Expediente'));
    return p;
  }

  group('historial clínico (EXP-007, EXP-008)', () {
    testWidgets('lista las consultas de la mascota', (tester) async {
      final p = await abrirExpediente(
        tester,
        datos: (x) => x.consultas = [
          resumen(3, motivo: 'Vómito', dx: 'Gastritis'),
          resumen(2),
        ],
      );

      expect(find.text('Expediente de Firulais'), findsOneWidget);
      expect(p.expediente.paginas, [(10, 0)]);
      expect(find.text('Vómito'), findsOneWidget);
      expect(find.textContaining('Diagnóstico: Gastritis'), findsOneWidget);
      expect(find.text('Sin motivo registrado'), findsOneWidget);
    });

    testWidgets('abre una consulta en su última versión', (tester) async {
      final p = await abrirExpediente(
        tester,
        datos: (x) {
          x.consultas = [resumen(3, motivo: 'Vómito')];
          x.detalles[3] = ConsultaResponse(
            id: 3,
            mascotaId: 10,
            estado: EstadoDeConsulta.cerrada,
            abiertaEn: DateTime.utc(2026, 11, 20, 18),
            version: const ConsultaVersionResponse(
              numero: 2,
              motivo: 'Vómito',
              pesoKg: 12.5,
              diagnosticos: ['Gastritis'],
              medicamentos: [
                MedicamentoResponse(
                  nombre: 'Omeprazol',
                  dosis: '10 mg',
                  frecuencia: 'cada 24 h',
                  duracion: '5 días',
                ),
              ],
            ),
          );
        },
      );

      await tocar(tester, find.text('Vómito'));

      expect(p.expediente.consultasLeidas, [3]);
      expect(find.text('Versión 2'), findsOneWidget);
      expect(find.text('Peso: 12.5 kg'), findsOneWidget);
      expect(find.text('Gastritis'), findsOneWidget);
      expect(
        find.text('Omeprazol · 10 mg · cada 24 h · 5 días'),
        findsOneWidget,
      );
      expect(find.textContaining('cerrada'), findsOneWidget);
    });

    testWidgets('muestra quién atendió cada consulta', (tester) async {
      e.configuracion.listaDeVeterinarios = [
        const Veterinario(id: 1, keycloakId: 'ana', nombre: 'Dra. Ana'),
      ];
      await abrirExpediente(
        tester,
        datos: (x) => x.consultas = [
          resumen(3, motivo: 'Vómito', veterinario: 'ana'),
          resumen(2, motivo: 'Tos', veterinario: 'otra-persona'),
        ],
      );

      expect(find.textContaining('Dra. Ana'), findsOneWidget);
      // Quien no está en la lista no recibe un nombre inventado.
      expect(find.textContaining('otra-persona'), findsNothing);
    });

    testWidgets('si la lista de veterinarios falla, el historial se ve', (
      tester,
    ) async {
      e.configuracion.errorAlListar = errorDeApi(500, 'boom');
      await abrirExpediente(
        tester,
        datos: (x) =>
            x.consultas = [resumen(3, motivo: 'Vómito', veterinario: 'ana')],
      );

      expect(find.text('Vómito'), findsOneWidget);
    });

    testWidgets('sin consultas lo dice', (tester) async {
      await abrirExpediente(tester);

      expect(find.text('Sin consultas registradas.'), findsOneWidget);
    });

    testWidgets('pagina de 20 en 20', (tester) async {
      final p = await abrirExpediente(
        tester,
        datos: (x) {
          x.consultas = [resumen(1, motivo: 'Control')];
          x.total = 45;
        },
      );

      expect(find.text('Página 1 de 3'), findsOneWidget);
      await tocar(tester, find.text('Siguientes'));

      expect(p.expediente.paginas.last, (10, 1));
      expect(find.text('Página 2 de 3'), findsOneWidget);
    });

    testWidgets('un error ofrece reintentar sin el texto crudo', (
      tester,
    ) async {
      final p = await abrirExpediente(
        tester,
        datos: (x) => x.errorEnHistorial = errorDeApi(500, 'detalle interno'),
      );

      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.textContaining('detalle interno'), findsNothing);
      p.expediente.errorEnHistorial = null;
      await tocar(tester, find.text('Reintentar'));
      expect(find.text('Sin consultas registradas.'), findsOneWidget);
    });
  });

  group('versiones de una consulta (EXP-006, EXP-007)', () {
    ConsultaResponse consulta() => ConsultaResponse(
      id: 3,
      mascotaId: 10,
      estado: EstadoDeConsulta.cerrada,
      abiertaEn: DateTime.utc(2026, 11, 20, 18),
      version: const ConsultaVersionResponse(
        numero: 2,
        autorKeycloakId: 'ana',
        motivo: 'Vómito',
        diagnosticos: ['Gastritis'],
      ),
    );

    ConsultaVersionResumenResponse resumenDeVersion(int numero) =>
        ConsultaVersionResumenResponse(numero: numero, autorKeycloakId: 'ana');

    Future<RepositorioDePropietariosFalso> abrirConsulta(
      WidgetTester tester, {
      void Function(RepositorioDeExpedienteFalso)? datos,
    }) async {
      e.configuracion.listaDeVeterinarios = [
        const Veterinario(id: 1, keycloakId: 'ana', nombre: 'Dra. Ana'),
      ];
      final p = await abrirExpediente(
        tester,
        datos: (x) {
          x.consultas = [resumen(3, motivo: 'Vómito')];
          x.detalles[3] = consulta();
          x.listaDeVersiones[3] = [resumenDeVersion(2), resumenDeVersion(1)];
          x.contenidoDeVersiones[(3, 1)] = const ConsultaVersionResponse(
            numero: 1,
            autorKeycloakId: 'ana',
            motivo: 'Vomita',
            diagnosticos: ['Sin diagnóstico'],
          );
          datos?.call(x);
        },
      );
      await tocar(tester, find.text('Vómito'));
      return p;
    }

    testWidgets('abre en la vigente y deja ir a una anterior', (tester) async {
      final p = await abrirConsulta(tester);

      expect(find.text('Versión 2 (vigente)'), findsOneWidget);
      expect(find.text('Gastritis'), findsOneWidget);
      expect(find.textContaining('Dra. Ana'), findsWidgets);
      expect(p.expediente.versionesLeidas, isEmpty);

      await tocar(tester, find.text('Versión 1'));

      expect(p.expediente.versionesLeidas, [(3, 1)]);
      expect(find.text('Sin diagnóstico'), findsOneWidget);
      expect(find.text('Gastritis'), findsNothing);
      expect(
        find.text('Versión anterior: ya no es la vigente.'),
        findsOneWidget,
      );

      await tocar(tester, find.text('Versión 2 (vigente)'));

      expect(find.text('Gastritis'), findsOneWidget);
      expect(find.textContaining('Versión anterior'), findsNothing);
    });

    testWidgets('con una sola versión no ofrece elegir', (tester) async {
      await abrirConsulta(
        tester,
        datos: (x) => x.listaDeVersiones[3] = [resumenDeVersion(2)],
      );

      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.text('Gastritis'), findsOneWidget);
    });

    testWidgets('si las versiones fallan, la consulta se lee igual', (
      tester,
    ) async {
      await abrirConsulta(
        tester,
        datos: (x) => x.errorEnVersiones = errorDeApi(403, 'PSQLException'),
      );

      // Riverpod reintenta antes de dar el error; se deja correr el tiempo.
      await tester.pump(const Duration(minutes: 2));
      expect(find.text('No se pudieron leer las versiones.'), findsOneWidget);
      expect(find.text('Gastritis'), findsOneWidget);
      expect(find.textContaining('PSQLException'), findsNothing);
    });

    testWidgets('una versión que ya no existe se explica', (tester) async {
      await abrirConsulta(tester, datos: (x) => x.contenidoDeVersiones.clear());

      await tocar(tester, find.text('Versión 1'));

      expect(find.text('No se encontró lo que buscas.'), findsOneWidget);
    });

    testWidgets('el veterinario también navega las versiones', (tester) async {
      final p = await abrirFicha(
        tester,
        roles: const ['veterinario'],
        datos: (x) {
          x.consultas = [resumen(3, motivo: 'Vómito')];
          x.detalles[3] = consulta();
          x.listaDeVersiones[3] = [resumenDeVersion(2), resumenDeVersion(1)];
          x.contenidoDeVersiones[(3, 1)] = const ConsultaVersionResponse(
            numero: 1,
            motivo: 'Vomita',
          );
        },
      );
      await tocar(tester, find.text('Expediente'));
      await tocar(tester, find.text('Vómito'));
      await tocar(tester, find.text('Versión 1'));

      expect(p.expediente.versionesLeidas, [(3, 1)]);
      expect(find.text('Vomita'), findsOneWidget);
    });
  });

  group('carnet de vacunas (VAC-005)', () {
    VacunaAplicada aplicada(
      int vacunaId, {
      bool ajustada = false,
      int? veterinarioId,
    }) => VacunaAplicada(
      id: vacunaId,
      vacunaId: vacunaId,
      veterinarioId: veterinarioId,
      fechaAplicacion: '2026-01-15',
      proximaDosis: '2027-01-15',
      proximaDosisAjustada: ajustada,
      lote: 'L-77',
    );

    testWidgets('muestra cada aplicación con su vacuna', (tester) async {
      await abrirExpediente(
        tester,
        datos: (x) {
          x.aplicaciones = [aplicada(1, ajustada: true), aplicada(9)];
          x.nombres = {1: 'Antirrábica'};
        },
      );

      await tocar(tester, find.text('Carnet de vacunas'));

      expect(find.text('Antirrábica'), findsOneWidget);
      expect(
        find.text(
          'Aplicada el 15/01/2026 · próxima dosis 15/01/2027 (ajustada) · '
          'lote L-77',
        ),
        findsOneWidget,
      );
      // Una vacuna que el catálogo no devuelve (inactiva, #614).
      expect(find.text('Vacuna 9'), findsOneWidget);
    });

    testWidgets('muestra quién aplicó la vacuna', (tester) async {
      e.configuracion.listaDeVeterinarios = [
        const Veterinario(id: 4, keycloakId: 'ana', nombre: 'Dra. Ana'),
      ];
      await abrirExpediente(
        tester,
        datos: (x) {
          x.aplicaciones = [
            aplicada(1, veterinarioId: 4),
            aplicada(2, veterinarioId: 99),
          ];
          x.nombres = {1: 'Antirrábica', 2: 'Triple'};
        },
      );

      await tocar(tester, find.text('Carnet de vacunas'));

      expect(find.textContaining('Dra. Ana'), findsOneWidget);
      expect(find.text('Triple'), findsOneWidget);
    });

    testWidgets('el administrador ve el nombre de una vacuna dada de baja', (
      tester,
    ) async {
      final p = await abrirExpediente(
        tester,
        datos: (x) {
          x.aplicaciones = [aplicada(1), aplicada(9)];
          x.nombres = {1: 'Antirrábica'};
          x.nombresDeInactivas = {9: 'Parvovirus (antigua)'};
        },
      );

      await tocar(tester, find.text('Carnet de vacunas'));

      expect(p.expediente.inactivasPedidas, [true]);
      expect(find.text('Parvovirus (antigua)'), findsOneWidget);
      expect(find.text('Vacuna 9'), findsNothing);
    });

    testWidgets('el veterinario no pide inactivas y ve el número', (
      tester,
    ) async {
      final p = await abrirFicha(
        tester,
        roles: const ['veterinario'],
        datos: (x) {
          x.aplicaciones = [aplicada(1), aplicada(9)];
          x.nombres = {1: 'Antirrábica'};
          x.nombresDeInactivas = {9: 'Parvovirus (antigua)'};
        },
      );
      await tocar(tester, find.text('Expediente'));
      await tocar(tester, find.text('Carnet de vacunas'));

      expect(p.expediente.inactivasPedidas, [false]);
      expect(find.text('Antirrábica'), findsOneWidget);
      expect(find.text('Vacuna 9'), findsOneWidget);
    });

    testWidgets('si el catálogo falla, el carnet se ve igual', (tester) async {
      await abrirExpediente(
        tester,
        datos: (x) {
          x.aplicaciones = [aplicada(1)];
          x.errorEnCatalogo = errorDeApi(500, 'detalle interno');
        },
      );

      await tocar(tester, find.text('Carnet de vacunas'));

      expect(find.text('Vacuna 1'), findsOneWidget);
    });

    testWidgets('sin vacunas lo dice', (tester) async {
      await abrirExpediente(tester);

      await tocar(tester, find.text('Carnet de vacunas'));

      expect(find.text('Sin vacunas aplicadas.'), findsOneWidget);
    });
  });

  group('quién lo ve', () {
    testWidgets('la recepción no ve el expediente', (tester) async {
      final p = await abrirFicha(tester, roles: const ['recepcionista']);

      expect(find.text('Firulais'), findsOneWidget);
      expect(find.text('Expediente'), findsNothing);
      await abrirRuta(tester, Rutas.expediente(1, 10));
      expect(find.text('No tienes permiso'), findsOneWidget);
      expect(p.expediente.paginas, isEmpty);
    });

    testWidgets('el veterinario ve la ficha y abre el expediente', (
      tester,
    ) async {
      final p = await abrirFicha(tester, roles: const ['veterinario']);

      expect(find.text('Firulais'), findsOneWidget);
      // Lee, pero no da de baja ni invita al portal.
      expect(find.text('Dar de baja'), findsNothing);
      expect(find.text('Reactivar'), findsNothing);
      expect(find.text('Portal del cliente'), findsNothing);

      await tester.tap(find.text('Expediente'));
      await tester.pumpAndSettle();

      expect(find.text('Historial clínico'), findsOneWidget);
      expect(p.expediente.paginas, isNotEmpty);
    });

    test('la guarda deja el expediente al administrador y al veterinario', () {
      ConSesion con(List<String> roles) => ConSesion(
        identidad: SesionFalsa(rolesDePrueba: const {}),
        clinicas: [clinica(1, roles: roles)],
        clinica: sesionDe(1, roles: roles),
      );
      final ruta = Uri.parse(Rutas.expediente(1, 10));

      expect(redirigir(con(['clinica_admin']), ruta), isNull);
      expect(redirigir(con(['recepcionista']), ruta), Rutas.sinPermiso);
      expect(redirigir(con(['veterinario']), ruta), isNull);
      expect(redirigir(con(['cliente']), ruta), Rutas.sinPermiso);
      // La ficha sigue abierta a la recepción.
      expect(
        redirigir(con(['recepcionista']), Uri.parse(Rutas.propietario(1))),
        isNull,
      );
    });
  });
}
