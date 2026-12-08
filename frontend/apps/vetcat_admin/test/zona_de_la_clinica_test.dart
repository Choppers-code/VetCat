import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/zona_de_la_clinica.dart';

void main() {
  test('la hora de pared viaja con el desfase de la clínica', () {
    expect(
      isoConDesfase(DateTime(2026, 12, 10, 9), const Duration(hours: -6)),
      '2026-12-10T09:00:00-06:00',
    );
    expect(
      isoConDesfase(
        DateTime(2026, 12, 10, 9),
        const Duration(hours: 5, minutes: 30),
      ),
      '2026-12-10T09:00:00+05:30',
    );
  });
}
