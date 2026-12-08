import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_plataforma.dart';
import '../../datos/proveedores.dart';
import '../../navegacion/destinos.dart';
import '../comunes.dart';
import 'alta_de_clinica.dart';
import 'detalle_de_clinica.dart' show tonoDeClinica;

String _fechaIso(DateTime fecha) =>
    '${fecha.year.toString().padLeft(4, '0')}-'
    '${fecha.month.toString().padLeft(2, '0')}-'
    '${fecha.day.toString().padLeft(2, '0')}';

/// Clínicas de la plataforma con plan, vigencia y uso; desde aquí se da de
/// alta una clínica, se asigna plan y se registra un pago.
class PantallaDeClinicasDePlataforma extends ConsumerWidget {
  const PantallaDeClinicasDePlataforma({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clinicas = ref.watch(clinicasDePlataformaProvider);
    final planes =
        ref.watch(planesDePlataformaProvider).value ??
        const <PlanDePlataforma>[];
    return Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Clínicas de la plataforma',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              SizedBox(
                width: 180,
                child: FilledButton.icon(
                  onPressed: () => _darDeAlta(context, ref, planes),
                  icon: const Icon(Icons.add_business_outlined),
                  label: const Text('Nueva clínica'),
                ),
              ),
              const SizedBox(width: VetcatEspaciado.s),
              IconButton(
                tooltip: 'Actualizar',
                onPressed: () {
                  ref.invalidate(clinicasDePlataformaProvider);
                  ref.invalidate(planesDePlataformaProvider);
                },
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: VetcatEspaciado.m),
          Expanded(
            child: clinicas.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => VetcatMensaje(
                mensajeDeError(error),
                alReintentar: () =>
                    ref.invalidate(clinicasDePlataformaProvider),
              ),
              data: (lista) => lista.isEmpty
                  ? const Center(child: Text('No hay clínicas registradas.'))
                  : ListView.separated(
                      itemCount: lista.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: VetcatEspaciado.s),
                      itemBuilder: (_, indice) {
                        final clinica = lista[indice];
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
                                        clinica.nombre,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                    ),
                                    EtiquetaDeEstado(
                                      clinica.estado,
                                      tono: tonoDeClinica(clinica.estado),
                                    ),
                                    const SizedBox(width: VetcatEspaciado.s),
                                    TextButton(
                                      onPressed: () => context.go(
                                        Rutas.plataformaClinica(clinica.id),
                                      ),
                                      child: const Text('Ver detalle'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: VetcatEspaciado.s),
                                Text(
                                  'Plan: ${clinica.plan ?? 'sin plan'} · '
                                  'Vigente hasta: ${fechaCorta(clinica.vigenteHasta)}',
                                ),
                                Text(
                                  'Personal activo: ${clinica.usuariosActivos} · '
                                  'Mascotas activas: ${clinica.mascotasActivas}',
                                ),
                                const SizedBox(height: VetcatEspaciado.s),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: () => _asignar(
                                          context,
                                          ref,
                                          clinica,
                                          planes,
                                        ),
                                        child: const Text('Asignar plan'),
                                      ),
                                    ),
                                    const SizedBox(width: VetcatEspaciado.s),
                                    Expanded(
                                      child: FilledButton.tonal(
                                        onPressed: () =>
                                            _pagar(context, ref, clinica),
                                        child: const Text('Registrar pago'),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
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

  Future<void> _darDeAlta(
    BuildContext context,
    WidgetRef ref,
    List<PlanDePlataforma> planes,
  ) async {
    final resultado = await showDialog<AltaRealizada>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DialogoDeAltaDeClinica(planes: planes),
    );
    if (resultado == null || !context.mounted) return;
    ref.invalidate(clinicasDePlataformaProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${resultado.clinica.nombre} creada. ${resultado.administrador} '
          'recibirá un correo para fijar su contraseña.',
        ),
      ),
    );
  }

  Future<void> _asignar(
    BuildContext context,
    WidgetRef ref,
    ClinicaDePlataforma clinica,
    List<PlanDePlataforma> planes,
  ) async {
    final resultado = await showDialog<PlanAsignado>(
      context: context,
      builder: (_) => DialogoDeAsignacion(clinica: clinica, planes: planes),
    );
    if (resultado == null || !context.mounted) return;
    ref.invalidate(clinicasDePlataformaProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Plan ${resultado.planNombre} asignado a ${resultado.clinicaNombre}.',
        ),
      ),
    );
  }

  Future<void> _pagar(
    BuildContext context,
    WidgetRef ref,
    ClinicaDePlataforma clinica,
  ) async {
    final resultado = await showDialog<PagoPlan>(
      context: context,
      builder: (_) => DialogoDePago(clinica: clinica),
    );
    if (resultado == null || !context.mounted) return;
    ref.invalidate(clinicasDePlataformaProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Pago registrado. Vigencia hasta ${fechaCorta(resultado.vigenteHasta)}'
          '${resultado.reactivada ? ' (clínica reactivada)' : ''}.',
        ),
      ),
    );
  }
}

