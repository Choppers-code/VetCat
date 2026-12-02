import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'controlador_de_clinica.dart';

/// Funciones del plan que la clínica activa puede usar (PLA-004). Vienen en la
/// respuesta de sesión, ya filtradas por sus requisitos. Ocultar es comodidad:
/// el backend rechaza igual lo que el plan no incluye.
final funcionesProvider = Provider.autoDispose<Set<String>>((ref) {
  // Se compara por contenido: un Set nuevo con lo mismo no reconstruye nada.
  final unidas = ref.watch(
    clinicaProvider.select(
      (e) => e is EnClinica ? ([...e.sesion.funciones]..sort()).join(' ') : '',
    ),
  );
  return unidas.isEmpty ? const <String>{} : unidas.split(' ').toSet();
});
