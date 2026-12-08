import 'package:vetcat_core/vetcat_core.dart';

import '../agenda/repositorio_de_solicitudes.dart';
import 'repositorio_de_vacunas.dart';

/// Fecha corta de la app: dd/mm/aaaa.
String fechaCorta(DateTime f) =>
    '${f.day.toString().padLeft(2, '0')}/'
    '${f.month.toString().padLeft(2, '0')}/${f.year}';

/// Nombre de la vacuna según el catálogo. Si no está (por ejemplo, porque se
/// desactivó), no se inventa: se muestra su identificador.
String nombreDeVacuna(int vacunaId, Iterable<VacunaDelCatalogo> catalogo) {
  for (final v in catalogo) {
    if (v.id == vacunaId) return v.nombre;
  }
  return 'Vacuna #$vacunaId';
}

/// Aviso cuando el catálogo no se pudo leer: sin él no hay nombres que
/// mostrar ni vacunas que elegir, y no es lo mismo que un catálogo vacío.
const mensajeSinCatalogo =
    'No se pudo cargar el catálogo de vacunas. Revisa la conexión e '
    'inténtalo de nuevo.';

/// Texto de un fallo al aplicar o corregir: el 409 avisa de que otra persona
/// guardó antes y el 422 trae el motivo del backend; el resto usa el texto
/// común de la solicitud.
String textoDeErrorDeVacuna(Object error) => switch (error) {
  ErrorDeApi(tipo: TipoDeError.conflicto, :final mensaje) =>
    'Otra persona guardó antes que tú. $mensaje',
  _ => textoDeSolicitud(error),
};
