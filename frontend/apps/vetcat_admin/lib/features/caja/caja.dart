import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_caja.dart';
import '../../datos/proveedores.dart';
import '../../sesion/controlador_de_sesion.dart';
import '../comunes.dart';
import 'tickets.dart';

/// Caja de la clínica (FAC-001 a FAC-010): tickets, conceptos y turno.
/// El módulo solo existe si el plan incluye `ventas`; el turno, si incluye
/// `turno_caja` (PLA-004). El backend lo vuelve a verificar en cada petición.
class PantallaDeCaja extends ConsumerWidget {
  const PantallaDeCaja({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(miPlanProvider);
    return Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      child: plan.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => VetcatMensaje(
          mensajeDeError(error),
          alReintentar: () => ref.invalidate(miPlanProvider),
        ),
        data: (ficha) {
          if (!ficha.funciones.contains('ventas')) {
            return const VetcatMensaje(
              'La caja no está incluida en el plan de tu clínica.',
            );
          }
          final conTurno = ficha.funciones.contains('turno_caja');
          return DefaultTabController(
            length: conTurno ? 3 : 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Caja',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                    ),
                    Text(
                      'Efectivo · comprobante interno',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: VetcatEspaciado.s),
                TabBar(
                  isScrollable: true,
                  tabs: [
                    const Tab(text: 'Tickets'),
                    const Tab(text: 'Conceptos'),
                    if (conTurno) const Tab(text: 'Turno de caja'),
                  ],
                ),
                const SizedBox(height: VetcatEspaciado.m),
                Expanded(
                  child: TabBarView(
                    children: [
                      const PestanaDeTickets(),
                      const PestanaDeConceptos(),
                      if (conTurno) const PestanaDeTurnos(),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Catálogo de conceptos (FAC-001): el administrador lo mantiene; recepción
/// solo lo consulta para armar tickets.
class PestanaDeConceptos extends ConsumerStatefulWidget {
  const PestanaDeConceptos({super.key});

  @override
  ConsumerState<PestanaDeConceptos> createState() => _PestanaDeConceptosState();
}

class _PestanaDeConceptosState extends ConsumerState<PestanaDeConceptos> {
  bool _inactivos = false;

  @override
  Widget build(BuildContext context) {
    final sesion = ref.watch(sesionProvider);
    final esAdmin = sesion is ConSesion && sesion.esAdminDeClinica;
    final conceptos = ref.watch(conceptosDeCajaProvider(_inactivos));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('Servicios y productos que se pueden cobrar.'),
            ),
            if (esAdmin)
              Flexible(
                child: FilledButton.icon(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => const DialogoConcepto(),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('Nuevo concepto'),
                ),
              ),
          ],
        ),
        CheckboxListTile(
          value: _inactivos,
          onChanged: (valor) => setState(() => _inactivos = valor ?? false),
          title: const Text('Incluir inactivos'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
        ),
        Expanded(
          child: conceptos.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => VetcatMensaje(
              mensajeDeError(error),
              alReintentar: () =>
                  ref.invalidate(conceptosDeCajaProvider(_inactivos)),
            ),
            data: (lista) => lista.isEmpty
                ? const Center(
                    child: Text('Aún no hay conceptos en el catálogo.'),
                  )
                : ListView.separated(
                    itemCount: lista.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: VetcatEspaciado.s),
                    itemBuilder: (_, indice) {
                      final concepto = lista[indice];
                      return Card(
                        child: ListTile(
                          title: Row(
                            children: [
                              Expanded(child: Text(concepto.nombre)),
                              EtiquetaDeEstado(
                                concepto.activo ? 'Activo' : 'Inactivo',
                                tono: concepto.activo
                                    ? TonoDeEstado.bueno
                                    : TonoDeEstado.neutro,
                              ),
                            ],
                          ),
                          subtitle: Text(
                            '${concepto.tipoVisible} · ${concepto.precio.formato}',
                          ),
                          trailing: esAdmin
                              ? IconButton(
                                  tooltip: 'Editar concepto',
                                  onPressed: () => showDialog<void>(
                                    context: context,
                                    builder: (_) =>
                                        DialogoConcepto(concepto: concepto),
                                  ),
                                  icon: const Icon(Icons.edit_outlined),
                                )
                              : null,
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

/// Alta y edición de un concepto. Un concepto con ventas se desactiva, no se
/// borra (FAC-001): la desactivación es el interruptor «Activo».
class DialogoConcepto extends ConsumerStatefulWidget {
  const DialogoConcepto({this.concepto, super.key});

  final Concepto? concepto;

  @override
  ConsumerState<DialogoConcepto> createState() => _DialogoConceptoState();
}

class _DialogoConceptoState extends ConsumerState<DialogoConcepto> {
  final _formulario = GlobalKey<FormState>();
  late final TextEditingController _nombre;
  late final TextEditingController _precio;
  late String _tipo;
  late bool _activo;
  bool _guardando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final concepto = widget.concepto;
    _nombre = TextEditingController(text: concepto?.nombre ?? '');
    _precio = TextEditingController(text: concepto?.precio.texto ?? '');
    _tipo = concepto?.tipo ?? 'SERVICIO';
    _activo = concepto?.activo ?? true;
  }

  @override
  void dispose() {
    _nombre.dispose();
    _precio.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final peticion = ConceptoRequest(
      nombre: _nombre.text.trim(),
      tipo: _tipo,
      precio: Dinero.desdeTexto(_precio.text),
      activo: _activo,
    );
    try {
      final repositorio = ref.read(repositorioDeCajaProvider);
      if (widget.concepto == null) {
        await repositorio.crearConcepto(peticion);
      } else {
        await repositorio.editarConcepto(widget.concepto!.id, peticion);
      }
      if (!mounted) return;
      ref.invalidate(conceptosDeCajaProvider);
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = mensajeDeError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.concepto == null ? 'Nuevo concepto' : 'Editar concepto'),
    content: SizedBox(
      width: 460,
      child: Form(
        key: _formulario,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nombre,
                decoration: const InputDecoration(labelText: 'Nombre'),
                validator: (texto) => (texto ?? '').trim().isEmpty
                    ? 'El nombre es obligatorio'
                    : null,
              ),
              const SizedBox(height: VetcatEspaciado.m),
              DropdownButtonFormField<String>(
                initialValue: _tipo,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Tipo'),
                items: const [
                  DropdownMenuItem(value: 'SERVICIO', child: Text('Servicio')),
                  DropdownMenuItem(value: 'PRODUCTO', child: Text('Producto')),
                ],
                onChanged: (valor) =>
                    setState(() => _tipo = valor ?? 'SERVICIO'),
              ),
              const SizedBox(height: VetcatEspaciado.m),
              TextFormField(
                controller: _precio,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Precio',
                  helperText:
                      'Mayor o igual a cero, con dos decimales como máximo',
                ),
                validator: (texto) => Dinero.intentar(texto ?? '') == null
                    ? 'Escribe un importe como 150 o 150.50'
                    : null,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Concepto activo'),
                subtitle: const Text(
                  'Uno con ventas no se borra: se desactiva y deja de ofrecerse.',
                ),
                value: _activo,
                onChanged: (valor) => setState(() => _activo = valor),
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
    ),
    actions: [
      TextButton(
        onPressed: _guardando ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancelar'),
      ),
      SizedBox(
        width: 140,
        child: FilledButton(
          onPressed: _guardando ? null : _guardar,
          child: Text(_guardando ? 'Guardando…' : 'Guardar'),
        ),
      ),
    ],
  );
}

/// Turno de caja (FAC-009 y FAC-010). Recepción abre y cierra; el
/// administrador solo consulta turnos y diferencias.
class PestanaDeTurnos extends ConsumerWidget {
  const PestanaDeTurnos({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sesion = ref.watch(sesionProvider);
    final esRecepcionista =
        sesion is ConSesion &&
        (sesion.clinica?.roles.contains('recepcionista') ?? false);
    final turno = ref.watch(turnoAbiertoProvider);
    return ListView(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Turno de caja',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: 'Actualizar',
              onPressed: () => ref.invalidate(turnoAbiertoProvider),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        turno.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(VetcatEspaciado.m),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => VetcatMensaje(
            mensajeDeError(error),
            alReintentar: () => ref.invalidate(turnoAbiertoProvider),
          ),
          data: (actual) => actual == null
              ? _SinTurno(puedeAbrir: esRecepcionista)
              : _TurnoDeCaja(turno: actual, puedeCerrar: esRecepcionista),
        ),
        const SizedBox(height: VetcatEspaciado.l),
        const Divider(),
        const SizedBox(height: VetcatEspaciado.m),
        const _ConsultaDeTurno(),
      ],
    );
  }
}

class _SinTurno extends ConsumerStatefulWidget {
  const _SinTurno({required this.puedeAbrir});

  final bool puedeAbrir;

  @override
  ConsumerState<_SinTurno> createState() => _SinTurnoState();
}

class _SinTurnoState extends ConsumerState<_SinTurno> {
  final _fondo = TextEditingController();
  bool _abriendo = false;
  String? _error;

  @override
  void dispose() {
    _fondo.dispose();
    super.dispose();
  }

  Future<void> _abrir() async {
    final fondo = Dinero.intentar(_fondo.text);
    if (fondo == null) {
      setState(() => _error = 'Escribe el fondo inicial, por ejemplo 500.');
      return;
    }
    setState(() {
      _abriendo = true;
      _error = null;
    });
    try {
      await ref.read(repositorioDeCajaProvider).abrirTurno(fondo);
      if (!mounted) return;
      ref.invalidate(turnoAbiertoProvider);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _abriendo = false;
        _error = mensajeDeError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.puedeAbrir) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.lock_clock_outlined),
          title: Text('No hay un turno de caja abierto.'),
          subtitle: Text('Solo recepción puede abrirlo.'),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(VetcatEspaciado.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('No hay turno abierto. Ábrelo con el fondo inicial.'),
            const SizedBox(height: VetcatEspaciado.m),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _fondo,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Fondo inicial',
                      prefixText: '\$ ',
                    ),
                  ),
                ),
                const SizedBox(width: VetcatEspaciado.m),
                Flexible(
                  child: FilledButton(
                    onPressed: _abriendo ? null : _abrir,
                    child: Text(_abriendo ? 'Abriendo…' : 'Abrir turno'),
                  ),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: VetcatEspaciado.s),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TurnoDeCaja extends ConsumerStatefulWidget {
  const _TurnoDeCaja({required this.turno, required this.puedeCerrar});

  final TurnoDeCaja turno;
  final bool puedeCerrar;

  @override
  ConsumerState<_TurnoDeCaja> createState() => _TurnoDeCajaState();
}

class _TurnoDeCajaState extends ConsumerState<_TurnoDeCaja> {
  final _contado = TextEditingController();
  TurnoDeCaja? _cerrado;
  bool _cerrando = false;
  String? _error;

  @override
  void dispose() {
    _contado.dispose();
    super.dispose();
  }

  Future<void> _cerrar() async {
    final contado = Dinero.intentar(_contado.text);
    if (contado == null) {
      setState(() => _error = 'Escribe el efectivo contado, por ejemplo 1250.');
      return;
    }
    setState(() {
      _cerrando = true;
      _error = null;
    });
    try {
      final cerrado = await ref
          .read(repositorioDeCajaProvider)
          .cerrarTurno(contado);
      if (!mounted) return;
      setState(() {
        _cerrando = false;
        _cerrado = cerrado;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _cerrando = false;
        _error = mensajeDeError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cerrado = _cerrado;
    if (cerrado != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Turno cerrado.'),
          const SizedBox(height: VetcatEspaciado.s),
          _Arqueo(turno: cerrado),
          const SizedBox(height: VetcatEspaciado.s),
          OutlinedButton(
            onPressed: () => ref.invalidate(turnoAbiertoProvider),
            child: const Text('Ver el turno actual'),
          ),
        ],
      );
    }
    final turno = widget.turno;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(VetcatEspaciado.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Turno #${turno.id}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const EtiquetaDeEstado('Abierto', tono: TonoDeEstado.bueno),
              ],
            ),
            Text('Abierto: ${fechaYHora(turno.abiertoEn)}'),
            Text('Fondo inicial: ${turno.fondo.formato}'),
            const SizedBox(height: VetcatEspaciado.m),
            if (widget.puedeCerrar) ...[
              const Text(
                'Al cerrar, el sistema calcula el efectivo esperado (fondo más '
                'cobros del turno) y muestra la diferencia.',
              ),
              const SizedBox(height: VetcatEspaciado.s),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _contado,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Efectivo contado',
                        prefixText: '\$ ',
                      ),
                    ),
                  ),
                  const SizedBox(width: VetcatEspaciado.m),
                  Flexible(
                    child: FilledButton(
                      onPressed: _cerrando ? null : _cerrar,
                      child: Text(_cerrando ? 'Cerrando…' : 'Cerrar turno'),
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: VetcatEspaciado.s),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ] else
              const Text('Solo recepción puede cerrar el turno.'),
          ],
        ),
      ),
    );
  }
}

/// Consulta de un turno por id, abierto o cerrado, con su arqueo.
class _ConsultaDeTurno extends ConsumerStatefulWidget {
  const _ConsultaDeTurno();

  @override
  ConsumerState<_ConsultaDeTurno> createState() => _ConsultaDeTurnoState();
}

class _ConsultaDeTurnoState extends ConsumerState<_ConsultaDeTurno> {
  final _id = TextEditingController();
  int? _buscado;
  String? _error;

  @override
  void dispose() {
    _id.dispose();
    super.dispose();
  }

  void _consultar() {
    final id = int.tryParse(_id.text.trim());
    setState(() {
      _error = id == null ? 'Escribe el número del turno.' : null;
      _buscado = id;
    });
  }

  @override
  Widget build(BuildContext context) {
    final buscado = _buscado;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Consultar un turno y su arqueo',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: VetcatEspaciado.s),
        Row(
          children: [
            SizedBox(
              width: 180,
              child: TextField(
                controller: _id,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Número de turno'),
              ),
            ),
            const SizedBox(width: VetcatEspaciado.m),
            Flexible(
              child: FilledButton.tonal(
                onPressed: _consultar,
                child: const Text('Consultar'),
              ),
            ),
          ],
        ),
        if (_error != null) Text(_error!),
        if (buscado != null)
          ref
              .watch(turnoDeCajaProvider(buscado))
              .when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(VetcatEspaciado.m),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, _) => VetcatMensaje(
                  mensajeDeError(error),
                  alReintentar: () =>
                      ref.invalidate(turnoDeCajaProvider(buscado)),
                ),
                data: (turno) => Padding(
                  padding: const EdgeInsets.only(top: VetcatEspaciado.m),
                  child: _Arqueo(turno: turno),
                ),
              ),
      ],
    );
  }
}

