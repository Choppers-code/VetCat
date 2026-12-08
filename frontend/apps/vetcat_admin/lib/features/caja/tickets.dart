import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_caja.dart';
import '../../datos/proveedores.dart';
import '../comunes.dart';
import 'descarga.dart';

/// Tickets de venta interna (FAC-002 a FAC-005 y FAC-008): listado con total,
/// alta de borrador y detalle para cobrar, descartar o imprimir.
class PestanaDeTickets extends ConsumerWidget {
  const PestanaDeTickets({super.key});

  Future<void> _abrirDetalle(
    BuildContext context,
    WidgetRef ref,
    int id,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (_) => DialogoTicketDetalle(ticketId: id),
    );
    ref.invalidate(ticketsDeCajaProvider);
  }

  Future<void> _nuevoTicket(BuildContext context, WidgetRef ref) async {
    final guardado = await showDialog<bool>(
      context: context,
      builder: (_) => const DialogoTicket(),
    );
    if (guardado == true) ref.invalidate(ticketsDeCajaProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tickets = ref.watch(ticketsDeCajaProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('Comprobantes internos de venta en efectivo.'),
            ),
            Flexible(
              child: FilledButton.icon(
                onPressed: () => _nuevoTicket(context, ref),
                icon: const Icon(Icons.add),
                label: const Text('Nuevo ticket'),
              ),
            ),
          ],
        ),
        const SizedBox(height: VetcatEspaciado.m),
        Expanded(
          child: tickets.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => VetcatMensaje(
              mensajeDeError(error),
              alReintentar: () => ref.invalidate(ticketsDeCajaProvider),
            ),
            data: (listado) => Column(
              children: [
                Expanded(
                  child: listado.tickets.isEmpty
                      ? const Center(child: Text('Aún no hay tickets.'))
                      : ListView.separated(
                          itemCount: listado.tickets.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: VetcatEspaciado.s),
                          itemBuilder: (_, indice) {
                            final ticket = listado.tickets[indice];
                            return Card(
                              child: ListTile(
                                onTap: () =>
                                    _abrirDetalle(context, ref, ticket.id),
                                title: Row(
                                  children: [
                                    Expanded(child: Text(ticket.nombreCorto)),
                                    EtiquetaDeEstado(
                                      nombreDeEstadoDeTicket(ticket.estado),
                                      tono: _tono(ticket.estado),
                                    ),
                                  ],
                                ),
                                subtitle: Text(
                                  [
                                    fechaYHora(ticket.creadoEn),
                                    if (ticket.propietarioId != null)
                                      'Propietario #${ticket.propietarioId}',
                                  ].join(' · '),
                                ),
                                trailing: Text(
                                  ticket.total.formato,
                                  style: const TextStyle(
                                    fontWeight: VetcatTipografia.pesoEnfasis,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: VetcatEspaciado.s,
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Total del periodo (sin cancelados ni borradores)',
                        ),
                      ),
                      Text(
                        listado.total.formato,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

TonoDeEstado _tono(String estado) => switch (estado) {
  'PAGADO' => TonoDeEstado.bueno,
  'CANCELADO' => TonoDeEstado.malo,
  _ => TonoDeEstado.aviso,
};

/// Alta y edición de un borrador (FAC-002). El precio de cada línea lo pone
/// el backend al copiarlo del concepto.
class DialogoTicket extends ConsumerStatefulWidget {
  const DialogoTicket({this.ticket, super.key});

  final Ticket? ticket;

  @override
  ConsumerState<DialogoTicket> createState() => _DialogoTicketState();
}

class _LineaElegida {
  const _LineaElegida({
    this.conceptoId,
    required this.nombre,
    required this.precio,
    required this.cantidad,
  });

  /// `null` en líneas viejas: se resuelve por nombre contra el catálogo.
  final int? conceptoId;
  final String nombre;
  final Dinero precio;
  final int cantidad;

  Dinero get subtotal => precio.por(cantidad);
}

class _DialogoTicketState extends ConsumerState<DialogoTicket> {
  late final List<_LineaElegida> _lineas;
  final _propietario = TextEditingController();
  final _mascota = TextEditingController();
  final _consulta = TextEditingController();
  final _cantidad = TextEditingController(text: '1');
  Concepto? _concepto;
  bool _guardando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final ticket = widget.ticket;
    _lineas = [
      for (final linea in ticket?.lineas ?? const <LineaDeTicket>[])
        _LineaElegida(
          nombre: linea.nombre,
          precio: linea.precioUnitario,
          cantidad: linea.cantidad,
        ),
    ];
    _propietario.text = ticket?.propietarioId?.toString() ?? '';
    _mascota.text = ticket?.mascotaId?.toString() ?? '';
    _consulta.text = ticket?.consultaId?.toString() ?? '';
  }

  @override
  void dispose() {
    _propietario.dispose();
    _mascota.dispose();
    _consulta.dispose();
    _cantidad.dispose();
    super.dispose();
  }

  Dinero get _total => _lineas.fold(
    const Dinero.centavos(0),
    (suma, linea) => suma + linea.subtotal,
  );

  void _agregar() {
    final concepto = _concepto;
    final cantidad = int.tryParse(_cantidad.text.trim());
    if (concepto == null || cantidad == null || cantidad < 1) {
      setState(
        () => _error = 'Elige un concepto y una cantidad mayor que cero.',
      );
      return;
    }
    setState(() {
      _error = null;
      _lineas.add(
        _LineaElegida(
          conceptoId: concepto.id,
          nombre: concepto.nombre,
          precio: concepto.precio,
          cantidad: cantidad,
        ),
      );
      _cantidad.text = '1';
    });
  }

  Future<void> _guardar() async {
    if (_lineas.isEmpty) {
      setState(() => _error = 'Un ticket necesita al menos una línea.');
      return;
    }
    final leido = ref.read(conceptosDeCajaProvider(true));
    final catalogo = leido is AsyncData<List<Concepto>> ? leido.value : null;
    final lineas = <LineaDeTicketRequest>[];
    for (final linea in _lineas) {
      final coincidencias = catalogo?.where(
        (concepto) =>
            concepto.nombre.toLowerCase() == linea.nombre.toLowerCase(),
      );
      final id =
          linea.conceptoId ??
          (coincidencias == null || coincidencias.isEmpty
              ? null
              : coincidencias.first.id);
      if (id == null) {
        setState(
          () => _error =
              'El concepto «${linea.nombre}» ya no existe; quita esa línea.',
        );
        return;
      }
      lineas.add(
        LineaDeTicketRequest(conceptoId: id, cantidad: linea.cantidad),
      );
    }
    final peticion = TicketRequest(
      lineas: lineas,
      propietarioId: int.tryParse(_propietario.text.trim()),
      mascotaId: int.tryParse(_mascota.text.trim()),
      consultaId: int.tryParse(_consulta.text.trim()),
    );
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      final repositorio = ref.read(repositorioDeCajaProvider);
      if (widget.ticket == null) {
        await repositorio.abrirTicket(peticion);
      } else {
        await repositorio.editarTicket(widget.ticket!.id, peticion);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = mensajeDeError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalogo = ref.watch(conceptosDeCajaProvider(widget.ticket != null));
    return AlertDialog(
      title: Text(widget.ticket == null ? 'Nuevo ticket' : 'Editar borrador'),
      content: SizedBox(
        width: 720,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              catalogo.when(
                loading: () => const LinearProgressIndicator(),
                error: (error, _) => VetcatMensaje(mensajeDeError(error)),
                data: (lista) => Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: _concepto?.id,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Concepto',
                        ),
                        items: [
                          for (final concepto in lista.where((c) => c.activo))
                            DropdownMenuItem(
                              value: concepto.id,
                              child: Text(
                                '${concepto.nombre} · ${concepto.precio.formato}',
                              ),
                            ),
                        ],
                        onChanged: (id) => setState(() {
                          final elegidos = lista.where(
                            (concepto) => concepto.id == id,
                          );
                          _concepto = elegidos.isEmpty ? null : elegidos.first;
                        }),
                      ),
                    ),
                    const SizedBox(width: VetcatEspaciado.s),
                    SizedBox(
                      width: 100,
                      child: TextField(
                        controller: _cantidad,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Cantidad',
                        ),
                      ),
                    ),
                    const SizedBox(width: VetcatEspaciado.s),
                    Flexible(
                      child: FilledButton.tonal(
                        onPressed: _agregar,
                        child: const Text('Agregar'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: VetcatEspaciado.m),
              if (_lineas.isEmpty)
                const Text('Aún no hay líneas.')
              else
                for (var i = 0; i < _lineas.length; i++)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(_lineas[i].nombre),
                    subtitle: Text(
                      '${_lineas[i].cantidad} × ${_lineas[i].precio.formato}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _lineas[i].subtotal.formato,
                          style: const TextStyle(
                            fontWeight: VetcatTipografia.pesoEnfasis,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Quitar línea',
                          onPressed: () => setState(() => _lineas.removeAt(i)),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  ),
              const Divider(),
              Row(
                children: [
                  const Expanded(child: Text('Total')),
                  Text(
                    _total.formato,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
              const SizedBox(height: VetcatEspaciado.m),
              Text(
                'Enlaces opcionales: un ticket de mostrador no lleva ninguno. '
                'Con consulta, la mascota y el propietario salen de ella.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: VetcatEspaciado.s),
              Row(
                children: [
                  Expanded(child: _campoId(_propietario, 'Propietario (id)')),
                  const SizedBox(width: VetcatEspaciado.s),
                  Expanded(child: _campoId(_mascota, 'Mascota (id)')),
                  const SizedBox(width: VetcatEspaciado.s),
                  Expanded(child: _campoId(_consulta, 'Consulta (id)')),
                ],
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: VetcatEspaciado.s),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        SizedBox(
          width: 170,
          child: FilledButton(
            onPressed: _guardando ? null : _guardar,
            child: Text(_guardando ? 'Guardando…' : 'Guardar borrador'),
          ),
        ),
      ],
    );
  }

  Widget _campoId(TextEditingController controlador, String etiqueta) =>
      TextField(
        controller: controlador,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: etiqueta),
      );
}

/// Detalle de un ticket: líneas, cobro en efectivo con cambio y comprobante
/// (FAC-003 a FAC-005).
class DialogoTicketDetalle extends ConsumerStatefulWidget {
  const DialogoTicketDetalle({required this.ticketId, super.key});

  final int ticketId;

  @override
  ConsumerState<DialogoTicketDetalle> createState() =>
      _DialogoTicketDetalleState();
}

class _DialogoTicketDetalleState extends ConsumerState<DialogoTicketDetalle> {
  final _efectivo = TextEditingController();
  bool _trabajando = false;
  String? _error;

  @override
  void dispose() {
    _efectivo.dispose();
    super.dispose();
  }

  Future<bool> _ejecutar(
    Future<void> Function() accion, {
    String? aviso,
    bool cerrar = false,
  }) async {
    setState(() {
      _trabajando = true;
      _error = null;
    });
    try {
      await accion();
      if (!mounted) return false;
      ref.invalidate(ticketDeCajaProvider(widget.ticketId));
      if (cerrar) {
        Navigator.of(context).pop();
        return true;
      }
      setState(() => _trabajando = false);
      if (aviso != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(aviso)));
      }
      return true;
    } on Object catch (error) {
      if (!mounted) return false;
      setState(() {
        _trabajando = false;
        _error = mensajeDeError(error);
      });
      return false;
    }
  }

  Future<void> _cobrar(Ticket ticket) async {
    final recibido = Dinero.intentar(_efectivo.text);
    if (recibido == null || recibido.compareTo(ticket.total) < 0) {
      setState(() => _error = 'El efectivo no cubre el total.');
      return;
    }
    final cobrado = await _ejecutar(
      () =>
          ref.read(repositorioDeCajaProvider).cobrarTicket(ticket.id, recibido),
      aviso: 'Ticket cobrado en efectivo.',
    );
    if (cobrado) _efectivo.clear();
  }

  Future<void> _descartar(Ticket ticket) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Descartar borrador'),
        content: Text('Se borrará el ${ticket.nombreCorto} y sus líneas.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Descartar'),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;
    await _ejecutar(
      () => ref.read(repositorioDeCajaProvider).descartarTicket(ticket.id),
      cerrar: true,
    );
  }

  Future<void> _descargar(Ticket ticket) async {
    await _ejecutar(() async {
      final bytes = await ref
          .read(repositorioDeCajaProvider)
          .comprobante(ticket.id);
      descargarArchivo(bytes, 'comprobante-${ticket.folio ?? ticket.id}.pdf');
    }, aviso: 'Comprobante descargado.');
  }

  @override
  Widget build(BuildContext context) {
    final ticket = ref.watch(ticketDeCajaProvider(widget.ticketId));
    return AlertDialog(
      title: const Text('Ticket'),
      content: SizedBox(
        width: 680,
        child: ticket.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => VetcatMensaje(
            mensajeDeError(error),
            alReintentar: () =>
                ref.invalidate(ticketDeCajaProvider(widget.ticketId)),
          ),
          data: (ficha) => SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        ficha.nombreCorto,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    EtiquetaDeEstado(
                      nombreDeEstadoDeTicket(ficha.estado),
                      tono: _tono(ficha.estado),
                    ),
                  ],
                ),
                if (ficha.propietarioId != null)
                  Text('Propietario #${ficha.propietarioId}'),
                if (ficha.mascotaId != null)
                  Text('Mascota #${ficha.mascotaId}'),
                if (ficha.consultaId != null)
                  Text('Consulta #${ficha.consultaId}'),
                const Divider(),
                for (final linea in ficha.lineas)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(linea.nombre),
                    subtitle: Text(
                      '${linea.cantidad} × ${linea.precioUnitario.formato}',
                    ),
                    trailing: Text(linea.subtotal.formato),
                  ),
                const Divider(),
                Row(
                  children: [
                    const Expanded(child: Text('Total')),
                    Text(
                      ficha.total.formato,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
                const Text('Comprobante interno, no es factura.'),
                if (ficha.recibido != null)
                  Text('Recibido: ${ficha.recibido!.formato}'),
                if (ficha.cambio != null)
                  Text(
                    'Cambio: ${ficha.cambio!.formato}',
                    style: const TextStyle(
                      fontWeight: VetcatTipografia.pesoEnfasis,
                    ),
                  ),
                if (ficha.estado == 'BORRADOR') ...[
                  const SizedBox(height: VetcatEspaciado.m),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _efectivo,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Efectivo recibido',
                            prefixText: '\$ ',
                          ),
                        ),
                      ),
                      const SizedBox(width: VetcatEspaciado.m),
                      Flexible(
                        child: FilledButton(
                          onPressed: _trabajando ? null : () => _cobrar(ficha),
                          child: const Text('Cobrar y emitir folio'),
                        ),
                      ),
                    ],
                  ),
                  _AyudaDeEfectivo(
                    recibido: Dinero.intentar(_efectivo.text),
                    total: ficha.total,
                  ),
                  const SizedBox(height: VetcatEspaciado.s),
                  Wrap(
                    spacing: VetcatEspaciado.s,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _trabajando
                            ? null
                            : () async {
                                final guardado = await showDialog<bool>(
                                  context: context,
                                  builder: (_) => DialogoTicket(ticket: ficha),
                                );
                                if (guardado == true && mounted) {
                                  ref.invalidate(
                                    ticketDeCajaProvider(widget.ticketId),
                                  );
                                }
                              },
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Editar'),
                      ),
                      TextButton.icon(
                        onPressed: _trabajando ? null : () => _descartar(ficha),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Descartar'),
                      ),
                    ],
                  ),
                ],
                if (ficha.estado != 'BORRADOR') ...[
                  const SizedBox(height: VetcatEspaciado.m),
                  OutlinedButton.icon(
                    onPressed: _trabajando ? null : () => _descargar(ficha),
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('Comprobante PDF'),
                  ),
                ],
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: VetcatEspaciado.s),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}

class _AyudaDeEfectivo extends StatelessWidget {
  const _AyudaDeEfectivo({required this.recibido, required this.total});

  final Dinero? recibido;
  final Dinero total;

  @override
  Widget build(BuildContext context) {
    final efectivo = recibido;
    if (efectivo == null) {
      return const Text('Escribe el efectivo recibido para ver el cambio.');
    }
    if (efectivo.compareTo(total) < 0) {
      return Text(
        'Faltan ${(total - efectivo).formato} para cubrir el total.',
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      );
    }
    return Text('Cambio: ${(efectivo - total).formato}');
  }
}
