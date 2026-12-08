import '../sesion/controlador_de_sesion.dart';
import '../sesion/credencial.dart';
import 'destinos.dart';

/// Guarda del router: a dónde ir desde [ubicacion] con [estado].
///
/// Es comodidad, no autorización: el backend vuelve a decidir con el token.
String? redirigir(EstadoDeSesion estado, Uri ubicacion) {
  final ruta = ubicacion.path;
  if (ruta == Rutas.callback) {
    return estado is ConSesion ? Rutas.inicio : null;
  }
  if (estado is SesionCargando) {
    return ruta == Rutas.espera ? null : Rutas.espera;
  }
  if (estado is! ConSesion) {
    return ruta == Rutas.acceso ? null : Rutas.acceso;
  }
  if (ruta == Rutas.acceso || ruta == Rutas.espera) return Rutas.inicio;
  if (Rutas.pertenece(ruta, Rutas.plataforma) && !estado.esSuperAdmin) {
    return Rutas.sinPermiso;
  }
  if (ruta == Rutas.miPlan) {
    if (estado.clinica == null) {
      return estado.clinicas.isEmpty ? Rutas.sinPermiso : Rutas.clinicas;
    }
    if (!estado.esAdminDeClinica) return Rutas.sinPermiso;
  }
  // La caja la usan el administrador y recepción (WEB-CLI); las demás rutas
  // de clínica no se abren por esto.
  if (Rutas.pertenece(ruta, Rutas.caja)) {
    if (estado.clinica == null) {
      return estado.clinicas.isEmpty ? Rutas.sinPermiso : Rutas.clinicas;
    }
    final roles = estado.clinica!.roles;
    if (!roles.contains(rolClinicaAdmin) && !roles.contains('recepcionista')) {
      return Rutas.sinPermiso;
    }
  }
  return null;
}
