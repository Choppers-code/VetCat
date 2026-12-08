import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// El CI corre las pruebas con `TZ=America/Mexico_City` (#508), no en la UTC
/// del runner. En UTC una hora local (`DateTime.now()`) y una hora de cita
/// (hora de pared con etiqueta UTC, ver `hora_de_clinica.dart`) apuntan al
/// mismo instante, así que una comparación entre ellas sin convertir pasa en
/// el CI y falla en el teléfono. Esta prueba avisa si alguien quita la zona
/// del job `analyze y test`.
void main() {
  test(
    'en el CI las pruebas no corren en UTC',
    () {
      expect(
        DateTime.now().timeZoneOffset,
        isNot(Duration.zero),
        reason:
            'Pon TZ: America/Mexico_City en el paso de flutter test de '
            '.github/workflows/frontend.yml',
      );
    },
    skip: Platform.environment['CI'] == 'true'
        ? false
        : 'Solo en el CI; en local corre en la zona de tu equipo.',
  );
}
