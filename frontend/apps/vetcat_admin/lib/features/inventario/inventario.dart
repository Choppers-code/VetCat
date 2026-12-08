import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_inventario.dart';
import '../../datos/proveedores.dart';
import '../../sesion/controlador_de_sesion.dart';
import '../comunes.dart';

const _sinFuncion =
    'La función de inventario no está incluida en el plan de esta clínica.';

/// Inventario de la clínica (INV-001 a INV-009), solo si el plan lo incluye
/// (PLA-004). El backend vuelve a decidir en cada petición.
class PantallaDeInventario extends ConsumerWidget {
  const PantallaDeInventario({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(sesionProvider);
    if (estado is! ConSesion) return const SizedBox.shrink();
    final admin = estado.esAdminDeClinica;
    if (!admin && !estado.esRecepcionistaDeClinica) {
      return _aviso(
        context,
        'No tienes permiso',
        'El inventario es del administrador de la clínica y de recepción.',
      );
    }
    final plan = admin ? ref.watch(miPlanProvider).value : null;
    final enPlan = admin
        ? plan?.funciones.contains('inventario') ?? true
        : estado.funciones.contains('inventario');
    if (!enPlan) {
      return _aviso(context, 'Inventario no disponible', _sinFuncion);
    }
    return _Inventario(puedeConsultar: admin);
  }
}

Widget _aviso(BuildContext context, String titulo, String texto) => Center(
  child: Padding(
    padding: const EdgeInsets.all(VetcatEspaciado.l),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: VetcatEspaciado.s,
      children: [
        Text(
          titulo,
          style: Theme.of(context).textTheme.headlineMedium,
          textAlign: TextAlign.center,
        ),
        Text(texto, textAlign: TextAlign.center),
      ],
    ),
  ),
);

String? _enteroPositivo(String? texto) {
  final valor = int.tryParse((texto ?? '').trim());
  return valor == null || valor <= 0
      ? 'Escribe un entero mayor que cero'
      : null;
}

String? _enteroNoNegativo(String? texto) {
  final valor = int.tryParse((texto ?? '').trim());
  return valor == null || valor < 0
      ? 'Escribe un entero mayor o igual que cero'
      : null;
}

String? _enteroDistintoDeCero(String? texto) {
  final valor = int.tryParse((texto ?? '').trim());
  return valor == null || valor == 0
      ? 'Escribe un entero distinto de cero'
      : null;
}

Widget _campo(
  TextEditingController controller,
  String etiqueta, {
  String? pista,
  String? ayuda,
  TextInputType? teclado,
  String? Function(String?)? validador,
}) => TextFormField(
  controller: controller,
  keyboardType: teclado,
  decoration: InputDecoration(
    labelText: etiqueta,
    hintText: pista,
    helperText: ayuda,
  ),
  validator: validador,
);

String _fechaHora(String iso) {
  final fecha = fechaCorta(iso);
  final partes = iso.split('T');
  return partes.length < 2 || partes[1].length < 5
      ? fecha
      : '$fecha ${partes[1].substring(0, 5)}';
}

class _Inventario extends ConsumerStatefulWidget {
  const _Inventario({required this.puedeConsultar});

  /// El administrador consulta; la recepción solo registra entradas.
  final bool puedeConsultar;

  @override
  ConsumerState<_Inventario> createState() => _InventarioState();
}

enum _Vista { producto, nuevo, alertas }

class _InventarioState extends ConsumerState<_Inventario> {
  _Vista _vista = _Vista.producto;
  int? _productoId;

