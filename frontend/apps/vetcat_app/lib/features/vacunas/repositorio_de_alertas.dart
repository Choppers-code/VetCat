import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../expediente/repositorio_de_expediente.dart';
import '../sesion/controlador_de_clinica.dart';

/// Quién recibe las alertas (VAC-007); la recepción y el cliente reciben 403.
bool leeAlertasDeVacunas(List<String> roles) =>
    roles.contains('veterinario') || roles.contains('clinica_admin');

/// Una dosis vencida o próxima de una mascota activa (VAC-007).
class AlertaDeVacuna {
  const AlertaDeVacuna({
    required this.mascotaId,
    required this.mascotaNombre,
    required this.propietarioNombre,
    required this.vacunaNombre,
    required this.proximaDosis,
    required this.diasRestantes,
    required this.vencida,
  });

  factory AlertaDeVacuna.fromJson(Map<String, Object?> json) => AlertaDeVacuna(
    mascotaId: (json['mascotaId']! as num).toInt(),
    mascotaNombre: json['mascotaNombre']! as String,
    propietarioNombre: json['propietarioNombre']! as String,
    vacunaNombre: json['vacunaNombre']! as String,
    proximaDosis: DateTime.parse(json['proximaDosis']! as String),
    diasRestantes: (json['diasRestantes']! as num).toInt(),
    vencida: json['estado'] == 'VENCIDA',
  );

  final int mascotaId;
  final String mascotaNombre;
  final String propietarioNombre;
  final String vacunaNombre;
  final DateTime proximaDosis;

  /// Negativo cuando ya venció; lo calcula el backend en la zona de la
  /// clínica.
  final int diasRestantes;
  final bool vencida;
}

class RepositorioDeAlertas {
  RepositorioDeAlertas(this._api);

  final ApiCliente _api;

  Future<List<AlertaDeVacuna>> alertas() => _api.obtener(
    '/vacunas/alertas',
    convertir: (d) => [
      for (final e in d! as List<Object?>)
        AlertaDeVacuna.fromJson(e! as Map<String, Object?>),
    ],
  );
}

final repositorioDeAlertasProvider = Provider<RepositorioDeAlertas>(
  (ref) => RepositorioDeAlertas(ref.watch(apiProvider)),
);

/// Vencidas primero (la más atrasada arriba) y luego las próximas, la más
/// cercana arriba. Sin permiso no se pide: devuelve una lista vacía. Otra
/// clínica no hereda la lista (IDA-003).
final alertasDeVacunasProvider =
    FutureProvider.autoDispose<List<AlertaDeVacuna>>((ref) async {
      ref.watch(clinicaIdProvider);
      if (!leeAlertasDeVacunas(ref.watch(rolesProvider))) return const [];
      final lista = await ref.watch(repositorioDeAlertasProvider).alertas();
      return [...lista]
        ..sort((a, b) => a.diasRestantes.compareTo(b.diasRestantes));
    });
