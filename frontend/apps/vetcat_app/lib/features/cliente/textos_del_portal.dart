import 'package:vetcat_core/vetcat_core.dart';

/// En 422 el mensaje del sobre es del dominio (por ejemplo, el plan sin
/// portal) y se muestra; el resto lleva el texto fijo de su tipo.
String textoDelPortal(Object error) => switch (error) {
  ErrorDeApi(tipo: TipoDeError.entradaInvalida, :final mensaje) => mensaje,
  ErrorDeApi(:final tipo) => ErrorDeApi.mensajePorTipo(tipo),
  _ => ErrorDeApi.mensajePorTipo(TipoDeError.desconocido),
};

/// Lista de mascotas vacía (#469). El portal la devuelve vacía tanto si el
/// propietario no tiene mascotas activas como si su ficha quedó inactiva: la
/// app no distingue los casos, así que no manda a pedir un código.
const mensajeSinMascotas =
    'Todavía no vemos mascotas a tu nombre en esta clínica. '
    'Pregunta en la clínica para que las registren o revisen tu cuenta.';

const _dias = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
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

/// Fecha y hora de una cita en la hora de la clínica: «vie 4 dic · 09:30».
String cuando(DateTime d) => '${dia(d)} · ${hora(d)}';

/// Solo el día: «vie 4 dic».
String dia(DateTime d) =>
    '${_dias[d.weekday - 1]} ${d.day} ${_meses[d.month - 1]}';

/// Solo la hora: «09:30».
String hora(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:'
    '${d.minute.toString().padLeft(2, '0')}';

/// Estado de una cita con el mismo texto en toda la vista del cliente.
String estadoDeCita(EstadoDeCita e) => switch (e) {
  EstadoDeCita.pendiente => 'Pendiente de confirmar',
  EstadoDeCita.confirmada => 'Confirmada',
  EstadoDeCita.atendida => 'Atendida',
  EstadoDeCita.noAsistio => 'No asististe',
  EstadoDeCita.cancelada => 'Cancelada',
};