  @override
  Widget build(BuildContext context) {
    if (!widget.puedeConsultar) {
      return Padding(
        padding: const EdgeInsets.all(VetcatEspaciado.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Inventario',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: VetcatEspaciado.s),
            const Text(
              'Registra entradas de stock. La consulta de existencias es del '
              'administrador.',
            ),
            const SizedBox(height: VetcatEspaciado.m),
            Expanded(
              child: SingleChildScrollView(
                child: _FormularioDeEntrada(
                  alTerminar: () => invalidarInventario(ref),
                ),
              ),
            ),
          ],
        ),
      );
    }
    final productos = ref.watch(productosDeInventarioProvider);
    final conceptos =
        ref.watch(conceptosDeCajaProvider).value ?? const <ConceptoDeCaja>[];
    final lista = productos.value ?? const <ProductoDeInventario>[];
    return Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: VetcatEspaciado.s,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Inventario',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              TextButton.icon(
                onPressed: () => setState(
                  () => _vista = _vista == _Vista.alertas
                      ? _Vista.producto
                      : _Vista.alertas,
                ),
                icon: const Icon(Icons.notifications_outlined),
                label: Text(
                  _vista == _Vista.alertas ? 'Cerrar alertas' : 'Alertas',
                ),
              ),
              FilledButton.icon(
                onPressed: () => setState(() => _vista = _Vista.nuevo),
                icon: const Icon(Icons.add),
                label: const Text('Controlar producto'),
              ),
            ],
          ),
          const SizedBox(height: VetcatEspaciado.m),
          Expanded(
            child: _vista == _Vista.alertas
                ? const _Alertas()
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 2,
                        child: _Lista(
                          productos: productos,
                          conceptos: conceptos,
                          seleccionado: _productoId,
                          alElegir: (id) => setState(() {
                            _productoId = id;
                            _vista = _Vista.producto;
                          }),
                        ),
                      ),
                      const VerticalDivider(width: VetcatEspaciado.l),
                      Expanded(
                        flex: 3,
                        child: _vista == _Vista.nuevo
                            ? SingleChildScrollView(
                                child: _FormularioDeConfiguracion(
                                  conceptos: conceptos,
                                  yaControlados: {
                                    for (final producto in lista)
                                      producto.productoId,
                                  },
                                  alTerminar: () {
                                    setState(() => _vista = _Vista.producto);
                                    invalidarInventario(ref);
                                  },
                                ),
                              )
                            : _detalle(lista, conceptos),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _detalle(
    List<ProductoDeInventario> lista,
    List<ConceptoDeCaja> conceptos,
  ) {
    final producto = lista
        .where((producto) => producto.productoId == _productoId)
        .firstOrNull;
    if (producto == null) {
      return const Text(
        'Elige un producto para entrar mercancía, ajustar su stock o ver su '
        'historial.',
      );
    }
    return _DetalleDeProducto(
      producto: producto,
      nombre: nombreDeProducto(conceptos, producto.productoId),
    );
  }
}

class _Lista extends ConsumerWidget {
  const _Lista({
    required this.productos,
    required this.conceptos,
    required this.seleccionado,
    required this.alElegir,
  });

  final AsyncValue<List<ProductoDeInventario>> productos;
  final List<ConceptoDeCaja> conceptos;
  final int? seleccionado;
  final ValueChanged<int> alElegir;

  @override
  Widget build(BuildContext context, WidgetRef ref) => productos.when(
    loading: () => const Center(child: CircularProgressIndicator()),
    error: (error, _) => VetcatMensaje(
      mensajeDeError(error),
      alReintentar: () => ref.invalidate(productosDeInventarioProvider),
    ),
    data: (lista) => lista.isEmpty
        ? const Text('Aún no hay productos controlados.')
        : ListView.separated(
            itemCount: lista.length,
            separatorBuilder: (_, _) =>
                const SizedBox(height: VetcatEspaciado.s),
            itemBuilder: (_, indice) {
              final producto = lista[indice];
              return Card(
                child: ListTile(
                  selected: producto.productoId == seleccionado,
                  title: Text(nombreDeProducto(conceptos, producto.productoId)),
                  subtitle: Text(
                    'Existencia: '
                    '${conUnidad(producto.existencia, producto.unidad)} · '
                    'Mínimo: '
                    '${conUnidad(producto.stockMinimo, producto.unidad)}',
                  ),
                  trailing: producto.stockBajo
                      ? const EtiquetaDeEstado(
                          'Stock bajo',
                          tono: TonoDeEstado.malo,
                        )
                      : null,
                  onTap: () => alElegir(producto.productoId),
                ),
              );
            },
          ),
  );
}

