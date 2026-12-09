import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'repositorio_de_cita_del_aviso.dart';

const _dias = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];

const _meses = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

String _dos(int n) => n.toString().padLeft(2, '0');

String _hora(DateTime d) => '${_dos(d.hour)}:${_dos(d.minute)}';

String _fecha(DateTime d) =>
    '${_dias[d.weekday - 1]} ${d.day} de ${_meses[d.month - 1]} de ${d.year}';

/// Texto y color del estado: el color nunca es lo único que lo distingue.
(String, Color) _estado(EstadoDeCita estado, {required bool deCliente}) =>
    switch (estado) {
      EstadoDeCita.pendiente => ('Pendiente', VetcatColores.aviso),
      EstadoDeCita.confirmada => ('Confirmada', VetcatColores.principal),
      EstadoDeCita.atendida => ('Atendida', VetcatColores.exito),
      EstadoDeCita.noAsistio => (
        deCliente ? 'No asististe' : 'No asistió',
        VetcatColores.textoSecundario,
      ),
      EstadoDeCita.cancelada => ('Cancelada', VetcatColores.error),
    };

/// El 404 no se arregla reintentando: la cita no existe o no es de quien la
/// pide. El resto de errores sí puede ser cosa de la red o del servidor.
String _textoDelError(Object error) => switch (error) {
  ErrorDeApi(tipo: TipoDeError.noEncontrado) =>
    'Esta cita ya no existe o ya no está disponible para ti.',
  ErrorDeApi(tipo: TipoDeError.entradaInvalida, :final mensaje) => mensaje,
  ErrorDeApi(:final tipo) => ErrorDeApi.mensajePorTipo(tipo),
  _ => ErrorDeApi.mensajePorTipo(TipoDeError.desconocido),
};

bool _reintentable(Object error) =>
    error is! ErrorDeApi || error.tipo != TipoDeError.noEncontrado;

/// Abre el detalle de la cita [id] que menciona un aviso. [deCliente] elige el
/// endpoint: el portal nunca devuelve consultorio, veterinario ni datos
/// internos del cliente.
Future<void> abrirDetalleDeCita(
  BuildContext context, {
  required int id,
  required bool deCliente,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (_) => DetalleDeCita(id: id, deCliente: deCliente),
  ),
);

/// Detalle de solo lectura de la cita que menciona un aviso (NOT-005). Se pide
/// por id al backend, que vuelve a decidir si la persona puede verla; si ya no
/// existe, lo dice y no enseña nada inventado.
class DetalleDeCita extends StatelessWidget {
  const DetalleDeCita({required this.id, required this.deCliente, super.key});

  final int id;
  final bool deCliente;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Detalle de la cita')),
    body: deCliente ? _CitaDelCliente(id) : _CitaDelPersonal(id),
  );
}

class _CitaDelPersonal extends ConsumerWidget {
  const _CitaDelPersonal(this.id);

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(citaDelAvisoDelPersonalProvider(id)).when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _Error(
          error: e,
          alReintentar: _reintentable(e)
              ? () => ref.invalidate(citaDelAvisoDelPersonalProvider(id))
              : null,
        ),
        data: (cita) => _DetalleDelPersonal(cita),
      );
}

class _CitaDelCliente extends ConsumerWidget {
  const _CitaDelCliente(this.id);

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(citaDelAvisoDelClienteProvider(id)).when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _Error(
          error: e,
          alReintentar: _reintentable(e)
              ? () => ref.invalidate(citaDelAvisoDelClienteProvider(id))
              : null,
        ),
        data: (cita) => _DetalleDelCliente(cita),
      );
}

class _Error extends StatelessWidget {
  const _Error({required this.error, this.alReintentar});

  final Object error;
  final VoidCallback? alReintentar;

  @override
  Widget build(BuildContext context) =>
      VetcatMensaje(_textoDelError(error), alReintentar: alReintentar);
}

class _DetalleDelPersonal extends StatelessWidget {
  const _DetalleDelPersonal(this.cita);

  final CitaResponse cita;

