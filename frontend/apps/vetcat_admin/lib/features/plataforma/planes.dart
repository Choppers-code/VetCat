import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_plataforma.dart';
import '../../datos/proveedores.dart';
import '../comunes.dart';

/// Catálogo de planes de la plataforma: listar, crear y editar.
class PantallaDePlanes extends ConsumerWidget {
  const PantallaDePlanes({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final planes = ref.watch(planesDePlataformaProvider);
    return Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Planes',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              SizedBox(
                width: 170,
                child: FilledButton.icon(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => const DialogoDePlan(),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('Nuevo plan'),
                ),
              ),
            ],
          ),
          const SizedBox(height: VetcatEspaciado.m),
          Expanded(
            child: planes.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => VetcatMensaje(
                mensajeDeError(error),
                alReintentar: () => ref.invalidate(planesDePlataformaProvider),
              ),
              data: (lista) => lista.isEmpty
                  ? const Center(
                      child: Text('Aún no hay planes en el catálogo.'),
                    )
                  : ListView.separated(
                      itemCount: lista.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: VetcatEspaciado.s),
                      itemBuilder: (_, indice) {
                        final plan = lista[indice];
                        return Card(
                          child: ListTile(
                            title: Row(
                              children: [
                                Expanded(child: Text(plan.nombre)),
                                EtiquetaDeEstado(
                                  plan.activo ? 'Activo' : 'Inactivo',
                                  tono: plan.activo
                                      ? TonoDeEstado.bueno
                                      : TonoDeEstado.neutro,
                                ),
                              ],
                            ),
                            subtitle: Text(
                              [
                                if (plan.descripcion != null &&
                                    plan.descripcion!.isNotEmpty)
                                  plan.descripcion!,
                                'Funciones: ${plan.funciones.isEmpty ? 'ninguna' : plan.funciones.join(', ')}',
                                'Límites: ${plan.resumenDeLimites}',
                              ].join('\n'),
                            ),
                            isThreeLine: true,
                            trailing: IconButton(
                              tooltip: 'Editar plan',
                              onPressed: () => showDialog<void>(
                                context: context,
                                builder: (_) => DialogoDePlan(plan: plan),
                              ),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Alta y edición de un plan. Guarda contra la API y cierra si sale bien.
class DialogoDePlan extends ConsumerStatefulWidget {
  const DialogoDePlan({this.plan, super.key});

  final PlanDePlataforma? plan;

  @override
  ConsumerState<DialogoDePlan> createState() => _DialogoDePlanState();
}

class _DialogoDePlanState extends ConsumerState<DialogoDePlan> {
  final _formulario = GlobalKey<FormState>();
  late final TextEditingController _nombre;
  late final TextEditingController _descripcion;
  late final TextEditingController _funciones;
  late final TextEditingController _usuarios;
  late final TextEditingController _veterinarios;
  late final TextEditingController _mascotas;
  late bool _activo;
  bool _guardando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final plan = widget.plan;
    _nombre = TextEditingController(text: plan?.nombre ?? '');
    _descripcion = TextEditingController(text: plan?.descripcion ?? '');
    _funciones = TextEditingController(text: plan?.funciones.join(', ') ?? '');
    _usuarios = TextEditingController(text: _limite(plan, 'usuarios'));
    _veterinarios = TextEditingController(text: _limite(plan, 'veterinarios'));
    _mascotas = TextEditingController(text: _limite(plan, 'mascotas'));
    _activo = plan?.activo ?? true;
  }

  static String _limite(PlanDePlataforma? plan, String clave) {
    final valor = plan?.limites[clave];
    return valor == null ? '' : '$valor';
  }

  @override
  void dispose() {
    _nombre.dispose();
    _descripcion.dispose();
    _funciones.dispose();
    _usuarios.dispose();
    _veterinarios.dispose();
    _mascotas.dispose();
    super.dispose();
  }

  Map<String, int> _limites() {
    final mapa = <String, int>{};
    void poner(String clave, String texto) {
      final valor = int.tryParse(texto.trim());
      if (valor != null) mapa[clave] = valor;
    }

    poner('usuarios', _usuarios.text);
    poner('veterinarios', _veterinarios.text);
    poner('mascotas', _mascotas.text);
    return mapa;
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final peticion = PlanRequest(
      nombre: _nombre.text.trim(),
      descripcion: _descripcion.text.trim().isEmpty
          ? null
          : _descripcion.text.trim(),
      activo: _activo,
      funciones: _funciones.text
          .split(',')
          .map((funcion) => funcion.trim())
          .where((funcion) => funcion.isNotEmpty)
          .toList(),
      limites: _limites(),
    );
    try {
      final repositorio = ref.read(repositorioDePlataformaProvider);
      if (widget.plan == null) {
        await repositorio.crearPlan(peticion);
      } else {
        await repositorio.editarPlan(widget.plan!.id, peticion);
      }
      if (!mounted) return;
      ref.invalidate(planesDePlataformaProvider);
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = mensajeDeError(error);
      });
    }
  }

  String? _validarNumero(String? texto) {
    if (texto == null || texto.trim().isEmpty) return null;
    final valor = int.tryParse(texto.trim());
    if (valor == null || valor < 0) {
      return 'Número entero o vacío';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.plan == null ? 'Nuevo plan' : 'Editar plan'),
    content: SizedBox(
      width: 520,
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
              TextFormField(
                controller: _descripcion,
                decoration: const InputDecoration(labelText: 'Descripción'),
                maxLines: 2,
              ),
              const SizedBox(height: VetcatEspaciado.m),
              TextFormField(
                controller: _funciones,
                decoration: const InputDecoration(
                  labelText: 'Funciones',
                  helperText: 'Separadas por comas: portal_cliente, ventas…',
                ),
              ),
              const SizedBox(height: VetcatEspaciado.m),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _usuarios,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Máx. usuarios',
                      ),
                      validator: _validarNumero,
                    ),
                  ),
                  const SizedBox(width: VetcatEspaciado.m),
                  Expanded(
                    child: TextFormField(
                      controller: _veterinarios,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Máx. veterinarios',
                      ),
                      validator: _validarNumero,
                    ),
                  ),
                  const SizedBox(width: VetcatEspaciado.m),
                  Expanded(
                    child: TextFormField(
                      controller: _mascotas,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Máx. mascotas',
                      ),
                      validator: _validarNumero,
                    ),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Plan activo'),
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