class _DetalleDeProducto extends ConsumerWidget {
  const _DetalleDeProducto({required this.producto, required this.nombre});

  final ProductoDeInventario producto;
  final String nombre;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(nombre, style: Theme.of(context).textTheme.titleMedium),
        Text(
          'Existencia: ${conUnidad(producto.existencia, producto.unidad)} · '
          'Mínimo: ${conUnidad(producto.stockMinimo, producto.unidad)} · '
          '${producto.tieneCaducidad ? 'Con caducidad' : 'Sin caducidad'}',
        ),
        const Divider(height: VetcatEspaciado.l),
        _FormularioDeEntrada(
          producto: producto,
          alTerminar: () => invalidarInventario(ref),
        ),
        const Divider(height: VetcatEspaciado.l),
        _FormularioDeAjuste(
          producto: producto,
          alTerminar: () => invalidarInventario(ref),
        ),
        const Divider(height: VetcatEspaciado.l),
        Text('Historial', style: Theme.of(context).textTheme.titleMedium),
        SizedBox(height: 240, child: _Historial(producto: producto)),
      ],
    ),
  );
}

class _FormularioDeEntrada extends ConsumerStatefulWidget {
  const _FormularioDeEntrada({this.producto, required this.alTerminar});

  final ProductoDeInventario? producto;
  final VoidCallback alTerminar;

  @override
  ConsumerState<_FormularioDeEntrada> createState() =>
      _FormularioDeEntradaState();
}

class _FormularioDeEntradaState extends ConsumerState<_FormularioDeEntrada> {
  final _formulario = GlobalKey<FormState>();
  final _cantidad = TextEditingController();
  final _caducidad = TextEditingController();
  int? _productoId;
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _cantidad.dispose();
    _caducidad.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) return;
    final id = widget.producto?.productoId ?? _productoId;
    if (id == null) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await ref
          .read(repositorioDeInventarioProvider)
          .registrarEntrada(
            id,
            cantidad: int.parse(_cantidad.text.trim()),
            fechaCaducidad: _caducidad.text.trim(),
          );
      _cantidad.clear();
      _caducidad.clear();
      widget.alTerminar();
      if (mounted) setState(() => _guardando = false);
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
    final conceptos = widget.producto == null
        ? ref.watch(conceptosDeCajaProvider)
        : null;
    final opciones = [
      for (final concepto in conceptos?.value ?? const <ConceptoDeCaja>[])
        if (concepto.esProducto) concepto,
    ];
    final caduca = widget.producto?.tieneCaducidad;
    if (conceptos != null && conceptos.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (conceptos?.error != null) {
      return VetcatMensaje(
        mensajeDeError(conceptos!.error!),
        alReintentar: () => ref.invalidate(conceptosDeCajaProvider),
      );
    }
    return Form(
      key: _formulario,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: VetcatEspaciado.s,
        children: [
          Text(
            'Registrar entrada',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (widget.producto == null)
            DropdownButtonFormField<int>(
              isExpanded: true,
              initialValue: _productoId,
              decoration: const InputDecoration(labelText: 'Producto'),
              items: [
                for (final concepto in opciones)
                  DropdownMenuItem(
                    value: concepto.id,
                    child: Text(concepto.nombre),
                  ),
              ],
              onChanged: _guardando
                  ? null
                  : (valor) => setState(() => _productoId = valor),
              validator: (valor) => valor == null ? 'Elige un producto' : null,
            ),
          _campo(
            _cantidad,
            'Cantidad',
            teclado: TextInputType.number,
            validador: _enteroPositivo,
          ),
          if (caduca != false)
            _campo(
              _caducidad,
              'Fecha de caducidad',
              pista: 'AAAA-MM-DD',
              ayuda: caduca == true
                  ? 'Obligatoria: este producto caduca.'
                  : 'Solo si el producto caduca.',
              validador: (texto) {
                final valor = (texto ?? '').trim();
                if (valor.isEmpty) {
                  return caduca == true
                      ? 'Escribe la fecha de caducidad'
                      : null;
                }
                final fecha = DateTime.tryParse(valor);
                if (fecha == null) return 'Usa el formato AAAA-MM-DD';
                return fecha.isBefore(DateUtils.dateOnly(DateTime.now()))
                    ? 'La fecha no puede ser pasada'
                    : null;
              },
            ),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              onPressed: _guardando ? null : _guardar,
              child: Text(_guardando ? 'Registrando…' : 'Registrar entrada'),
            ),
          ),
        ],
      ),
    );
  }
}

