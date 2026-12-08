/// Modelos, cliente HTTP y sobre de respuesta compartidos por las apps.
library;

export 'src/api_cliente.dart';
export 'src/citas/cita_request.dart';
export 'src/citas/cita_response.dart';
export 'src/citas/hora_de_clinica.dart';
export 'src/citas/personal_de_agenda.dart';
export 'src/error_de_api.dart';
export 'src/expediente/consulta_resumen_response.dart';
export 'src/expediente/consulta_response.dart';
export 'src/expediente/consulta_version_resumen_response.dart';
export 'src/expediente/consulta_version_request.dart';
export 'src/pagina.dart';
export 'src/propietarios/mascota_response.dart';
export 'src/propietarios/propietario.dart';
export 'src/portal/carnet_vacuna_response.dart';
export 'src/portal/cita_portal_response.dart';
export 'src/portal/consulta_portal_response.dart';
export 'src/portal/franja_portal_response.dart';
export 'src/portal/mascota_portal_response.dart';
export 'src/portal/solicitud_cancelacion_response.dart';
export 'src/portal/veterinario_portal_response.dart';
export 'src/proveedor_de_token.dart';
export 'src/sesion/clinica_del_usuario.dart';
export 'src/sesion/sesion_response.dart';

/// Nombre del producto, usado por las apps y la consola.
const String nombreProducto = 'VetCat';
