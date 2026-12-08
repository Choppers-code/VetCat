import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../navegacion/destinos.dart';
import '../agenda/repositorio_de_solicitudes.dart';
import '../expediente/repositorio_de_expediente.dart';
import 'repositorio_de_vacunas.dart';
import 'textos_de_vacunas.dart';

/// Quién recibe las alertas (VAC-007): el veterinario y el administrador de
/// la clínica. La recepción no las ve ni las pide.
bool leeAlertasDeVacunas(List<String> roles) =>
    roles.any(rolesQueLeenLasAlertas.contains);

/// Días que faltan o pasaron, en palabras (VAC-007): el estado se lee sin
/// depender del color.
String textoDeDias(AlertaDeVacuna alerta) {
  final dias = alerta.diasRestantes;
  if (alerta.vencida) {
    final atraso = -dias;
    if (atraso <= 0) return 'Vencida';
    return atraso == 1 ? 'Vencida hace 1 día' : 'Vencida hace $atraso días';
  }
  return switch (dias) {
    <= 0 => 'Próxima: hoy',
    1 => 'Próxima: mañana',
    _ => 'Próxima en $dias días',
  };
}

/// Alertas de dosis de la clínica activa (VAC-007), vencidas primero y luego
/// próximas. Si la llamada falla no se enseña un número: se puede reintentar.
class AlertasDeVacunas extends ConsumerWidget {
  const AlertasDeVacunas({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(alertasDeVacunasProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => VetcatMensaje(
          textoDeSolicitud(e),
          alReintentar: () => ref.invalidate(alertasDeVacunasProvider),
        ),
        data: (alertas) {
          if (alertas.isEmpty) {
            return const VetcatMensaje('No hay dosis vencidas ni próximas.');
          }
          final vencidas = [
            for (final a in alertas)
              if (a.vencida) a,
          ];
          final proximas = [
            for (final a in alertas)
              if (!a.vencida) a,
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (vencidas.isNotEmpty) ...[
                _Subtitulo('Vencidas (${vencidas.length})'),
                for (final a in vencidas) _Alerta(a),
              ],
              if (proximas.isNotEmpty) ...[
                _Subtitulo('Próximas (${proximas.length})'),
                for (final a in proximas) _Alerta(a),
              ],
            ],
          );
        },
      );
}

/// Aviso del tablero Hoy (VAC-007): número de dosis vencidas y acceso a la
/// sección de Vacunas. Si la consulta falla no enseña un número: ofrece
/// reintentar. Sin vencidas no ocupa espacio.
class AvisoDeVacunasVencidas extends ConsumerWidget {
  const AvisoDeVacunasVencidas({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roles = ref.watch(rolesProvider);
    if (!leeAlertasDeVacunas(roles)) {
      return const SizedBox.shrink();
    }
    return ref
        .watch(alertasDeVacunasProvider)
        .when(
          loading: () => const SizedBox.shrink(),
          error: (e, _) => _conMargen(
            Card(
              child: ListTile(
                leading: const Icon(Icons.vaccines_outlined),
                title: const Text(
                  'No se pudieron cargar las alertas de vacunas',
                ),
                subtitle: Text(textoDeSolicitud(e)),
                trailing: TextButton(
                  onPressed: () => ref.invalidate(alertasDeVacunasProvider),
                  child: const Text('Reintentar'),
                ),
              ),
            ),
          ),
          data: (alertas) {
            final vencidas = alertas.where((a) => a.vencida).length;
            if (vencidas == 0) return const SizedBox.shrink();
            return _conMargen(
              Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.vaccines_outlined,
                    color: VetcatColores.error,
                  ),
                  title: Text(
                    vencidas == 1
                        ? '1 dosis vencida'
                        : '$vencidas dosis vencidas',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go(Rutas.vacunas),
                ),
              ),
            );
          },
        );
  }
}

/// El margen lateral del tablero, solo cuando el aviso ocupa espacio.
Widget _conMargen(Widget hijo) => Padding(
  padding: const EdgeInsets.fromLTRB(
    VetcatEspaciado.m,
    VetcatEspaciado.m,
    VetcatEspaciado.m,
    0,
  ),
  child: hijo,
);

class _Subtitulo extends StatelessWidget {
  const _Subtitulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: VetcatEspaciado.s),
    child: Text(texto, style: Theme.of(context).textTheme.titleSmall),
  );
}

class _Alerta extends StatelessWidget {
  const _Alerta(this.alerta);

  final AlertaDeVacuna alerta;

  @override
  Widget build(BuildContext context) {
    final a = alerta;
    final color = a.vencida ? VetcatColores.error : VetcatColores.aviso;
    return Card(
      child: ListTile(
        leading: Icon(
          a.vencida ? Icons.warning_amber_rounded : Icons.schedule,
          color: color,
        ),
        title: Text('${a.mascotaNombre} · ${a.vacunaNombre}'),
        subtitle: Text(
          '${a.propietarioNombre}\n'
          '${textoDeDias(a)} · ${fechaCorta(a.proximaDosis)}',
        ),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(Rutas.mascota(a.mascotaId)),
      ),
    );
  }
}
