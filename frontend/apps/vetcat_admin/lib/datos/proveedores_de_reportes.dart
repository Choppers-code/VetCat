import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'modelos_de_reporte.dart';
import 'proveedores.dart';
import 'repositorio_de_reportes.dart';

/// El repositorio de reportes sobre el cliente HTTP de la consola.
final repositorioDeReportesProvider = Provider<RepositorioDeReportes>(
  (ref) => RepositorioDeReportes(ref.watch(apiProvider)),
);

/// «Hoy» según el dispositivo; las pruebas lo sustituyen.
final ahoraProvider = Provider<DateTime>((ref) => DateTime.now());

/// Rango elegido en la consola; las pruebas lo cambian sin abrir el selector.
final rangoDeReportesProvider =
    NotifierProvider<RangoDeReportes, RangoDeFechas>(RangoDeReportes.new);

class RangoDeReportes extends Notifier<RangoDeFechas> {
  @override
  RangoDeFechas build() {
    final hoy = ref.watch(ahoraProvider);
    final dia = DateTime(hoy.year, hoy.month, hoy.day);
    return (desde: dia.subtract(const Duration(days: 30)), hasta: dia);
  }

  void cambiar(RangoDeFechas rango) => state = rango;
}

/// Consulta de un reporte por rango; las fechas van como `AAAA-MM-DD`.
typedef ConsultaDeReporte = ({String desde, String hasta});

/// Consulta del reporte de citas, con el filtro opcional por veterinario.
typedef ConsultaDeCitas = ({String desde, String hasta, int? veterinarioId});

final reporteDeCitasProvider = FutureProvider.autoDispose
    .family<ReporteDeCitas, ConsultaDeCitas>((ref, consulta) {
      ref.watch(clinicaActivaProvider);
      return ref
          .watch(repositorioDeReportesProvider)
          .citas(
            desde: consulta.desde,
            hasta: consulta.hasta,
            veterinarioId: consulta.veterinarioId,
          );
    });

final reporteDeVentasProvider = FutureProvider.autoDispose
    .family<ReporteDeVentas, ConsultaDeReporte>((ref, consulta) {
      ref.watch(clinicaActivaProvider);
      return ref
          .watch(repositorioDeReportesProvider)
          .ventas(desde: consulta.desde, hasta: consulta.hasta);
    });

final reporteDeVacunasProvider = FutureProvider.autoDispose
    .family<ReporteDeVacunas, ConsultaDeReporte>((ref, consulta) {
      ref.watch(clinicaActivaProvider);
      return ref
          .watch(repositorioDeReportesProvider)
          .vacunas(desde: consulta.desde, hasta: consulta.hasta);
    });

final reporteDeProductosProvider = FutureProvider.autoDispose
    .family<ReporteDeProductos, ConsultaDeReporte>((ref, consulta) {
      ref.watch(clinicaActivaProvider);
      return ref
          .watch(repositorioDeReportesProvider)
          .productos(desde: consulta.desde, hasta: consulta.hasta);
    });

/// Veterinarios activos de la clínica para el filtro de citas.
final veterinariosDeLaClinicaProvider =
    FutureProvider.autoDispose<List<VeterinarioResponse>>((ref) {
      ref.watch(clinicaActivaProvider);
      return ref.watch(repositorioDeReportesProvider).veterinarios();
    });
