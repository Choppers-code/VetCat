import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_configuracion.dart';
import '../../datos/proveedores.dart';
import '../comunes.dart';

/// Consultorios de la clínica (CON-005). Al desactivar uno con citas futuras,
/// primero se listan esas citas.
class SeccionConsultorios extends ConsumerWidget {
  const SeccionConsultorios({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.all(VetcatEspaciado.l),
    child: ref
        .watch(consultoriosProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => VetcatMensaje(
            mensajeDeError(error),
            alReintentar: () => ref.invalidate(consultoriosProvider),
          ),
          data: (lista) => _ListaDeConsultorios(lista),
        ),
  );
}

class _ListaDeConsultorios extends ConsumerWidget {
  const _ListaDeConsultorios(this.consultorios);

  final List<Consultorio> consultorios;

  Future<void> _abrir(
    BuildContext context,
    WidgetRef ref, [
    Consultorio? consultorio,
  ]) async {
    final mensaje = await showDialog<String>(
      context: context,
      builder: (_) => _DialogoDeConsultorio(consultorio: consultorio),
    );
    if (mensaje == null || !context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mensaje)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListView(
    padding: const EdgeInsets.all(VetcatEspaciado.l),
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              'Consultorios',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
          SizedBox(
            width: 230,
            child: FilledButton.icon(
              onPressed: () => _abrir(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Nuevo consultorio'),
            ),
          ),
        ],
      ),
      const SizedBox(height: VetcatEspaciado.s),
      Text(
        'Un consultorio inactivo deja de ofrecerse para citas nuevas.',
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      const SizedBox(height: VetcatEspaciado.m),
      if (consultorios.isEmpty)
        const Text('Aún no hay consultorios. Crea el primero para agendar.')
      else
        for (final consultorio in consultorios)
          Card(
            child: ListTile(
              title: Text(consultorio.nombre),
              subtitle: Text(consultorio.activo ? 'Activo' : 'Inactivo'),
              trailing: IconButton(
                tooltip: 'Editar',
                onPressed: () => _abrir(context, ref, consultorio),
                icon: const Icon(Icons.edit_outlined),
              ),
            ),
          ),
    ],
  );
}

class _DialogoDeConsultorio extends ConsumerStatefulWidget {
  const _DialogoDeConsultorio({this.consultorio});

  final Consultorio? consultorio;

  @override
  ConsumerState<_DialogoDeConsultorio> createState() => _EstadoDelConsultorio();
}

class _EstadoDelConsultorio extends ConsumerState<_DialogoDeConsultorio> {
  late final _nombre = TextEditingController(text: widget.consultorio?.nombre);
  late bool _activo = widget.consultorio?.activo ?? true;
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final nombre = _nombre.text.trim();
    if (nombre.isEmpty) {
      setState(() => _error = 'Escribe el nombre del consultorio.');
      return;
    }
    final original = widget.consultorio;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final mensajero = ScaffoldMessenger.of(context);
    final navegador = Navigator.of(context);
    try {
      if (original != null && original.activo && !_activo) {
        final afectadas = await ref
            .read(repositorioDeConfiguracionProvider)
            .citasAfectadasDeConsultorio(original.id);
        if (afectadas.isNotEmpty && mounted) {
          final seguir = await showDialog<bool>(
            context: context,
            builder: (_) => DialogoDeCitasAfectadas(
              titulo: 'El consultorio tiene citas futuras',
              citas: afectadas,
              textoBoton: 'Desactivar de todos modos',
            ),
          );
          if (seguir != true) {
            if (mounted) setState(() => _guardando = false);
            return;
          }
        }
      }
      final repositorio = ref.read(repositorioDeConfiguracionProvider);
      if (original == null) {
        await repositorio.crearConsultorio(nombre);
      } else {
        await repositorio.editarConsultorio(original.id, nombre, _activo);
      }
      ref.invalidate(consultoriosProvider);
      navegador.pop('Consultorio guardado');
      mensajero.showSnackBar(
        const SnackBar(content: Text('Consultorio guardado')),
      );
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _guardando = false;
          _error = mensajeDeError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.consultorio == null ? 'Nuevo consultorio' : 'Editar consultorio',
    ),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nombre,
            enabled: !_guardando,
            decoration: const InputDecoration(labelText: 'Nombre'),
          ),
          if (widget.consultorio != null)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Activo'),
              subtitle: const Text('Si lo apagas, no se ofrece para citas.'),
              value: _activo,
              onChanged: _guardando
                  ? null
                  : (valor) => setState(() => _activo = valor),
            ),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _guardando ? null : () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: _guardando ? null : _guardar,
        child: Text(_guardando ? 'Guardando…' : 'Guardar'),
      ),
    ],
  );
}
