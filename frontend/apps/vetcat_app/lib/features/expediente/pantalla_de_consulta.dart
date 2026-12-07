import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'compartidor_de_pdf.dart';
import 'historial_clinico.dart';
import 'repositorio_de_expediente.dart';
import 'textos.dart';
import 'versiones_de_consulta.dart';

/// Consulta clínica: se escribe, se guarda una versión nueva cada vez y se
/// cierra (EXP-002, EXP-005, EXP-006, EXP-008). Solo el veterinario escribe; la
/// administración la lee. Nada de esto se guarda en el dispositivo.
class PantallaDeConsulta extends ConsumerWidget {
  const PantallaDeConsulta({required this.consultaId, super.key});

  final int consultaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final consulta = ref.watch(consultaProvider(consultaId));
    final puedeLeer = ref
        .watch(rolesProvider)
        .any(rolesQueLeenElHistorial.contains);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Consulta'),
        actions: [
          if (puedeLeer)
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PantallaDeVersiones(consultaId: consultaId),
                ),
              ),
              child: const Text('Versiones'),
            ),
        ],
      ),
      body: consulta.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => VetcatMensaje(
          textoDeErrorClinico(e),
          alReintentar: () => ref.invalidate(consultaProvider(consultaId)),
        ),
        // Con otra versión, el formulario se vuelve a armar desde cero.
        data: (c) => _Formulario(
          key: ValueKey('${c.id}-${c.version?.numero}'),
          consulta: c,
        ),
      ),
    );
  }
}

class _Formulario extends ConsumerStatefulWidget {
  const _Formulario({required this.consulta, super.key});

  final ConsultaResponse consulta;

  @override
  ConsumerState<_Formulario> createState() => _Estado();
}

class _Estado extends ConsumerState<_Formulario> {
  final _clave = GlobalKey<FormState>();
  late final _motivo = TextEditingController(text: _v?.motivo);
  late final _peso = TextEditingController(text: _v?.pesoKg?.toString());
  late final _temperatura = TextEditingController(
    text: _v?.temperaturaC?.toString(),
  );
  late final _anamnesis = TextEditingController(text: _v?.anamnesis);
  late final _exploracion = TextEditingController(text: _v?.exploracion);
  late final _diagnosticos = [...?_v?.diagnosticos];
  late final _tratamientos = [...?_v?.tratamientos];
  late final _notas = [...?_v?.notas];
  late final _medicamentos = [
    for (final m in _v?.medicamentos ?? const <MedicamentoResponse>[])
      MedicamentoRequest(
        nombre: m.nombre,
        dosis: m.dosis,
        frecuencia: m.frecuencia,
        duracion: m.duracion,
        indicaciones: m.indicaciones,
      ),
  ];

  late int _versionBase = _v?.numero ?? 0;
  late EstadoDeConsulta _estado = widget.consulta.estado;
  bool _ocupado = false;
  bool _conflicto = false;

  /// Lo último que tiene el backend, sin la versión base. Cerrar solo guarda
  /// si lo escrito es distinto, para no crear versiones repetidas.
  late String _guardado;
  String? _error;

  ConsultaVersionResponse? get _v => widget.consulta.version;

  @override
  void initState() {
    super.initState();
    _guardado = _huella();
  }

  @override
  void dispose() {
    for (final c in [_motivo, _peso, _temperatura, _anamnesis, _exploracion]) {
      c.dispose();
    }
    super.dispose();
  }

  static String? _texto(TextEditingController c) {
    final t = c.text.trim();
    return t.isEmpty ? null : t;
  }

  static double? _decimal(String? texto) =>
      double.tryParse((texto ?? '').trim().replaceAll(',', '.'));

  static String? _positivo(String? texto) {
    if ((texto ?? '').trim().isEmpty) return null;
    final n = _decimal(texto);
    return n == null || n <= 0 ? 'Debe ser un número mayor que 0' : null;
  }

  ConsultaVersionRequest _cuerpo() => ConsultaVersionRequest(
    versionBase: _versionBase,
    motivo: _texto(_motivo),
    pesoKg: _decimal(_peso.text),
    temperaturaC: _decimal(_temperatura.text),
    anamnesis: _texto(_anamnesis),
    exploracion: _texto(_exploracion),
    diagnosticos: _diagnosticos,
    tratamientos: _tratamientos,
    notas: _notas,
    medicamentos: _medicamentos,
  );

  String _huella() => jsonEncode(_cuerpo().toJson()..remove('versionBase'));

