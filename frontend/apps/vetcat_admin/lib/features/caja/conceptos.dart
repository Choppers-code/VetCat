import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_caja.dart';
import '../../datos/proveedores.dart';
import '../../sesion/controlador_de_sesion.dart';
import '../comunes.dart';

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
    final conceptos = ref.watch(conceptosDelCatalogoDeCajaProvider(_inactivos));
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
              alReintentar: () => ref.invalidate(
                conceptosDelCatalogoDeCajaProvider(_inactivos),
              ),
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
      ref.invalidate(conceptosDelCatalogoDeCajaProvider);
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
