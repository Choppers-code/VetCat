import '../sesion/controlador_de_sesion.dart';
import 'destinos.dart';

/// Roles que ven la agenda de la clínica.
const rolesDeAgenda = {'clinica_admin', 'recepcionista', 'veterinario'};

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
  // El inventario además admite a la recepción (INV-002).
  if (Rutas.pertenece(ruta, Rutas.inventario)) {
    if (estado.clinica == null) {
      return estado.clinicas.isEmpty ? Rutas.sinPermiso : Rutas.clinicas;
    }
    if (!estado.esAdminDeClinica && !estado.esRecepcionistaDeClinica) {
      return Rutas.sinPermiso;
    }
    if (!estado.funciones.contains('inventario')) return Rutas.sinPermiso;
    return null;
  }
  // Propietarios y mascotas: administrador y recepción (PRO-002).
  if (Rutas.pertenece(ruta, Rutas.propietarios)) {
    if (estado.clinica == null) {
      return estado.clinicas.isEmpty ? Rutas.sinPermiso : Rutas.clinicas;
    }
    if (!estado.esAdminDeClinica && !estado.esRecepcionistaDeClinica) {
      return Rutas.sinPermiso;
    }
    // Datos clínicos: la recepción no los lee (EXP-007, VAC-005).
    if (Rutas.esExpediente(ruta) && !estado.esAdminDeClinica) {
      return Rutas.sinPermiso;
    }
    return null;
  }
  // La agenda la ven el administrador, recepción y los veterinarios, como
  // `GET /citas` (AGE-012).
  if (Rutas.pertenece(ruta, Rutas.agenda)) {
    if (estado.clinica == null) {
      return estado.clinicas.isEmpty ? Rutas.sinPermiso : Rutas.clinicas;
    }
    final roles = estado.clinica!.roles;
    return rolesDeAgenda.any(roles.contains) ? null : Rutas.sinPermiso;
  }
  // Todo el área de la clínica es de su administrador, salvo la caja, que
  // también usa recepción (WEB-CLI).
  if (Rutas.pertenece(ruta, Rutas.clinica)) {
    if (estado.clinica == null) {
      return estado.clinicas.isEmpty ? Rutas.sinPermiso : Rutas.clinicas;
    }
    if (Rutas.pertenece(ruta, Rutas.caja) &&
        (estado.esAdminDeClinica || estado.esRecepcionistaDeClinica)) {
      return null;
    }
    if (!estado.esAdminDeClinica) return Rutas.sinPermiso;
  }
  return null;
}
