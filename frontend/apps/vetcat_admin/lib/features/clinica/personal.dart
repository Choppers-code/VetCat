import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_personal.dart';
import '../../datos/proveedores.dart';
import '../../datos/repositorio_de_personal.dart';
import '../../sesion/controlador_de_sesion.dart';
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
    final estado = ref.watch(sesionProvider);
    final puedeAgregar = estado is ConSesion && estado.esAdminDeClinica;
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
            Wrap(
              spacing: VetcatEspaciado.s,
              runSpacing: VetcatEspaciado.s,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Personal',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                IconButton(
                  tooltip: 'Actualizar',
                  onPressed: () => ref.invalidate(personalProvider),
                  icon: const Icon(Icons.refresh),
                ),
                if (puedeAgregar)
                  FilledButton.icon(
                    // En una fila sin ancho acotado el mínimo del tema es de
                    // ancho infinito: aquí el botón se ajusta a su texto.
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(
                        0,
                        VetcatEspaciado.objetivoTactil,
                      ),
                    ),
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => const _DialogoDeAlta(),
                    ),
                    icon: const Icon(Icons.person_add_alt_1),
                    label: const Text('Nueva persona'),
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

/// Alta de una persona por correo (CON-002). Pide al menos un rol y valida
/// lo obvio (correo con forma de correo, nombre no vacío); los límites del
/// plan y qué roles puede dar quien la crea los decide el backend y aquí se
/// muestra su motivo.
class _DialogoDeAlta extends ConsumerStatefulWidget {
  const _DialogoDeAlta();

  @override
  ConsumerState<_DialogoDeAlta> createState() => _DialogoDeAltaState();
}

class _DialogoDeAltaState extends ConsumerState<_DialogoDeAlta> {
  final _formulario = GlobalKey<FormState>();
  final _correo = TextEditingController();
  final _nombre = TextEditingController();
  final Set<String> _roles = {};
  bool _enviando = false;
  String? _error;

  @override
  void dispose() {
    _correo.dispose();
    _nombre.dispose();
    super.dispose();
  }

  String? _validarCorreo(String? valor) {
    final texto = (valor ?? '').trim();
    if (texto.isEmpty) return 'Escribe el correo';
    final partes = texto.split('@');
    return partes.length == 2 && partes[0].isNotEmpty && partes[1].isNotEmpty
        ? null
        : 'Correo no válido';
  }

  Future<void> _enviar() async {
    if (_roles.isEmpty || !_formulario.currentState!.validate()) return;
    final mensajero = ScaffoldMessenger.of(context);
    // Se toman antes del await: el diálogo puede desmontarse con el POST en
    // vuelo y después ni `ref` ni `context` son seguros.
    final contenedor = ProviderScope.containerOf(context, listen: false);
    final repositorio = ref.read(repositorioDePersonalProvider);
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      await repositorio.agregar(
        PersonalRequest(
          correo: _correo.text,
          nombre: _nombre.text,
          roles: [
            for (final rol in rolesDePersonal)
              if (_roles.contains(rol)) rol,
          ],
        ),
      );
      contenedor.invalidate(personalProvider);
      if (mounted) Navigator.pop(context);
      mensajero.showSnackBar(
        const SnackBar(content: Text('Persona agregada al personal.')),
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _error = _mensajeDelAlta(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return AlertDialog(
      title: const Text('Nueva persona'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          child: Form(
            key: _formulario,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _correo,
                  maxLength: 255,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Correo'),
                  validator: _validarCorreo,
                ),
                const SizedBox(height: VetcatEspaciado.s),
                TextFormField(
                  controller: _nombre,
                  maxLength: 120,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                  validator: (valor) =>
                      (valor ?? '').trim().isEmpty ? 'Escribe el nombre' : null,
                ),
                const SizedBox(height: VetcatEspaciado.s),
                Text('Roles', style: textos.titleSmall),
                for (final rol in rolesDePersonal)
                  CheckboxListTile(
                    value: _roles.contains(rol),
                    title: Text(etiquetaDeRol(rol)),
                    contentPadding: EdgeInsets.zero,
                    onChanged: _enviando
                        ? null
                        : (marcado) => setState(
                            () =>
                                marcado! ? _roles.add(rol) : _roles.remove(rol),
                          ),
                  ),
                if (_roles.isEmpty)
                  Text(
                    'Elige al menos un rol.',
                    style: const TextStyle(color: VetcatColores.error),
                  ),
                if (_error != null) ...[
                  const SizedBox(height: VetcatEspaciado.s),
                  Text(
                    _error!,
                    style: const TextStyle(color: VetcatColores.error),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _enviando ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: _enviando || _roles.isEmpty ? null : _enviar,
          child: Text(_enviando ? 'Enviando…' : 'Dar de alta'),
        ),
      ],
    );
  }
}

/// Texto de un alta fallida: el 503 se explica como lo que es (cuenta o
/// correo no disponibles) en vez del genérico de servidor; 409 y 422 siguen
/// mostrando el mensaje del backend.
String _mensajeDelAlta(Object error) {
  if (error is ErrorDeApi && error.codigoHttp == 503) {
    return 'El servicio de cuentas o de correo no está disponible. '
        'La persona no se dio de alta; inténtalo de nuevo más tarde.';
  }
  return mensajeDeError(error);
}
