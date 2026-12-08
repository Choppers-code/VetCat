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
import 'selector_de_imagen.dart';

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

/// Selector de archivos del navegador; las pruebas lo sustituyen.
final selectorDeImagenProvider = Provider<SelectorDeImagen>(
  (ref) => crearSelectorDeImagen(),
);

final logoDeClinicaProvider = FutureProvider.autoDispose<LogoDeClinica?>((ref) {
  ref.watch(clinicaActivaProvider);
  return ref.watch(repositorioDeConfiguracionProvider).logo();
});

final consultoriosProvider = FutureProvider.autoDispose<List<Consultorio>>((
  ref,
) {
  ref.watch(clinicaActivaProvider);
  return ref.watch(repositorioDeConfiguracionProvider).consultorios();
});

final horariosProvider = FutureProvider.autoDispose<List<Horario>>((ref) {
  ref.watch(clinicaActivaProvider);
  return ref.watch(repositorioDeConfiguracionProvider).horarios();
});

final veterinariosProvider = FutureProvider.autoDispose<List<Veterinario>>((
  ref,
) {
  ref.watch(clinicaActivaProvider);
  return ref.watch(repositorioDeConfiguracionProvider).veterinarios();
});

/// Rango visible de bloqueos: desde hoy hasta 30 días después.
class RangoDeBloqueos extends Notifier<(DateTime, DateTime)> {
  @override
  (DateTime, DateTime) build() {
    final hoy = DateTime.now();
    final inicio = DateTime(hoy.year, hoy.month, hoy.day);
    return (inicio, inicio.add(const Duration(days: 30)));
  }

  void cambiar((DateTime, DateTime) rango) => state = rango;
}

final rangoDeBloqueosProvider =
    NotifierProvider<RangoDeBloqueos, (DateTime, DateTime)>(
      RangoDeBloqueos.new,
    );

final bloqueosProvider = FutureProvider.autoDispose<List<Bloqueo>>((ref) {
  ref.watch(clinicaActivaProvider);
  final (desde, hasta) = ref.watch(rangoDeBloqueosProvider);
  return ref
      .watch(repositorioDeConfiguracionProvider)
      .bloqueos(desde, hasta.add(const Duration(days: 1)));
});
