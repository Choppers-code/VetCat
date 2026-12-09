import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'proveedores.dart';

/// Código de vinculación en claro (IDA-008). El backend solo lo da una vez:
/// después guarda su resumen.
typedef CodigoDeVinculacion = ({String codigo, DateTime expiraEn});

/// Invitación al portal del cliente desde la ficha del propietario (IDA-007,
/// IDA-008). Pide la función `portal_cliente` del plan y el rol
/// `clinica_admin` o `recepcionista`.
class RepositorioDelPortal {
  RepositorioDelPortal(this._api);

  final ApiCliente _api;

  /// Manda el código al correo de la ficha; devuelve cuándo caduca (la
  /// respuesta nunca trae el código). 422 sin correo, 409 ya vinculado, 503
  /// si el correo no está disponible.
  Future<DateTime> invitar(int propietarioId) => _api.enviar(
    '/portal/propietarios/$propietarioId/invitacion',
    convertir: (datos) => _expira(datos! as Map<String, Object?>),
  );

  /// Código para entregar en persona, sin correo. 409 si ya está vinculado.
  Future<CodigoDeVinculacion> generarCodigo(int propietarioId) => _api.enviar(
    '/portal/propietarios/$propietarioId/codigo-vinculacion',
    convertir: (datos) {
      final json = datos! as Map<String, Object?>;
      return (codigo: json['codigo']! as String, expiraEn: _expira(json));
    },
  );

  /// Instante UTC leído en la hora del dispositivo, como las citas.
  static DateTime _expira(Map<String, Object?> json) =>
      const InstanteEnHoraLocal().fromJson(json['expiraEn']! as String);
}

final repositorioDelPortalProvider = Provider<RepositorioDelPortal>(
  (ref) => RepositorioDelPortal(ref.watch(apiProvider)),
);
