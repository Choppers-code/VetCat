import 'package:vetcat_core/vetcat_core.dart';

import 'destinos.dart';

/// Si con [roles] se puede ver [ubicacion] (IDA-010). Lo que no está en un
/// árbol conocido no se permite. Ocultar es comodidad: el backend decide.
bool puedeVer(List<String> roles, String ubicacion) {
  if (Rutas.pertenece(ubicacion, Rutas.veterinario)) {
    return roles.any(ClinicaDelUsuario.rolesDePersonal.contains);
  }
  if (Rutas.pertenece(ubicacion, Rutas.cliente)) {
    return roles.contains(ClinicaDelUsuario.rolCliente);
  }
  return false;
}

/// Función del plan que abre la vista de cliente (POR-001, PLA-004).
const funcionDelPortal = 'portal_cliente';

/// Si el plan de la clínica incluye el portal del cliente.
bool portalDisponible(Iterable<String> funciones) =>
    funciones.contains(funcionDelPortal);
