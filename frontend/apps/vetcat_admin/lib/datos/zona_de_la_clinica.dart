import 'zona_de_la_clinica_memoria.dart'
    if (dart.library.js_interop) 'zona_de_la_clinica_web.dart'
    as implementacion;

/// Desfase de [zona] (IANA) respecto a UTC para el momento dado. En web lo
/// calcula el navegador con Intl; fuera de web (pruebas) se usa la zona del
/// equipo.
Duration desfaseDeZona(String? zona, DateTime momento) =>
    zona == null || zona.isEmpty
    ? momento.toLocal().timeZoneOffset
    : implementacion.desfaseDeZona(zona, momento);

/// Hora de pared con el desfase indicado, como la espera la API
/// (OffsetDateTime): `AAAA-MM-DDTHH:mm:ss+HH:MM`.
String isoConDesfase(DateTime pared, Duration desfase) {
  String dos(int n) => n.toString().padLeft(2, '0');
  final signo = desfase.isNegative ? '-' : '+';
  final abs = desfase.abs();
  return '${pared.year}-${dos(pared.month)}-${dos(pared.day)}'
      'T${dos(pared.hour)}:${dos(pared.minute)}:${dos(pared.second)}'
      '$signo${dos(abs.inHours)}:${dos(abs.inMinutes % 60)}';
}

/// Instante del contrato en la hora de pared de la clínica, para mostrar.
String fechaHoraEnZona(String? iso, String? zona) {
  final instante = DateTime.tryParse(iso ?? '');
  if (instante == null) return 'sin fecha';
  final desfase = desfaseDeZona(zona, instante.toUtc());
  final pared = instante.toUtc().add(desfase);
  String dos(int n) => n.toString().padLeft(2, '0');
  return '${dos(pared.day)}/${dos(pared.month)}/${pared.year} '
      '${dos(pared.hour)}:${dos(pared.minute)}';
}