/// Asignar o cambiar el plan de una clínica.
class DialogoDeAsignacion extends ConsumerStatefulWidget {
  const DialogoDeAsignacion({
    required this.clinica,
    required this.planes,
    super.key,
  });

  final ClinicaDePlataforma clinica;
  final List<PlanDePlataforma> planes;

  @override
  ConsumerState<DialogoDeAsignacion> createState() =>
      _DialogoDeAsignacionState();
}

class _DialogoDeAsignacionState extends ConsumerState<DialogoDeAsignacion> {
  int? _planId;
  bool _guardando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final actual = widget.planes
        .where((plan) => plan.nombre == widget.clinica.plan)
        .firstOrNull;
    _planId = actual?.id ?? widget.planes.firstOrNull?.id;
  }

  Future<void> _guardar() async {
    final planId = _planId;
    if (planId == null) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      final resultado = await ref
          .read(repositorioDePlataformaProvider)
          .asignarPlan(clinicaId: widget.clinica.id, planId: planId);
      if (!mounted) return;
      Navigator.of(context).pop(resultado);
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
    title: Text('Asignar plan a ${widget.clinica.nombre}'),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.planes.isEmpty)
            const Text('Primero crea un plan en el catálogo.')
          else
            DropdownButtonFormField<int>(
              initialValue: _planId,
              decoration: const InputDecoration(labelText: 'Plan'),
              items: [
                for (final plan in widget.planes)
                  DropdownMenuItem(
                    value: plan.id,
                    child: Text(
                      '${plan.nombre}${plan.activo ? '' : ' (inactivo)'}',
                    ),
                  ),
              ],
              onChanged: (valor) => setState(() => _planId = valor),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: VetcatEspaciado.s),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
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
          onPressed: _guardando || _planId == null ? null : _guardar,
          child: Text(_guardando ? 'Guardando…' : 'Asignar'),
        ),
      ),
    ],
  );
}

/// Registrar el pago del plan y ver la vigencia resultante.
class DialogoDePago extends ConsumerStatefulWidget {
  const DialogoDePago({required this.clinica, super.key});

  final ClinicaDePlataforma clinica;

  @override
  ConsumerState<DialogoDePago> createState() => _DialogoDePagoState();
}

class _DialogoDePagoState extends ConsumerState<DialogoDePago> {
  final _formulario = GlobalKey<FormState>();
  final _monto = TextEditingController();
  late final TextEditingController _desde;
  late final TextEditingController _hasta;
  bool _guardando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final hoy = DateTime.now();
    _desde = TextEditingController(text: _fechaIso(hoy));
    _hasta = TextEditingController(
      text: _fechaIso(hoy.add(const Duration(days: 30))),
    );
  }

  @override
  void dispose() {
    _monto.dispose();
    _desde.dispose();
    _hasta.dispose();
    super.dispose();
  }

  String? _validarMonto(String? texto) {
    final valor = double.tryParse((texto ?? '').replaceAll(',', '.'));
    if (valor == null || valor < 0) return 'Escribe un monto válido';
    return null;
  }

  String? _validarFecha(String? texto) {
    if (DateTime.tryParse((texto ?? '').trim()) == null) {
      return 'Usa el formato AAAA-MM-DD';
    }
    return null;
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) return;
    final desde = DateTime.parse(_desde.text.trim());
    final hasta = DateTime.parse(_hasta.text.trim());
    if (!hasta.isAfter(desde)) {
      setState(() => _error = 'El periodo debe terminar después de empezar.');
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      final resultado = await ref
          .read(repositorioDePlataformaProvider)
          .registrarPago(
            widget.clinica.id,
            PagoPlanRequest(
              monto: double.parse(_monto.text.trim().replaceAll(',', '.')),
              periodoDesde: _desde.text.trim(),
              periodoHasta: _hasta.text.trim(),
            ),
          );
      if (!mounted) return;
      Navigator.of(context).pop(resultado);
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
    title: Text('Registrar pago de ${widget.clinica.nombre}'),
    content: SizedBox(
      width: 420,
      child: Form(
        key: _formulario,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _monto,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Monto'),
              validator: _validarMonto,
            ),
            const SizedBox(height: VetcatEspaciado.m),
            TextFormField(
              controller: _desde,
              decoration: const InputDecoration(
                labelText: 'Periodo desde',
                hintText: 'AAAA-MM-DD',
              ),
              validator: _validarFecha,
            ),
            const SizedBox(height: VetcatEspaciado.m),
            TextFormField(
              controller: _hasta,
              decoration: const InputDecoration(
                labelText: 'Periodo hasta',
                hintText: 'AAAA-MM-DD',
              ),
              validator: _validarFecha,
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: VetcatEspaciado.s),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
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
        width: 140,
        child: FilledButton(
          onPressed: _guardando ? null : _guardar,
          child: Text(_guardando ? 'Registrando…' : 'Registrar'),
        ),
      ),
    ],
  );
}