class _FormularioDeAjuste extends ConsumerStatefulWidget {
  const _FormularioDeAjuste({required this.producto, required this.alTerminar});

  final ProductoDeInventario producto;
  final VoidCallback alTerminar;

  @override
  ConsumerState<_FormularioDeAjuste> createState() =>
      _FormularioDeAjusteState();
}

class _FormularioDeAjusteState extends ConsumerState<_FormularioDeAjuste> {
  static const _motivos = ['Conteo físico', 'Merma', 'Caducidad', 'Otro'];

  final _formulario = GlobalKey<FormState>();
  final _cantidad = TextEditingController();
  final _otro = TextEditingController();
  String _motivo = _motivos.first;
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _cantidad.dispose();
    _otro.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await ref
          .read(repositorioDeInventarioProvider)
          .ajustar(
            widget.producto.productoId,
            cantidad: int.parse(_cantidad.text.trim()),
            motivo: _motivo == 'Otro' ? _otro.text.trim() : _motivo,
          );
      _cantidad.clear();
      _otro.clear();
      widget.alTerminar();
      if (mounted) setState(() => _guardando = false);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = mensajeDeError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _formulario,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: VetcatEspaciado.s,
      children: [
        Text('Ajustar stock', style: Theme.of(context).textTheme.titleMedium),
        Text(
          'Positivo suma, negativo resta. Existencia actual: '
          '${conUnidad(widget.producto.existencia, widget.producto.unidad)}.',
        ),
        _campo(
          _cantidad,
          'Cantidad (+/-)',
          teclado: const TextInputType.numberWithOptions(signed: true),
          validador: _enteroDistintoDeCero,
        ),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: _motivo,
          decoration: const InputDecoration(labelText: 'Motivo'),
          items: [
            for (final motivo in _motivos)
              DropdownMenuItem(value: motivo, child: Text(motivo)),
          ],
          onChanged: (valor) =>
              setState(() => _motivo = valor ?? _motivos.first),
        ),
        if (_motivo == 'Otro')
          _campo(
            _otro,
            'Motivo del ajuste',
            validador: (texto) =>
                (texto ?? '').trim().isEmpty ? 'Escribe el motivo' : null,
          ),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonal(
            onPressed: _guardando ? null : _guardar,
            child: Text(_guardando ? 'Guardando…' : 'Guardar ajuste'),
          ),
        ),
      ],
    ),
  );
}

class _Historial extends ConsumerWidget {
  const _Historial({required this.producto});

