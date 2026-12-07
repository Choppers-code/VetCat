import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'repositorio_de_expediente.dart';
import 'textos.dart';

/// Lista de versiones de una consulta, de la más reciente a la más antigua
/// (EXP-006). Es de solo lectura: para corregir se vuelve a la consulta y se
/// crea una versión nueva; aquí no se edita ni se borra nada.
class PantallaDeVersiones extends ConsumerWidget {
  const PantallaDeVersiones({required this.consultaId, super.key});

  final int consultaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final versiones = ref.watch(versionesProvider(consultaId));
    return Scaffold(
      appBar: AppBar(title: const Text('Versiones')),
      body: versiones.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => VetcatMensaje(
          textoDeErrorClinico(e),
          alReintentar: () => ref.invalidate(versionesProvider(consultaId)),
        ),
        data: (lista) => lista.isEmpty
            ? const VetcatMensaje('Esta consulta todavía no tiene versiones.')
            : ListView(
                padding: const EdgeInsets.all(VetcatEspaciado.m),
                children: [
                  for (final v in lista)
                    _FilaDeVersion(v, consultaId: consultaId),
                ],
              ),
      ),
    );
  }
}

class _FilaDeVersion extends StatelessWidget {
  const _FilaDeVersion(this.version, {required this.consultaId});

  final ConsultaVersionResumenResponse version;
  final int consultaId;

  @override
  Widget build(BuildContext context) {
    final detalles = [
      if (version.creadaEn != null) cuandoLocal(version.creadaEn!),
      version.camposCambiados.isEmpty
          ? 'Sin cambios de campos'
          : 'Cambió: ${version.camposCambiados.join(', ')}',
    ];
    return Card(
      child: ListTile(
        title: Text('Versión ${version.numero}'),
        subtitle: Text(detalles.join('\n')),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PantallaDeVersion(
              consultaId: consultaId,
              numero: version.numero,
            ),
          ),
        ),
      ),
    );
  }
}

/// Una versión concreta con su contenido completo, en solo lectura: no hay
/// campos editables ni forma de guardar o borrar desde aquí (EXP-006).
class PantallaDeVersion extends ConsumerWidget {
  const PantallaDeVersion({
    required this.consultaId,
    required this.numero,
    super.key,
  });

  final int consultaId;
  final int numero;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clave = (consultaId: consultaId, numero: numero);
    final version = ref.watch(versionProvider(clave));
    return Scaffold(
      appBar: AppBar(title: Text('Versión $numero')),
      body: version.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => VetcatMensaje(
          textoDeErrorClinico(e),
          alReintentar: () => ref.invalidate(versionProvider(clave)),
        ),
        data: (v) => ListView(
          padding: const EdgeInsets.all(VetcatEspaciado.m),
          children: [
            Text(
              'Solo lectura: las versiones no se editan ni se borran.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (v.creadaEn != null)
              Text('Guardada el ${cuandoLocal(v.creadaEn!)}'),
            const SizedBox(height: VetcatEspaciado.m),
            _Dato('Motivo', v.motivo),
            _Dato('Peso (kg)', v.pesoKg?.toString()),
            _Dato('Temperatura (°C)', v.temperaturaC?.toString()),
            _Dato('Anamnesis', v.anamnesis),
            _Dato('Exploración', v.exploracion),
            _Lista('Diagnósticos', v.diagnosticos),
            _Lista('Tratamientos', v.tratamientos),
            _Lista('Notas', v.notas),
            _Medicamentos(v.medicamentos),
          ],
        ),
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato(this.etiqueta, this.valor);

  final String etiqueta;
  final String? valor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: VetcatEspaciado.s),
    child: Text('$etiqueta: ${valor ?? '—'}'),
  );
}

class _Lista extends StatelessWidget {
  const _Lista(this.titulo, this.elementos);

  final String titulo;
  final List<String> elementos;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: VetcatEspaciado.s),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: Theme.of(context).textTheme.titleSmall),
        if (elementos.isEmpty)
          const Text('—')
        else
          for (final e in elementos) Text('• $e'),
      ],
    ),
  );
}

class _Medicamentos extends StatelessWidget {
  const _Medicamentos(this.medicamentos);

  final List<MedicamentoResponse> medicamentos;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Medicamentos', style: Theme.of(context).textTheme.titleSmall),
      if (medicamentos.isEmpty) const Text('—'),
      for (final m in medicamentos)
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
    ],
  );
}
