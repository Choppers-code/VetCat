import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../sesion/controlador_de_clinica.dart';

/// Roles con bandeja de avisos (NOT-005). El backend rechaza al resto.
const rolesConNotificaciones = ['cliente', 'veterinario'];

/// Si con [roles] hay bandeja de avisos.
bool recibeNotificaciones(Iterable<String> roles) =>
    roles.any(rolesConNotificaciones.contains);

/// Un aviso de la bandeja. El texto es general: nunca trae datos clínicos.
class Notificacion {
  const Notificacion({
    required this.id,
    required this.titulo,
    required this.texto,
    required this.leida,
    required this.creadaEn,
    this.referenciaTipo,
    this.referenciaId,
  });

  factory Notificacion.fromJson(Map<String, Object?> json) => Notificacion(
    id: json['id']! as int,
    titulo: json['titulo']! as String,
    texto: json['texto']! as String,
    leida: json['leida']! as bool,
    creadaEn: DateTime.parse(json['creadaEn']! as String).toLocal(),
    referenciaTipo: json['referenciaTipo'] as String?,
    referenciaId: json['referenciaId'] as int?,
  );

  final int id;
  final String titulo;
  final String texto;
  final bool leida;
  final DateTime creadaEn;
  final String? referenciaTipo;
  final int? referenciaId;
}

/// Tope de avisos por consulta: el máximo que acepta la API (1 a 100).
const limiteDeBandeja = 100;

/// Una página de la bandeja y si quedan avisos más antiguos.
class PaginaDeNotificaciones {
  const PaginaDeNotificaciones({
    required this.notificaciones,
    required this.hayMas,
  });

  final List<Notificacion> notificaciones;
  final bool hayMas;
}

/// Llamadas de la bandeja (contrato `docs/api/v1/openapi.yaml`). Son los
/// avisos del usuario en la clínica del token.
class RepositorioDeNotificaciones {
  RepositorioDeNotificaciones(this._api);

  final ApiCliente _api;

  /// Una página de los más recientes primero, hasta [limiteDeBandeja]. Con
  /// [antesDe] (id del último aviso recibido) pide los más antiguos que él.
  Future<PaginaDeNotificaciones> bandeja({int? antesDe}) => _api.obtener(
    '/notificaciones',
    parametros: {'limite': limiteDeBandeja, 'antesDe': ?antesDe},
    convertir: (d) {
      final datos = d! as Map<String, Object?>;
      return PaginaDeNotificaciones(
        notificaciones: [
          for (final e in datos['notificaciones']! as List<Object?>)
            Notificacion.fromJson(e! as Map<String, Object?>),
        ],
        hayMas: datos['hayMas']! as bool,
      );
    },
  );

  Future<int> noLeidas() => _api.obtener(
    '/notificaciones/contador',
    convertir: (d) => (d! as Map<String, Object?>)['noLeidas']! as int,
  );

  Future<void> marcarLeida(int id) =>
      _api.actualizar<void>('/notificaciones/$id/leida', convertir: (_) {});

  Future<void> marcarTodasLeidas() =>
      _api.actualizar<void>('/notificaciones/leidas', convertir: (_) {});
}

final repositorioDeNotificacionesProvider =
    Provider<RepositorioDeNotificaciones>(
      (ref) => RepositorioDeNotificaciones(ref.watch(apiProvider)),
    );

/// Lo cargado en la bandeja: las páginas pedidas y cómo va la siguiente.
class EstadoDeBandeja {
  const EstadoDeBandeja({
    required this.avisos,
    required this.hayMas,
    this.cargandoMas = false,
    this.errorAlCargarMas,
  });

  final List<Notificacion> avisos;

  /// Quedan avisos más antiguos que los cargados.
  final bool hayMas;

  /// Hay una página en camino: no se pide otra.
  final bool cargandoMas;

  /// Falló la última página; se puede reintentar sin perder lo cargado.
  final Object? errorAlCargarMas;
}

/// Bandeja de la clínica activa, por páginas. Otra clínica no la hereda
/// (IDA-003).
class BandejaDeNotificaciones extends AsyncNotifier<EstadoDeBandeja> {
  /// Sube con cada carga inicial: una página pedida antes de un refresco no
  /// escribe encima de la bandeja nueva.
  int _generacion = 0;

  @override
  Future<EstadoDeBandeja> build() async {
    _generacion++;
    ref.watch(clinicaIdProvider);
    final pagina = await ref
        .watch(repositorioDeNotificacionesProvider)
        .bandeja();
    return EstadoDeBandeja(
      avisos: pagina.notificaciones,
      hayMas: pagina.hayMas,
    );
  }

  /// Pide la página siguiente con `antesDe` el id del último aviso y la añade
  /// sin duplicar. Si falla, conserva lo cargado y deja el error para reintentar.
  Future<void> cargarMas() async {
    final actual = state.value;
    if (actual == null ||
        actual.cargandoMas ||
        !actual.hayMas ||
        actual.avisos.isEmpty) {
      return;
    }
    final generacion = _generacion;
    state = AsyncData(
      EstadoDeBandeja(
        avisos: actual.avisos,
        hayMas: actual.hayMas,
        cargandoMas: true,
      ),
    );
    try {
      final pagina = await ref
          .read(repositorioDeNotificacionesProvider)
          .bandeja(antesDe: actual.avisos.last.id);
      if (!ref.mounted || generacion != _generacion) return;
      final vistas = {for (final a in actual.avisos) a.id};
      state = AsyncData(
        EstadoDeBandeja(
          avisos: [
            ...actual.avisos,
            for (final a in pagina.notificaciones)
              if (vistas.add(a.id)) a,
          ],
          hayMas: pagina.hayMas,
        ),
      );
    } on Object catch (e) {
      if (!ref.mounted || generacion != _generacion) return;
      state = AsyncData(
        EstadoDeBandeja(
          avisos: actual.avisos,
          hayMas: actual.hayMas,
          errorAlCargarMas: e,
        ),
      );
    }
  }
}

final bandejaProvider =
    AsyncNotifierProvider<BandejaDeNotificaciones, EstadoDeBandeja>(
      BandejaDeNotificaciones.new,
      isAutoDispose: true,
    );

/// Avisos sin leer de la clínica activa. Mientras no haya push (NOT-008) se
/// vuelve a pedir cada minuto, como la hora del tablero.
final noLeidasProvider = FutureProvider.autoDispose<int>((ref) {
  ref.watch(clinicaIdProvider);
  final cadaMinuto = Timer(const Duration(minutes: 1), ref.invalidateSelf);
  ref.onDispose(cadaMinuto.cancel);
  return ref.watch(repositorioDeNotificacionesProvider).noLeidas();
});