  final ProductoDeInventario producto;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final movimientos = ref.watch(
      movimientosDeProductoProvider(producto.productoId),
    );
    return movimientos.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => VetcatMensaje(
        mensajeDeError(error),
        alReintentar: () =>
            ref.invalidate(movimientosDeProductoProvider(producto.productoId)),
      ),
      data: (lista) => lista.isEmpty
          ? const Text('Sin movimientos todavía.')
          : ListView.separated(
              itemCount: lista.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, indice) {
                final movimiento = lista[indice];
                final signo = movimiento.cantidad > 0 ? '+' : '';
                final detalles = [
                  _fechaHora(movimiento.ocurridoEn),
                  'Saldo: '
                      '${conUnidad(movimiento.saldo, producto.unidad)}',
                  'Autor: ${movimiento.autor}',
                  if ((movimiento.motivo ?? '').isNotEmpty)
                    'Motivo: ${movimiento.motivo}',
                ];
                return ListTile(
                  dense: true,
                  title: Text(
                    '${movimiento.tipoLegible} · $signo'
                    '${conUnidad(movimiento.cantidad, producto.unidad)}',
                  ),
                  subtitle: Text(detalles.join(' · ')),
                );
              },
            ),
    );
  }
}

class _Alertas extends ConsumerWidget {
  const _Alertas();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stock = ref.watch(stockBajoProvider);
    final caducidades = ref.watch(caducidadesProvider);
    final productos =
        ref.watch(productosDeInventarioProvider).value ??
        const <ProductoDeInventario>[];
    final conceptos =
        ref.watch(conceptosDeCajaProvider).value ?? const <ConceptoDeCaja>[];
    final unidades = {
      for (final producto in productos) producto.productoId: producto.unidad,
    };
    String unidad(int id) => unidades[id] ?? '';
    return ListView(
      children: [
        Text('Stock bajo', style: Theme.of(context).textTheme.titleMedium),
        stock.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => VetcatMensaje(
            mensajeDeError(error),
            alReintentar: () => ref.invalidate(stockBajoProvider),
          ),
          data: (lista) => lista.isEmpty
              ? const Text('No hay productos en o bajo su mínimo.')
              : Column(
                  children: [
                    for (final alerta in lista)
                      ListTile(
                        leading: const Icon(Icons.warning_amber),
                        title: Text(
                          nombreDeProducto(conceptos, alerta.productoId),
                        ),
                        subtitle: Text(
                          'Existencia: '
                          '${conUnidad(alerta.existencia, unidad(alerta.productoId))} · '
                          'Mínimo: '
                          '${conUnidad(alerta.stockMinimo, unidad(alerta.productoId))}',
                        ),
                      ),
                  ],
                ),
        ),
        const Divider(height: VetcatEspaciado.l),
        Text('Caducidades', style: Theme.of(context).textTheme.titleMedium),
        caducidades.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => VetcatMensaje(
            mensajeDeError(error),
            alReintentar: () => ref.invalidate(caducidadesProvider),
          ),
          data: (lista) {
            final caducadas = [
              for (final alerta in lista)
                if (alerta.caducada) alerta,
            ];
            final proximas = [
              for (final alerta in lista)
                if (!alerta.caducada) alerta,
            ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (lista.isEmpty)
                  const Text('No hay entradas caducadas ni por caducar.'),
                if (caducadas.isNotEmpty) const Text('Caducadas'),
                for (final alerta in caducadas)
                  _FilaDeCaducidad(
                    alerta: alerta,
                    nombre: nombreDeProducto(conceptos, alerta.productoId),
                    unidad: unidad(alerta.productoId),
                    alRetirar: () => _retirar(context, ref, alerta),
                  ),
                if (proximas.isNotEmpty) const Text('Por caducar (30 días)'),
                for (final alerta in proximas)
                  _FilaDeCaducidad(
                    alerta: alerta,
                    nombre: nombreDeProducto(conceptos, alerta.productoId),
                    unidad: unidad(alerta.productoId),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _retirar(
    BuildContext context,
    WidgetRef ref,
    AlertaDeCaducidad alerta,
  ) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: const Text('Retirar entrada caducada'),
        content: const Text(
          'Se retirarán sus existencias y se registrará una merma.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogo).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogo).pop(true),
            child: const Text('Retirar existencias'),
          ),
        ],
      ),
    );
    if (confirmado != true) return;
    try {
      await ref
          .read(repositorioDeInventarioProvider)
          .retirarEntrada(alerta.entradaId);
      invalidarInventario(ref);
    } on Object catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(mensajeDeError(error))));
    }
  }
}