  @override
  Widget build(BuildContext context) {
    final domicilio = cita.tipo == TipoDeCita.domicilio;
    return ListView(
      padding: const EdgeInsets.all(VetcatEspaciado.m),
      children: [
        _Encabezado(
          inicio: cita.inicio,
          fin: cita.fin,
          estado: cita.estado,
          deCliente: false,
        ),
        const Divider(),
        _Dato(
          icono: Icons.pets,
          etiqueta: 'Mascota',
          valor: cita.mascotaEtiqueta,
        ),
        if (cita.propietarioNombre != null)
          _Dato(
            icono: Icons.person_outline,
            etiqueta: 'Propietario',
            valor: cita.propietarioNombre!,
          ),
        _Dato(
          icono: Icons.medical_services_outlined,
          etiqueta: 'Veterinario',
          valor: cita.veterinarioEtiqueta,
        ),
        _Dato(
          icono: Icons.place_outlined,
          etiqueta: 'Lugar',
          valor: domicilio ? 'A domicilio' : cita.lugarEtiqueta,
        ),
        if (domicilio && cita.direccion != null && cita.direccion!.isNotEmpty)
          _Dato(
            icono: Icons.map_outlined,
            etiqueta: 'Dirección',
            valor: cita.direccion!,
          ),
        if (cita.motivo != null && cita.motivo!.isNotEmpty)
          _Dato(
            icono: Icons.notes_outlined,
            etiqueta: 'Motivo',
            valor: cita.motivo!,
          ),
        if (cita.estado == EstadoDeCita.cancelada) _notaCancelada,
      ],
    );
  }
}

class _DetalleDelCliente extends StatelessWidget {
  const _DetalleDelCliente(this.cita);

  final CitaPortalResponse cita;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(VetcatEspaciado.m),
    children: [
      _Encabezado(
        inicio: cita.inicio,
        fin: cita.fin,
        estado: cita.estado,
        deCliente: true,
      ),
      const Divider(),
      _Dato(
        icono: Icons.pets,
        etiqueta: 'Mascota',
        valor: cita.mascotaNombre,
      ),
      if (cita.tipo == 'DOMICILIO')
        const _Dato(
          icono: Icons.place_outlined,
          etiqueta: 'Lugar',
          valor: 'A domicilio',
        ),
      if (cita.motivo != null && cita.motivo!.isNotEmpty)
        _Dato(
          icono: Icons.notes_outlined,
          etiqueta: 'Motivo',
          valor: cita.motivo!,
        ),
      if (cita.estado == EstadoDeCita.cancelada) _notaCancelada,
    ],
  );
}

/// Aviso común para una cita cancelada, en las dos vistas.
const _notaCancelada = Padding(
  padding: EdgeInsets.only(top: VetcatEspaciado.m),
  child: Text('Esta cita está cancelada.'),
);

class _Encabezado extends StatelessWidget {
  const _Encabezado({
    required this.inicio,
    required this.fin,
    required this.estado,
    required this.deCliente,
  });

  final DateTime inicio;
  final DateTime fin;
  final EstadoDeCita estado;
  final bool deCliente;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final (etiqueta, color) = _estado(estado, deCliente: deCliente);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_fecha(inicio), style: textos.titleMedium),
        const SizedBox(height: VetcatEspaciado.xs),
        Text('${_hora(inicio)} – ${_hora(fin)}', style: textos.headlineSmall),
        const SizedBox(height: VetcatEspaciado.s),
        Chip(
          label: Text(etiqueta),
          backgroundColor: color,
          labelStyle: const TextStyle(color: VetcatColores.sobreEstado),
          side: BorderSide.none,
        ),
      ],
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({
    required this.icono,
    required this.etiqueta,
    required this.valor,
  });

  final IconData icono;
  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: VetcatEspaciado.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 20, color: VetcatColores.textoSecundario),
          const SizedBox(width: VetcatEspaciado.s),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  etiqueta,
                  style: textos.labelSmall?.copyWith(
                    color: VetcatColores.textoSecundario,
                  ),
                ),
                Text(valor, style: textos.bodyLarge),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
