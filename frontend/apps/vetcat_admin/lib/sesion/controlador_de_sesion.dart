import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../datos/errores.dart';
import '../datos/proveedores.dart';
import '../datos/repositorio_de_sesion.dart';
import 'autenticador.dart';
import 'credencial.dart';
import 'enlace_externo.dart';

sealed class EstadoDeSesion {
  const EstadoDeSesion();
}

/// Entrando o esperando la lista de clínicas. Con [identidad], la API ya
/// devolvió los tokens y falta la lista, que se pide con ese token.
class SesionCargando extends EstadoDeSesion {
  const SesionCargando({this.identidad});
  final SesionOidc? identidad;
}

/// Sin sesión. [fallo] es `true` solo si el intento terminó mal.
class SinSesion extends EstadoDeSesion {
  const SinSesion({this.fallo = false});
  final bool fallo;
}

/// Con identidad y, si se eligió, una clínica abierta.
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

final autenticadorProvider = Provider<Autenticador>(
  (ref) => AutenticadorDeApi(ref.watch(repositorioDeAccesoProvider)),
);

/// URL pública de Keycloak (--dart-define=KEYCLOAK_EMISOR). Solo la usa el
/// enlace de recuperación de contraseña: el login va contra la API (ADR-0013).
const emisorKeycloakPorDefecto = String.fromEnvironment('KEYCLOAK_EMISOR');

final emisorKeycloakProvider = Provider<String>(
  (ref) => emisorKeycloakPorDefecto,
);

final enlaceExternoProvider = Provider<EnlaceExterno>(
  (ref) => crearEnlaceExterno(),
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

  /// En producción no hay nada que restaurar (los tokens viven en memoria y
  /// se pierden al recargar); la implementación de pruebas puede inyectar una
  /// sesión. Si hay una, se cargan sus clínicas como tras el login.
  Future<void> _restaurar() async {
    final SesionOidc? identidad;
    try {
      identidad = await _autenticador.restaurar();
    } on Object {
      _publicar(const SinSesion(fallo: true));
      return;
    }
    if (identidad == null) {
      _publicar(const SinSesion());
      return;
    }
    _publicar(SesionCargando(identidad: identidad));
    try {
      await _cargarClinicas(identidad);
    } on Object {
      _publicar(const SinSesion(fallo: true));
    }
  }

  Autenticador get _autenticador => ref.read(autenticadorProvider);
  RepositorioDeSesion get _repositorio => ref.read(repositorioDeSesionProvider);

  void _publicar(EstadoDeSesion nuevo) {
    state = nuevo;
    ref.read(notificadorDeSesionProvider).avisar();
  }

  /// Entra con correo y contraseña contra la API (ADR-0013). Devuelve el aviso
  /// de error, o `null` si entró y se cargaron sus clínicas.
  Future<String?> iniciar(String correo, String contrasena) async {
    _publicar(const SesionCargando());
    final SesionOidc identidad;
    try {
      identidad = await _autenticador.iniciar(
        correo: correo.trim(),
        contrasena: contrasena,
      );
    } on ErrorDeApi catch (error) {
      _publicar(const SinSesion(fallo: true));
      // El 429 se distingue del resto; nunca se revela si el correo existe.
      return error.codigoHttp == 429
          ? mensajeDeDemasiadosIntentos
          : mensajeDeAccesoFallido;
    } on Object {
      // El mismo aviso para correo inexistente, contraseña mala o API caída:
      // el formulario nunca revela cuál fue.
      _publicar(const SinSesion(fallo: true));
      return mensajeDeAccesoFallido;
    }
    _publicar(SesionCargando(identidad: identidad));
    try {
      await _cargarClinicas(identidad);
    } on Object {
      _publicar(const SinSesion(fallo: true));
      return mensajeDeAccesoFallido;
    }
    return null;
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

  /// Borra los tokens primero y después revoca la sesión en Keycloak a través
  /// de la API, para que un fallo de red no deje credenciales en memoria
  /// (IDA-004).
  Future<void> cerrar() async {
    final actual = state;
    _publicar(const SinSesion());
    if (actual is ConSesion) {
      try {
        await actual.identidad.cerrar();
      } on Object {
        // La sesión local ya no existe; el refresco vence solo en Keycloak.
      }
    }
  }
}