class _FilaDeCaducidad extends StatelessWidget {
  const _FilaDeCaducidad({
    required this.alerta,
    required this.nombre,
    required this.unidad,
    this.alRetirar,
  });

  final AlertaDeCaducidad alerta;
  final String nombre;
  final String unidad;
  final VoidCallback? alRetirar;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(nombre),
    subtitle: Text(
      '${conUnidad(alerta.restante, unidad)} · Caduca: '
      '${fechaCorta(alerta.fechaCaducidad)} · ${alerta.estado}',
    ),
    trailing: alRetirar == null
        ? null
        : SizedBox(
            width: 140,
            child: FilledButton.tonal(
              onPressed: alRetirar,
              child: const Text('Retirar'),
            ),
          ),
  );
}

class _FormularioDeConfiguracion extends ConsumerStatefulWidget {
  const _FormularioDeConfiguracion({
    required this.conceptos,
    required this.yaControlados,
    required this.alTerminar,
  });

  final List<ConceptoDeCaja> conceptos;
  final Set<int> yaControlados;
  final VoidCallback alTerminar;

  @override
  ConsumerState<_FormularioDeConfiguracion> createState() =>
      _FormularioDeConfiguracionState();
}

class _FormularioDeConfiguracionState
    extends ConsumerState<_FormularioDeConfiguracion> {
  final _formulario = GlobalKey<FormState>();
  final _unidad = TextEditingController();
  final _minimo = TextEditingController(text: '0');
  int? _conceptoId;
  bool _caduca = false;
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _unidad.dispose();
    _minimo.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) return;
    final id = _conceptoId;
    if (id == null) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await ref
          .read(repositorioDeInventarioProvider)
          .configurarProducto(
            id,
            unidad: _unidad.text.trim(),
            stockMinimo: int.parse(_minimo.text.trim()),
            tieneCaducidad: _caduca,
          );
      widget.alTerminar();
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
    final disponibles = [
      for (final concepto in widget.conceptos)
        if (concepto.esProducto && !widget.yaControlados.contains(concepto.id))
          concepto,
    ];
    return Form(
      key: _formulario,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: VetcatEspaciado.s,
        children: [
          Text(
            'Controlar producto',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (disponibles.isEmpty)
            const Text('No hay productos del catálogo sin controlar.')
          else
            DropdownButtonFormField<int>(
              isExpanded: true,
              initialValue: _conceptoId,
              decoration: const InputDecoration(
                labelText: 'Producto del catálogo',
              ),
              items: [
                for (final concepto in disponibles)
                  DropdownMenuItem(
                    value: concepto.id,
                    child: Text(concepto.nombre),
                  ),
              ],
              onChanged: (valor) => setState(() => _conceptoId = valor),
              validator: (valor) => valor == null ? 'Elige un producto' : null,
            ),
          _campo(
            _unidad,
            'Unidad',
            pista: 'pieza, caja, ml…',
            validador: (texto) =>
                (texto ?? '').trim().isEmpty ? 'Escribe la unidad' : null,
          ),
          _campo(
            _minimo,
            'Stock mínimo',
            teclado: TextInputType.number,
            validador: _enteroNoNegativo,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Tiene caducidad'),
            subtitle: const Text('Sus entradas pedirán fecha.'),
            value: _caduca,
            onChanged: (valor) => setState(() => _caduca = valor),
          ),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              onPressed: _guardando ? null : _guardar,
              child: Text(_guardando ? 'Guardando…' : 'Guardar producto'),
            ),
          ),
        ],
      ),
    );
  }
}
