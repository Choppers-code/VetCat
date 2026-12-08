import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../sesion/controlador_de_sesion.dart';
import '../sesion/token_en_memoria.dart';
import 'modelos_de_configuracion.dart';
import 'modelos_de_plan.dart';
import 'modelos_de_plataforma.dart';
import 'repositorio_de_configuracion.dart';
import 'repositorio_de_plan_de_clinica.dart';
import 'repositorio_de_plataforma.dart';
import 'repositorio_de_sesion.dart';
import 'selector_de_archivos.dart';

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

final repositorioDeConfiguracionProvider = Provider<RepositorioDeConfiguracion>(
  (ref) => RepositorioDeConfiguracion(ref.watch(apiProvider)),
);

/// Selector de archivos del navegador; las pruebas lo sustituyen.
final selectorDeArchivosProvider = Provider<SelectorDeArchivos>(
  (ref) => crearSelectorDeArchivos(),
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

final datosDeClinicaProvider = FutureProvider.autoDispose<DatosDeClinica>((
  ref,
) {
  ref.watch(clinicaActivaProvider);
  return ref.watch(repositorioDeConfiguracionProvider).datos();
});

/// Logo de la clínica activa, o `null` si no tiene.
final logoDeClinicaProvider = FutureProvider.autoDispose<Uint8List?>((ref) {
  ref.watch(clinicaActivaProvider);
  return ref.watch(repositorioDeConfiguracionProvider).logo();
});
