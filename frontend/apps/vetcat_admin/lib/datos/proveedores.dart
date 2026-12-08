import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../sesion/controlador_de_sesion.dart';
import '../sesion/token_en_memoria.dart';
import 'modelos_de_caja.dart';
import 'modelos_de_plan.dart';
import 'modelos_de_plataforma.dart';
import 'repositorio_de_caja.dart';
import 'repositorio_de_plan_de_clinica.dart';
import 'repositorio_de_plataforma.dart';
import 'repositorio_de_sesion.dart';

/// El cliente HTTP de la consola: nunca guarda tokens, solo los pide a la
/// sesión en memoria.
final apiProvider = Provider<ApiCliente>(
  (ref) => ApiCliente.desdeEntorno(tokens: ref.watch(tokenEnMemoriaProvider)),
);

final repositorioDeSesionProvider = Provider<RepositorioDeSesion>(
  (ref) => RepositorioDeSesion(ref.watch(apiProvider)),
);

final repositorioDePlataformaProvider = Provider<RepositorioDePlataforma>(
  (ref) => RepositorioDePlataforma(ref.watch(apiProvider)),
);

final repositorioDePlanDeClinicaProvider = Provider<RepositorioDePlanDeClinica>(
  (ref) => RepositorioDePlanDeClinica(ref.watch(apiProvider)),
);

final repositorioDeCajaProvider = Provider<RepositorioDeCaja>(
  (ref) => RepositorioDeCaja(ref.watch(apiProvider)),
);

/// Clínica activa; todo provider con datos de una clínica lo observa para no
/// heredar los de otra.
final clinicaActivaProvider = Provider<int?>((ref) {
  final estado = ref.watch(sesionProvider);
  return estado is ConSesion ? estado.clinica?.clinicaId : null;
});

final planesDePlataformaProvider =
    FutureProvider.autoDispose<List<PlanDePlataforma>>(
      (ref) => ref.watch(repositorioDePlataformaProvider).planes(),
    );

final clinicasDePlataformaProvider =
    FutureProvider.autoDispose<List<ClinicaDePlataforma>>(
      (ref) => ref.watch(repositorioDePlataformaProvider).clinicas(),
    );

final miPlanProvider = FutureProvider.autoDispose<PlanDeClinica>((ref) {
  ref.watch(clinicaActivaProvider);
  return ref.watch(repositorioDePlanDeClinicaProvider).miPlan();
});

final conceptosDeCajaProvider = FutureProvider.autoDispose
    .family<List<Concepto>, bool>((ref, inactivos) {
      ref.watch(clinicaActivaProvider);
      return ref
          .watch(repositorioDeCajaProvider)
          .conceptos(incluirInactivos: inactivos);
    });

final ticketsDeCajaProvider = FutureProvider.autoDispose
    .family<ListadoDeTickets, FiltrosDeTickets>((ref, filtros) {
      ref.watch(clinicaActivaProvider);
      return ref.watch(repositorioDeCajaProvider).tickets(filtros);
    });

final ticketDeCajaProvider = FutureProvider.autoDispose.family<Ticket, int>((
  ref,
  id,
) {
  ref.watch(clinicaActivaProvider);
  return ref.watch(repositorioDeCajaProvider).ticket(id);
});

final turnoAbiertoProvider = FutureProvider.autoDispose<TurnoDeCaja?>((ref) {
  ref.watch(clinicaActivaProvider);
  return ref.watch(repositorioDeCajaProvider).turnoAbierto();
});

final turnoDeCajaProvider = FutureProvider.autoDispose.family<TurnoDeCaja, int>(
  (ref, id) {
    ref.watch(clinicaActivaProvider);
    return ref.watch(repositorioDeCajaProvider).turno(id);
  },
);
