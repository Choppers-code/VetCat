import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../datos/errores.dart';
import '../datos/proveedores.dart';
import '../datos/repositorio_de_sesion.dart';
import 'autenticador.dart';
import 'credencial.dart';
import 'navegador.dart';

sealed class EstadoDeSesion {
  const EstadoDeSesion();
}

/// Restaurando la sesión o esperando el redirect de Keycloak. Con
/// [identidad], Keycloak ya respondió y falta la lista de clínicas, que se
/// pide con ese token.
class SesionCargando extends EstadoDeSesion {
  const SesionCargando({this.identidad});
  final SesionOidc? identidad;
}

/// Sin sesión. [fallo] es `true` solo si el intento terminó mal.
class SinSesion extends EstadoDeSesion {
  const SinSesion({this.fallo = false});
  final bool fallo;
}

/// Con identidad de Keycloak y, si se eligió, una clínica abierta.
class ConSesion extends EstadoDeSesion {
  const ConSesion({
    required this.identidad,
    required this.clinicas,
    this.clinica,
  });

  final SesionOidc identidad;
  final List<ClinicaDelUsuario> clinicas;

  /// Token de clínica de 15 minutos, si hay una clínica activa.
  final SesionResponse? clinica;

  bool get esSuperAdmin => identidad.roles.contains(rolSuperAdmin);
  bool get esAdminDeClinica =>
      clinica?.roles.contains(rolClinicaAdmin) ?? false;
  bool get esRecepcionistaDeClinica =>
      clinica?.roles.contains(rolRecepcionista) ?? false;
  bool get esVeterinarioDeClinica =>
      clinica?.roles.contains(rolVeterinario) ?? false;

  /// Quién abre propietarios y mascotas: administrador, recepción y
  /// veterinarios (PRO-002).
  bool get atiendeAPropietarios =>
      esAdminDeClinica || esRecepcionistaDeClinica || esVeterinarioDeClinica;

  /// Historial clínico y carnet: administrador y veterinario (EXP-007,
  /// VAC-005).
  bool get leeExpediente => esAdminDeClinica || esVeterinarioDeClinica;
  List<String> get funciones => clinica?.funciones ?? const [];
}

/// Avisa al router para que vuelva a evaluar sus guardas.
class NotificadorDeSesion extends ChangeNotifier {
  void avisar() => notifyListeners();
}

final navegadorProvider = Provider<Navegador>((ref) => crearNavegador());

final autenticadorProvider = Provider<Autenticador>(
  (ref) => AutenticadorOpenId(ref.watch(navegadorProvider)),
);

final notificadorDeSesionProvider = Provider<NotificadorDeSesion>((ref) {
  final notificador = NotificadorDeSesion();
  ref.onDispose(notificador.dispose);
  return notificador;
});

final sesionProvider = NotifierProvider<ControladorDeSesion, EstadoDeSesion>(
  ControladorDeSesion.new,
);

class ControladorDeSesion extends Notifier<EstadoDeSesion> {
  @override
  EstadoDeSesion build() {
    Future.microtask(_restaurar);
    return const SesionCargando();
  }

  Autenticador get _autenticador => ref.read(autenticadorProvider);
  RepositorioDeSesion get _repositorio => ref.read(repositorioDeSesionProvider);

  void _publicar(EstadoDeSesion nuevo) {
    state = nuevo;
    ref.read(notificadorDeSesionProvider).avisar();
  }

  Future<void> _restaurar() async {
    try {
      final identidad = await _autenticador.procesarCallback();
      if (identidad == null) {
        _publicar(const SinSesion());
        return;
      }
      _publicar(SesionCargando(identidad: identidad));
      await _cargarClinicas(identidad);
    } on Object {
      _publicar(const SinSesion(fallo: true));
    }
  }

  /// Manda al inicio de sesión de Keycloak. En web la página se va.
  Future<void> iniciar() async {
    _publicar(const SesionCargando());
    try {
      await _autenticador.iniciar();
    } on Object {
      _publicar(const SinSesion(fallo: true));
    }
  }

  Future<void> _cargarClinicas(SesionOidc identidad) async {
    final todas = await _repositorio.clinicas();
    final clinicas = todas.where((clinica) => clinica.visible).toList();
    _publicar(ConSesion(identidad: identidad, clinicas: clinicas));
    if (clinicas.length == 1 && clinicas.single.activa) {
      await abrirClinica(clinicas.single.id);
    }
  }

  /// Abre el token de clínica. Devuelve el aviso de error, o `null` si entró.
  Future<String?> abrirClinica(int id) async {
    final actual = state;
    if (actual is! ConSesion) return null;
    try {
      final clinica = await _repositorio.abrir(id);
      _publicar(
        ConSesion(
          identidad: actual.identidad,
          clinicas: actual.clinicas,
          clinica: clinica,
        ),
      );
      return null;
    } on Object catch (error) {
      return mensajeDeError(error);
    }
  }

  void volverAlSelector() {
    final actual = state;
    if (actual is ConSesion && actual.clinica != null) {
      _publicar(
        ConSesion(identidad: actual.identidad, clinicas: actual.clinicas),
      );
    }
  }

  /// Reabre la clínica activa tras un 401, sin pasar por «cargando».
  Future<bool> reabrir() async {
    final actual = state;
    final clinica = actual is ConSesion ? actual.clinica : null;
    if (actual is! ConSesion || clinica == null) return false;
    try {
      final nueva = await _repositorio.abrir(clinica.clinicaId);
      _publicar(
        ConSesion(
          identidad: actual.identidad,
          clinicas: actual.clinicas,
          clinica: nueva,
        ),
      );
      return true;
    } on Object {
      return false;
    }
  }

  Future<bool> renovarIdentidad() async {
    final actual = state;
    if (actual is! ConSesion) return false;
    try {
      if (!await actual.identidad.renovar()) return false;
    } on Object {
      return false;
    }
    _publicar(
      ConSesion(
        identidad: actual.identidad,
        clinicas: actual.clinicas,
        clinica: actual.clinica,
      ),
    );
    return true;
  }

  /// La sesión de identidad ya no se puede recuperar.
  void expirar() => _publicar(const SinSesion());

  /// Borra los tokens primero y después cierra en Keycloak, para que un fallo
  /// del navegador no deje credenciales en memoria (IDA-004).
  Future<void> cerrar() async {
    final actual = state;
    _publicar(const SinSesion());
    if (actual is ConSesion) {
      try {
        await actual.identidad.cerrar();
      } on Object {
        // La sesión local ya no existe; la de Keycloak vence sola.
      }
    }
  }
}