  void _fallo(Object e) {
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _error = textoDeErrorClinico(e);
      _conflicto = e is ErrorDeApi && e.tipo == TipoDeError.conflicto;
    });
  }

  /// Guarda una versión nueva. En un conflicto no se toca lo escrito.
  Future<bool> _guardar({bool avisar = true}) async {
    if (!(_clave.currentState?.validate() ?? false)) return false;
    setState(() {
      _ocupado = true;
      _error = null;
      _conflicto = false;
    });
    try {
      final r = await ref
          .read(repositorioDeExpedienteProvider)
          .guardar(widget.consulta.id, _cuerpo());
      ref.invalidate(historialProvider(widget.consulta.mascotaId));
      if (!mounted) return true;
      setState(() {
        _ocupado = false;
        _versionBase = r.numeroVersion ?? _versionBase;
        _guardado = _huella();
      });
      if (avisar) _aviso('Versión $_versionBase guardada');
      return true;
    } on Object catch (e) {
      _fallo(e);
      return false;
    }
  }

  Future<void> _cerrar() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cerrar la consulta'),
        content: const Text(
          'Se guardará lo escrito y la consulta quedará cerrada. Después solo '
          'se puede corregir creando una versión nueva; nada se borra.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cerrar consulta'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    if (_huella() != _guardado && !await _guardar(avisar: false)) return;
    // La pantalla pudo cerrarse mientras se guardaba: no se cierra la consulta
    // sin nadie que vea el resultado.
    if (!mounted) return;
    setState(() => _ocupado = true);
    try {
      final r = await ref
          .read(repositorioDeExpedienteProvider)
          .cerrar(widget.consulta.id);
      ref.invalidate(historialProvider(widget.consulta.mascotaId));
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _estado = r.estado;
      });
      _aviso('Consulta cerrada');
    } on Object catch (e) {
      _fallo(e);
    }
  }

  /// Descarga la receta de la última versión y la comparte. El PDF lo genera
  /// la API al momento: no se guarda en el dispositivo (EXP-009).
  Future<void> _compartirReceta() async {
    setState(() {
      _ocupado = true;
      _error = null;
    });
    try {
      final pdf = await ref
          .read(repositorioDeExpedienteProvider)
          .recetaPdf(widget.consulta.id);
      await ref
          .read(compartidorDePdfProvider)
          .compartir(pdf, 'receta-${widget.consulta.id}.pdf');
      if (!mounted) return;
      setState(() => _ocupado = false);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _error = textoDeErrorClinico(e);
      });
    }
  }

  void _aviso(String texto) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(texto)));

  @override
  Widget build(BuildContext context) {
    final escribe = ref.watch(rolesProvider).contains(rolQueAbreConsultas);
    final tema = Theme.of(context);
    final c = widget.consulta;
    return Form(
      key: _clave,
      child: ListView(
        padding: const EdgeInsets.all(VetcatEspaciado.m),
        children: [
          Text(
            '${_estado == EstadoDeConsulta.cerrada ? 'Cerrada' : 'Abierta'} · '
            'abierta el ${cuandoLocal(c.abiertaEn)} · versión $_versionBase',
            style: tema.textTheme.titleSmall,
          ),
          if (!escribe)
            const Padding(
              padding: EdgeInsets.only(top: VetcatEspaciado.s),
              child: Text('Solo lectura: únicamente el veterinario escribe.'),
            ),
          if (escribe && _estado == EstadoDeConsulta.cerrada)
            const Padding(
              padding: EdgeInsets.only(top: VetcatEspaciado.s),
              child: Text(
                'Esta consulta está cerrada. Guardar crea una versión de '
                'corrección; nada se borra.',
              ),
            ),
          const SizedBox(height: VetcatEspaciado.m),
          _campo(_motivo, 'Motivo', escribe),
          Row(
            children: [
              Expanded(
                child: _campo(
                  _peso,
                  'Peso (kg)',
                  escribe,
                  validar: _positivo,
                  numerico: true,
                ),
              ),
              const SizedBox(width: VetcatEspaciado.s),
              Expanded(
                child: _campo(
                  _temperatura,
                  'Temperatura (°C)',
                  escribe,
                  validar: _positivo,
                  numerico: true,
                ),
              ),
            ],
          ),
          _campo(_anamnesis, 'Anamnesis', escribe, lineas: 3),
          _campo(_exploracion, 'Exploración', escribe, lineas: 3),
          _ListaDeTextos(
            titulo: 'Diagnósticos',
            elementos: _diagnosticos,
            editable: escribe,
            alCambiar: () => setState(() {}),
          ),
          _ListaDeTextos(
            titulo: 'Tratamientos',
            elementos: _tratamientos,
            editable: escribe,
            alCambiar: () => setState(() {}),
          ),
          _ListaDeTextos(
            titulo: 'Notas',
            elementos: _notas,
            editable: escribe,
            alCambiar: () => setState(() {}),
          ),
          // Se muestran y se reenvían tal cual: editarlos llega en otro PR.
          if (_medicamentos.isNotEmpty)
            Text('Medicamentos', style: tema.textTheme.titleSmall),
          for (final m in _medicamentos)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(m.nombre),
              subtitle: Text(
                [
                  '${m.dosis} · ${m.frecuencia} · ${m.duracion}',
                  ?m.indicaciones,
                ].join('\n'),
              ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: VetcatEspaciado.s),
              child: Text(
                _error!,
                style: TextStyle(color: tema.colorScheme.error),
              ),
            ),
          if (escribe) ...[
            const SizedBox(height: VetcatEspaciado.m),
            FilledButton(
              onPressed: _ocupado ? null : _guardar,
              child: Text(_ocupado ? 'Guardando…' : 'Guardar versión'),
            ),
            if (_estado == EstadoDeConsulta.abierta)
              OutlinedButton(
                onPressed: _ocupado ? null : _cerrar,
                child: const Text('Cerrar consulta'),
              ),
            if (_estado == EstadoDeConsulta.cerrada && _medicamentos.isNotEmpty)
              OutlinedButton.icon(
                onPressed: _ocupado ? null : _compartirReceta,
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('Receta PDF'),
              ),
            if (_conflicto)
              TextButton(
                onPressed: () =>
                    ref.invalidate(consultaProvider(widget.consulta.id)),
                child: const Text(
                  'Cargar la última versión (descarta lo escrito)',
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _campo(
    TextEditingController controlador,
    String etiqueta,
    bool escribe, {
    int lineas = 1,
    bool numerico = false,
    String? Function(String?)? validar,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: VetcatEspaciado.s),
    child: TextFormField(
      controller: controlador,
      readOnly: !escribe,
      minLines: lineas,
      maxLines: lineas == 1 ? 1 : lineas + 3,
      keyboardType: numerico
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.multiline,
      validator: validar,
      decoration: InputDecoration(labelText: etiqueta),
    ),
  );
}

/// Lista de textos cortos (diagnósticos, tratamientos, notas): se añaden de a
/// uno y se quitan tocando su cruz. Modifica [elementos] y avisa con [alCambiar].
class _ListaDeTextos extends StatefulWidget {
  const _ListaDeTextos({
    required this.titulo,
    required this.elementos,
    required this.editable,
    required this.alCambiar,
  });

  final String titulo;
  final List<String> elementos;
  final bool editable;
  final VoidCallback alCambiar;

  @override
  State<_ListaDeTextos> createState() => _EstadoLista();
}

class _EstadoLista extends State<_ListaDeTextos> {
  final _nuevo = TextEditingController();

  @override
  void dispose() {
    _nuevo.dispose();
    super.dispose();
  }

  void _anadir() {
    final texto = _nuevo.text.trim();
    if (texto.isEmpty) return;
    widget.elementos.add(texto);
    _nuevo.clear();
    widget.alCambiar();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(widget.titulo, style: Theme.of(context).textTheme.titleSmall),
      Wrap(
        spacing: VetcatEspaciado.s,
        children: [
          for (final (i, e) in widget.elementos.indexed)
            InputChip(
              label: Text(e),
              onDeleted: widget.editable
                  ? () {
                      widget.elementos.removeAt(i);
                      widget.alCambiar();
                    }
                  : null,
              deleteButtonTooltipMessage: 'Quitar $e',
            ),
        ],
      ),
      if (widget.editable)
        Padding(
          padding: const EdgeInsets.only(bottom: VetcatEspaciado.s),
          child: TextField(
            controller: _nuevo,
            decoration: InputDecoration(
              labelText: 'Añadir a ${widget.titulo.toLowerCase()}',
              suffixIcon: IconButton(
                tooltip: 'Añadir a ${widget.titulo.toLowerCase()}',
                icon: const Icon(Icons.add),
                onPressed: _anadir,
              ),
            ),
            onSubmitted: (_) => _anadir(),
          ),
        ),
    ],
  );
}
