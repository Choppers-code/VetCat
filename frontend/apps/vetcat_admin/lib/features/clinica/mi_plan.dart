import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_plan.dart';
import '../../datos/proveedores.dart';
import '../comunes.dart';

/// «Mi plan» de la clínica activa: vigencia, funciones y uso de límites.
/// Solo lo ve `clinica_admin` (la guarda del router y el backend lo deciden).
class PantallaMiPlan extends ConsumerWidget {
  const PantallaMiPlan({super.key});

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
        data: (ficha) => ListView(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Mi plan',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Actualizar',
                  onPressed: () => ref.invalidate(miPlanProvider),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: VetcatEspaciado.m),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(VetcatEspaciado.m),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            ficha.nombre,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        _EstadoDeVigencia(ficha.vigencia),
                      ],
                    ),
                    const SizedBox(height: VetcatEspaciado.s),
                    Text('Vigente hasta: ${fechaCorta(ficha.vigencia.hasta)}'),
                    Text('Días restantes: ${ficha.vigencia.diasRestantes}'),
                  ],
                ),
              ),
            ),
            if (ficha.vigencia.enGracia) ...[
              const SizedBox(height: VetcatEspaciado.m),
              const AvisoDeEstado(
                'Tu plan venció y la clínica sigue funcionando durante el '
                'periodo de gracia de 3 días. Pide a la plataforma que '
                'registre el pago para no perder el acceso.',
                fondo: VetcatColores.durazno,
                color: VetcatColores.aviso,
              ),
            ],
            if (ficha.vigencia.vencida) ...[
              const SizedBox(height: VetcatEspaciado.m),
              const AvisoDeEstado(
                'El plan venció. Pide a la plataforma que registre el pago.',
                fondo: VetcatColores.error,
                color: VetcatColores.sobreEstado,
              ),
            ],
            const SizedBox(height: VetcatEspaciado.l),
            Text(
              'Funciones incluidas',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: VetcatEspaciado.s),
            if (ficha.funciones.isEmpty)
              const Text('Este plan no incluye funciones opcionales.')
            else
              Wrap(
                spacing: VetcatEspaciado.s,
                runSpacing: VetcatEspaciado.s,
                children: [
                  for (final funcion in ficha.funciones)
                    Chip(label: Text(_nombreDeFuncion(funcion))),
                ],
              ),
            const SizedBox(height: VetcatEspaciado.l),
            Text(
              'Uso de los límites',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: VetcatEspaciado.s),
            if (ficha.limites.isEmpty)
              const Text('Este plan no tiene límites configurados.')
            else
              for (final limite in ficha.limites) BarraDeLimite(limite: limite),
          ],
        ),
      ),
    );
  }
}

class _EstadoDeVigencia extends StatelessWidget {
  const _EstadoDeVigencia(this.vigencia);

  final VigenciaDePlan vigencia;

  @override
  Widget build(BuildContext context) {
    if (vigencia.vencida) {
      return const EtiquetaDeEstado('Vencido', tono: TonoDeEstado.malo);
    }
    if (vigencia.enGracia) {
      return const EtiquetaDeEstado('En gracia', tono: TonoDeEstado.aviso);
    }
    return const EtiquetaDeEstado('Vigente', tono: TonoDeEstado.bueno);
  }
}

/// Uso de un recurso frente a su límite; sin tope, solo el uso.
class BarraDeLimite extends StatelessWidget {
  const BarraDeLimite({required this.limite, super.key});

  final UsoDeLimite limite;

  @override
  Widget build(BuildContext context) {
    final avance = limite.avance;
    return Padding(
      padding: const EdgeInsets.only(bottom: VetcatEspaciado.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(_nombreDeRecurso(limite.recurso))),
              Text(
                avance == null
                    ? '${limite.uso} (sin límite)'
                    : '${limite.uso} / ${limite.maximo}',
              ),
            ],
          ),
          if (avance != null) ...[
            const SizedBox(height: VetcatEspaciado.xs),
            ClipRRect(
              borderRadius: BorderRadius.circular(VetcatRadios.s),
              child: LinearProgressIndicator(value: avance, minHeight: 8),
            ),
          ],
        ],
      ),
    );
  }
}

String _nombreDeFuncion(String funcion) => switch (funcion) {
  'portal_cliente' => 'Portal del cliente',
  'recordatorios' => 'Recordatorios',
  'ventas' => 'Ventas',
  'turno_caja' => 'Turno de caja',
  'inventario' => 'Inventario',
  'visitas_domicilio' => 'Visitas a domicilio',
  'reportes' => 'Reportes',
  _ => funcion,
};

String _nombreDeRecurso(String recurso) => switch (recurso) {
  'usuarios' => 'Usuarios',
  'veterinarios' => 'Veterinarios',
  'mascotas' => 'Mascotas',
  _ => recurso,
};
