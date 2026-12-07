import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../sesion/controlador_de_sesion.dart';
import '../comunes.dart';

/// Selector de clínica: abre el token de clínica con la identidad de Keycloak.
class PantallaDeClinicas extends ConsumerWidget {
  const PantallaDeClinicas({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(sesionProvider);
    if (estado is! ConSesion) return const SizedBox.shrink();
    return ListView(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      children: [
        Text('Clínicas', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: VetcatEspaciado.s),
        const Text(
          'Elige con qué clínica trabajas. El token dura 15 minutos: si vence, '
          'se reabre solo con tu sesión de Keycloak.',
        ),
        const SizedBox(height: VetcatEspaciado.l),
        if (estado.clinicas.isEmpty)
          const Text('Aún no perteneces a ninguna clínica.')
        else
          for (final clinica in estado.clinicas) ...[
            _TarjetaDeClinica(
              clinica: clinica,
              enUso: estado.clinica?.clinicaId == clinica.id,
              alEntrar: () => _entrar(context, ref, clinica),
            ),
            const SizedBox(height: VetcatEspaciado.s),
          ],
      ],
    );
  }

  Future<void> _entrar(
    BuildContext context,
    WidgetRef ref,
    ClinicaDelUsuario clinica,
  ) async {
    final aviso = await ref
        .read(sesionProvider.notifier)
        .abrirClinica(clinica.id);
    if (aviso == null || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(aviso)));
  }
}

class _TarjetaDeClinica extends StatelessWidget {
  const _TarjetaDeClinica({
    required this.clinica,
    required this.enUso,
    required this.alEntrar,
  });

  final ClinicaDelUsuario clinica;
  final bool enUso;
  final VoidCallback alEntrar;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      title: Row(
        children: [
          Expanded(child: Text(clinica.nombre)),
          EtiquetaDeEstado(
            clinica.estado,
            tono: clinica.activa
                ? TonoDeEstado.bueno
                : clinica.suspendida
                ? TonoDeEstado.aviso
                : TonoDeEstado.neutro,
          ),
        ],
      ),
      subtitle: Text('Roles: ${clinica.roles.join(', ')}'),
      trailing: enUso
          ? const EtiquetaDeEstado('En uso', tono: TonoDeEstado.bueno)
          : SizedBox(
              width: 150,
              child: FilledButton.tonal(
                onPressed: clinica.activa ? alEntrar : null,
                child: Text(clinica.activa ? 'Entrar' : 'No disponible'),
              ),
            ),
    ),
  );
}
