import 'package:vetcat_core/vetcat_core.dart';

import '../propietarios/pantallas_de_propietarios.dart';

/// En 409 y 422 el mensaje del sobre es del dominio y se muestra; el resto
/// lleva el texto fijo de su tipo. Nunca se muestra contenido clínico en un
/// error.
String textoDeErrorClinico(Object error) => switch (error) {
  ErrorDeApi(
    tipo: TipoDeError.conflicto || TipoDeError.entradaInvalida,
    :final mensaje,
  ) =>
    mensaje,
  _ => textoDeError(error),
};

const _meses = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

/// Instante UTC en la hora del dispositivo: «3 dic 2026 · 10:30».
String cuandoLocal(DateTime instante) {
  final d = instante.toLocal();
  return '${d.day} ${_meses[d.month - 1]} ${d.year} · '
      '${d.hour.toString().padLeft(2, '0')}:'
      '${d.minute.toString().padLeft(2, '0')}';
}
