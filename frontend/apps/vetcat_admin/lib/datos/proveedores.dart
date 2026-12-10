import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../sesion/controlador_de_sesion.dart';
import '../sesion/token_en_memoria.dart';
import 'modelos_de_caja.dart';
import 'modelos_de_configuracion.dart';
import 'modelos_de_inventario.dart';
import 'modelos_de_personal.dart';
import 'modelos_de_plan.dart';
import 'modelos_de_plataforma.dart';
import '../sesion/sin_token.dart';
import 'repositorio_de_acceso.dart';
import 'repositorio_de_caja.dart';
import 'repositorio_de_configuracion.dart';
import 'repositorio_de_inventario.dart';
import 'repositorio_de_personal.dart';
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

/// Cliente del login: sin token, porque las credenciales o el refresco van en
/// el cuerpo (ADR-0013).
final apiDeAccesoProvider = Provider<ApiCliente>(
  (ref) => ApiCliente.desdeEntorno(tokens: const SinToken()),
);

final repositorioDeAccesoProvider = Provider<RepositorioDeAcceso>(
  (ref) => RepositorioDeAcceso(ref.watch(apiDeAccesoProvider)),
);

final repositorioDePlataformaProvider = Provider<RepositorioDePlataforma>(
  (ref) => RepositorioDePlataforma(ref.watch(apiProvider)),
);

final repositorioDePlanDeClinicaProvider = Provider<RepositorioDePlanDeClinica>(
  (ref) => RepositorioDePlanDeClinica(ref.watch(apiProvider)),
);

final repositorioDePersonalProvider = Provider<RepositorioDePersonal>(
  (ref) => RepositorioDePersonal(ref.watch(apiProvider)),
);

final repositorioDeCajaProvider = Provider<RepositorioDeCaja>(
  (ref) => RepositorioDeCaja(ref.watch(apiProvider)),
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

final detalleDeClinicaProvider = FutureProvider.autoDispose
    .family<ClinicaDetalle, int>(
      (ref, id) => ref.watch(repositorioDePlataformaProvider).detalle(id),
    );

final miPlanProvider = FutureProvider.autoDispose<PlanDeClinica>((ref) {
  // El menú del marco lo observa y sigue montado al cambiar de clínica: sin
  // clínica no hay token y la petición sería un 401 inútil (#637).
  if (ref.watch(clinicaActivaProvider) == null) {
    return Completer<PlanDeClinica>().future;
  }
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

final horariosVeterinarioProvider =
    FutureProvider.autoDispose<List<HorarioVeterinario>>((ref) {
      ref.watch(clinicaActivaProvider);
      return ref
          .watch(repositorioDeConfiguracionProvider)
          .horariosVeterinario();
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
  final zona = ref.watch(datosDeClinicaProvider).value?.zonaHoraria;
  final (desde, hasta) = ref.watch(rangoDeBloqueosProvider);
  return ref
      .watch(repositorioDeConfiguracionProvider)
      .bloqueos(desde, hasta.add(const Duration(days: 1)), zona: zona);
});

/// Personal de la clínica activa; otra clínica no hereda la lista.
final personalProvider = FutureProvider.autoDispose<List<MiembroDelPersonal>>((
  ref,
) {
  ref.watch(clinicaActivaProvider);
  return ref.watch(repositorioDePersonalProvider).personal();
});

final repositorioDeInventarioProvider = Provider<RepositorioDeInventario>((
  ref,
) {
  ref.watch(clinicaActivaProvider);
  return RepositorioDeInventario(ref.watch(apiProvider));
});

final conceptosDeCajaProvider =
    FutureProvider.autoDispose<List<ConceptoDeCaja>>(
      (ref) => ref.watch(repositorioDeInventarioProvider).conceptos(),
    );

final productosDeInventarioProvider =
    FutureProvider.autoDispose<List<ProductoDeInventario>>(
      (ref) => ref.watch(repositorioDeInventarioProvider).productos(),
    );

final movimientosDeProductoProvider = FutureProvider.autoDispose
    .family<List<MovimientoDeInventario>, int>(
      (ref, productoId) =>
          ref.watch(repositorioDeInventarioProvider).movimientos(productoId),
    );

final stockBajoProvider = FutureProvider.autoDispose<List<AlertaDeStockBajo>>(
  (ref) => ref.watch(repositorioDeInventarioProvider).stockBajo(),
);

final caducidadesProvider = FutureProvider.autoDispose<List<AlertaDeCaducidad>>(
  (ref) => ref.watch(repositorioDeInventarioProvider).caducidades(),
);

/// Descarta lo leído del inventario tras una escritura.
void invalidarInventario(WidgetRef ref) {
  ref.invalidate(productosDeInventarioProvider);
  ref.invalidate(movimientosDeProductoProvider);
  ref.invalidate(stockBajoProvider);
  ref.invalidate(caducidadesProvider);
}

/// Conceptos de cobro activos (o todos) de la clínica activa. No es el
/// catálogo de inventario: ese es `conceptosDeCajaProvider`.
final conceptosDelCatalogoDeCajaProvider = FutureProvider.autoDispose
    .family<List<Concepto>, bool>((ref, inactivos) {
      ref.watch(clinicaActivaProvider);
      return ref
          .watch(repositorioDeCajaProvider)
          .conceptos(incluirInactivos: inactivos);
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

/// Tickets de la clínica activa, con el total del periodo que manda la API.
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

/// Cargos en borrador pendientes de cobro de la clínica activa, filtrados por
/// propietario y/o mascota (FAC-002 y VAC-006).
final cargosPendientesDeCajaProvider = FutureProvider.autoDispose
    .family<List<CargoPendiente>, FiltrosDeCargosPendientes>((ref, filtros) {
      ref.watch(clinicaActivaProvider);
      return ref.watch(repositorioDeCajaProvider).cargosPendientes(filtros);
    });
