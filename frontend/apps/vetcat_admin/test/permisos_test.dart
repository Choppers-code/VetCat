import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/navegacion/destinos.dart';
import 'package:vetcat_admin/navegacion/permisos.dart';
import 'package:vetcat_admin/sesion/controlador_de_sesion.dart';

import 'apoyo.dart';

void main() {
  test('sin sesión todo va al acceso, salvo el callback', () {
    expect(redirigir(const SinSesion(), Uri.parse('/')), Rutas.acceso);
    expect(redirigir(const SinSesion(), Uri.parse(Rutas.acceso)), isNull);
    expect(redirigir(const SinSesion(), Uri.parse(Rutas.callback)), isNull);
  });

  test('mientras se restaura la sesión se queda en la espera', () {
    expect(redirigir(const SesionCargando(), Uri.parse('/')), Rutas.espera);
    expect(
      redirigir(const SesionCargando(), Uri.parse(Rutas.callback)),
      isNull,
    );
  });

  test('el callback con sesión vuelve al inicio', () {
    final estado = ConSesion(identidad: SesionFalsa(), clinicas: const []);
    expect(redirigir(estado, Uri.parse(Rutas.callback)), Rutas.inicio);
  });

  test('el área de plataforma exige super_admin', () {
    final conRol = ConSesion(identidad: SesionFalsa(), clinicas: const []);
    final sinRol = ConSesion(
      identidad: SesionFalsa(rolesDePrueba: {'clinica_admin'}),
      clinicas: const [],
    );

    expect(redirigir(conRol, Uri.parse(Rutas.plataformaPlanes)), isNull);
    expect(
      redirigir(sinRol, Uri.parse(Rutas.plataformaPlanes)),
      Rutas.sinPermiso,
    );
  });

  test('«Mi plan» y Personal exigen clínica abierta y rol clinica_admin', () {
    final sinClinica = ConSesion(
      identidad: SesionFalsa(),
      clinicas: [clinica(1)],
    );
    final conClinica = ConSesion(
      identidad: SesionFalsa(),
      clinicas: [clinica(1)],
      clinica: sesionDe(1),
    );
    final otroRol = ConSesion(
      identidad: SesionFalsa(),
      clinicas: [clinica(1)],
      clinica: sesionDe(1, roles: ['veterinario']),
    );

    expect(redirigir(sinClinica, Uri.parse(Rutas.miPlan)), Rutas.clinicas);
    expect(redirigir(conClinica, Uri.parse(Rutas.miPlan)), isNull);
    expect(redirigir(otroRol, Uri.parse(Rutas.miPlan)), Rutas.sinPermiso);
    expect(redirigir(sinClinica, Uri.parse(Rutas.personal)), Rutas.clinicas);
    expect(redirigir(conClinica, Uri.parse(Rutas.personal)), isNull);
    expect(redirigir(otroRol, Uri.parse(Rutas.personal)), Rutas.sinPermiso);
    expect(redirigir(sinClinica, Uri.parse(Rutas.configuracion)), Rutas.clinicas);
    expect(redirigir(conClinica, Uri.parse(Rutas.configuracion)), isNull);
    expect(
      redirigir(otroRol, Uri.parse(Rutas.configuracion)),
      Rutas.sinPermiso,
    );
  });

  test('«Inventario» exige clínica abierta y rol admin o recepcionista', () {
    final sinClinica = ConSesion(
      identidad: SesionFalsa(),
      clinicas: [clinica(1)],
    );
    final admin = ConSesion(
      identidad: SesionFalsa(),
      clinicas: [clinica(1)],
      clinica: sesionDe(1, funciones: ['ventas', 'inventario']),
    );
    final recepcion = ConSesion(
      identidad: SesionFalsa(),
      clinicas: [clinica(1)],
      clinica: sesionDe(
        1,
        roles: ['recepcionista'],
        funciones: ['ventas', 'inventario'],
      ),
    );
    final veterinario = ConSesion(
      identidad: SesionFalsa(),
      clinicas: [clinica(1)],
      clinica: sesionDe(1, roles: ['veterinario']),
    );

    expect(redirigir(sinClinica, Uri.parse(Rutas.inventario)), Rutas.clinicas);
    expect(redirigir(admin, Uri.parse(Rutas.inventario)), isNull);
    expect(redirigir(recepcion, Uri.parse(Rutas.inventario)), isNull);
    expect(
      redirigir(veterinario, Uri.parse(Rutas.inventario)),
      Rutas.sinPermiso,
    );
  });

  test('«Inventario» se cierra si el plan no lo incluye', () {
    final sinFuncion = ConSesion(
      identidad: SesionFalsa(),
      clinicas: [clinica(1)],
      clinica: sesionDe(1),
    );

    expect(
      redirigir(sinFuncion, Uri.parse(Rutas.inventario)),
      Rutas.sinPermiso,
    );
  });

  test('la caja la usan administrador y recepción, no el veterinario', () {
    ConSesion conRol(List<String> roles) => ConSesion(
      identidad: SesionFalsa(),
      clinicas: [clinica(1)],
      clinica: sesionDe(1, roles: roles),
    );
    final sinClinica = ConSesion(
      identidad: SesionFalsa(),
      clinicas: [clinica(1)],
    );

    expect(redirigir(conRol(['clinica_admin']), Uri.parse(Rutas.caja)), isNull);
    expect(redirigir(conRol(['recepcionista']), Uri.parse(Rutas.caja)), isNull);
    expect(
      redirigir(conRol(['veterinario']), Uri.parse(Rutas.caja)),
      Rutas.sinPermiso,
    );
    expect(redirigir(sinClinica, Uri.parse(Rutas.caja)), Rutas.clinicas);
  });
}
