import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../navegacion/destinos.dart';
import '../../sesion/controlador_de_sesion.dart';

class PantallaDeInicio extends ConsumerWidget {
  const PantallaDeInicio({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(sesionProvider);
    if (estado is! ConSesion) return const SizedBox.shrink();
    final clinica = estado.clinica;
    final accesos = <Widget>[
      if (estado.esSuperAdmin)
        _Acceso(
          titulo: 'Clínicas de la plataforma',
          texto: 'Estado, plan, vigencia y uso de cada clínica.',
          icono: Icons.business_outlined,
          alTocar: () => context.go(Rutas.plataformaClinicas),
        ),
      if (estado.esSuperAdmin)
        _Acceso(
          titulo: 'Planes',
          texto: 'Catálogo de planes, funciones y límites.',
          icono: Icons.card_membership_outlined,
          alTocar: () => context.go(Rutas.plataformaPlanes),
        ),
      if (estado.clinicas.isNotEmpty)
        _Acceso(
          titulo: 'Clínicas',
          texto: 'Elige la clínica con la que trabajas.',
          icono: Icons.local_hospital_outlined,
          alTocar: () => context.go(Rutas.clinicas),
        ),
      if (estado.esAdminDeClinica)
        _Acceso(
          titulo: 'Mi plan',
          texto: 'Vigencia, funciones y límites de tu clínica.',
          icono: Icons.workspace_premium_outlined,
          alTocar: () => context.go(Rutas.miPlan),
        ),
    ];
    return ListView(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      children: [
        Text('Inicio', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: VetcatEspaciado.s),
        Text(
          clinica == null
              ? 'Trabajas en la plataforma.'
              : 'Estás en ${clinica.nombre}.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: VetcatEspaciado.l),
        if (accesos.isEmpty)
          const Text(
            'Tu usuario no tiene acceso a ninguna sección de la consola.',
          )
        else
          Wrap(
            spacing: VetcatEspaciado.m,
            runSpacing: VetcatEspaciado.m,
            children: accesos,
          ),
      ],
    );
  }
}

class _Acceso extends StatelessWidget {
  const _Acceso({
    required this.titulo,
    required this.texto,
    required this.icono,
    required this.alTocar,
  });

  final String titulo;
  final String texto;
  final IconData icono;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: alTocar,
      borderRadius: BorderRadius.circular(VetcatRadios.xl),
      child: SizedBox(
        width: 280,
        child: Padding(
          padding: const EdgeInsets.all(VetcatEspaciado.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icono, color: VetcatColores.principal),
              const SizedBox(height: VetcatEspaciado.s),
              Text(titulo, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: VetcatEspaciado.xs),
              Text(texto, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
      ),
    ),
  );
}