/// Fondo, esperado, contado y diferencia de un turno, con el signo claro.
class _Arqueo extends StatelessWidget {
  const _Arqueo({required this.turno});

  final TurnoDeCaja turno;

  @override
  Widget build(BuildContext context) {
    final diferencia = turno.diferencia;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(VetcatEspaciado.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Turno #${turno.id}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                EtiquetaDeEstado(
                  turno.abierto ? 'Abierto' : 'Cerrado',
                  tono: turno.abierto
                      ? TonoDeEstado.bueno
                      : TonoDeEstado.neutro,
                ),
              ],
            ),
            Text('Abierto: ${fechaYHora(turno.abiertoEn)}'),
            if (!turno.abierto) Text('Cerrado: ${fechaYHora(turno.cerradoEn)}'),
            const SizedBox(height: VetcatEspaciado.s),
            _Fila('Fondo inicial', turno.fondo.formato),
            if (turno.esperado != null)
              _Fila('Esperado (fondo + cobros)', turno.esperado!.formato),
            if (turno.contado != null) _Fila('Contado', turno.contado!.formato),
            if (diferencia != null) ...[
              const Divider(),
              Row(
                children: [
                  const Expanded(child: Text('Diferencia')),
                  EtiquetaDeEstado(
                    diferencia.formato,
                    tono: diferencia.esCero
                        ? TonoDeEstado.bueno
                        : TonoDeEstado.malo,
                  ),
                ],
              ),
              if (!diferencia.esCero)
                Padding(
                  padding: const EdgeInsets.only(top: VetcatEspaciado.s),
                  child: Text(
                    diferencia.negativo
                        ? 'Faltante en caja: lo contado es menor que lo esperado.'
                        : 'Sobrante en caja: lo contado es mayor que lo esperado.',
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila(this.etiqueta, this.valor);

  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: VetcatEspaciado.xs),
    child: Row(
      children: [
        Expanded(child: Text(etiqueta)),
        Text(
          valor,
          style: const TextStyle(fontWeight: VetcatTipografia.pesoEnfasis),
        ),
      ],
    ),
  );
}
