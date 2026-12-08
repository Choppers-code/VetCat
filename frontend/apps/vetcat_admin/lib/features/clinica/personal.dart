import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_personal.dart';
import '../../datos/proveedores.dart';
import '../../datos/repositorio_de_personal.dart';
import '../comunes.dart';

/// Personal de la clínica activa: roles, nombre, desactivar y reactivar
/// (CON-003, CON-004). Solo lo ve `clinica_admin`; las reglas (no añadirse
/// roles, conservar un administrador, límites del plan) las decide el
/// backend y aquí se muestra su motivo.
class PantallaDePersonal extends ConsumerWidget {
  const PantallaDePersonal({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final personal = ref.watch(personalProvider);
    return Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      child: personal.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => VetcatMensaje(
          mensajeDeError(error),
          alReintentar: () => ref.invalidate(personalProvider),
        ),
        data: (miembros) => ListView(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Personal',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Actualizar',
                  onPressed: () => ref.invalidate(personalProvider),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: VetcatEspaciado.m),
            if (miembros.isEmpty)
              const Text('Aún no hay personal en la clínica.')
            else
              for (final miembro in _ordenados(miembros))
                _FilaDeMiembro(
                  key: ValueKey(miembro.keycloakId),
                  miembro: miembro,
                ),
          ],
        ),
      ),
    );
  }

  /// Primero quien está activo; dentro de cada grupo, el orden del backend.
  static List<MiembroDelPersonal> _ordenados(List<MiembroDelPersonal> todos) =>
      [...todos.where((m) => m.activo), ...todos.where((m) => !m.activo)];
}

class _FilaDeMiembro extends ConsumerStatefulWidget {
  const _FilaDeMiembro({required this.miembro, super.key});

  final MiembroDelPersonal miembro;

  @override
  ConsumerState<_FilaDeMiembro> createState() => _FilaDeMiembroState();
}

class _FilaDeMiembroState extends ConsumerState<_FilaDeMiembro> {
  bool _trabajando = false;

  MiembroDelPersonal get _miembro => widget.miembro;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final nombre = _miembro.nombre;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(VetcatEspaciado.m),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nombre ?? 'Sin nombre',
                    style: textos.titleMedium?.copyWith(
                      color: nombre == null
                          ? VetcatColores.textoSecundario
                          : null,
                    ),
                  ),
                  const SizedBox(height: VetcatEspaciado.xs),
                  Wrap(
                    spacing: VetcatEspaciado.s,
                    runSpacing: VetcatEspaciado.xs,
                    children: [
                      for (final rol in _miembro.roles)
                        EtiquetaDeEstado(etiquetaDeRol(rol)),
                      if (!_miembro.activo)
                        const EtiquetaDeEstado(
                          'Inactivo',
                          tono: TonoDeEstado.malo,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: _trabajando ? null : _editar,
              child: const Text('Editar'),
            ),
            TextButton(
              onPressed: _trabajando
                  ? null
                  : _miembro.activo
                  ? _desactivar
                  : _reactivar,
              child: Text(_miembro.activo ? 'Desactivar' : 'Reactivar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editar() async {
    final datos = await showDialog<RolesRequest>(
      context: context,
      builder: (_) => _DialogoDeEdicion(miembro: _miembro),
    );
    if (datos == null) return;
    await _ejecutar(
      (repositorio) => repositorio.cambiarRoles(_miembro.keycloakId, datos),
      'Cambios guardados',
    );
  }

  Future<void> _desactivar() async {
    final seguro = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: const Text('¿Desactivar a esta persona?'),
        content: const Text(
          'Dejará de entrar a la clínica. Se conservan sus roles y lo que '
          'registró, y puedes reactivarla después.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contexto, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(contexto, true),
            child: const Text('Desactivar'),
          ),
        ],
      ),
    );
    if (seguro != true) return;
    await _ejecutar(
      (repositorio) => repositorio.desactivar(_miembro.keycloakId),
      'Persona desactivada',
    );
  }

  Future<void> _reactivar() => _ejecutar(
    (repositorio) => repositorio.reactivar(_miembro.keycloakId),
    'Persona reactivada',
  );

  /// Corre [accion], refresca la lista y avisa. El mensajero se toma antes
  /// del `await`, porque al refrescar esta fila puede desmontarse.
  Future<void> _ejecutar(
    Future<Object?> Function(RepositorioDePersonal repositorio) accion,
    String exito,
  ) async {
    if (!mounted) return;
    final mensajero = ScaffoldMessenger.of(context);
    final repositorio = ref.read(repositorioDePersonalProvider);
    setState(() => _trabajando = true);
    try {
      await accion(repositorio);
      ref.invalidate(personalProvider);
      mensajero.showSnackBar(SnackBar(content: Text(exito)));
    } on Object catch (error) {
      mensajero.showSnackBar(SnackBar(content: Text(mensajeDeError(error))));
    } finally {
      if (mounted) setState(() => _trabajando = false);
    }
  }
}

/// Nombre y roles de una persona. Pide al menos un rol; un nombre vacío deja
/// el que ya tiene.
class _DialogoDeEdicion extends StatefulWidget {
  const _DialogoDeEdicion({required this.miembro});

  final MiembroDelPersonal miembro;

  @override
  State<_DialogoDeEdicion> createState() => _DialogoDeEdicionState();
}

class _DialogoDeEdicionState extends State<_DialogoDeEdicion> {
  late final _nombre = TextEditingController(text: widget.miembro.nombre);
  late final Set<String> _roles = {...widget.miembro.roles};

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Editar persona'),
    content: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _nombre,
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Nombre'),
          ),
          const SizedBox(height: VetcatEspaciado.s),
          Text('Roles', style: Theme.of(context).textTheme.titleSmall),
          for (final rol in rolesDePersonal)
            CheckboxListTile(
              value: _roles.contains(rol),
              title: Text(etiquetaDeRol(rol)),
              contentPadding: EdgeInsets.zero,
              onChanged: (marcado) => setState(
                () => marcado! ? _roles.add(rol) : _roles.remove(rol),
              ),
            ),
          if (_roles.isEmpty)
            Text(
              'Elige al menos un rol.',
              style: const TextStyle(color: VetcatColores.error),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      TextButton(
        onPressed: _roles.isEmpty
            ? null
            : () => Navigator.pop(
                context,
                RolesRequest(
                  roles: [
                    for (final rol in rolesDePersonal)
                      if (_roles.contains(rol)) rol,
                  ],
                  nombre: _nombre.text,
                ),
              ),
        child: const Text('Guardar'),
      ),
    ],
  );
}
