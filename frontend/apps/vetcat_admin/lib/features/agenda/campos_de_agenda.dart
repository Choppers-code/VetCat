import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';

String _hora(DateTime h) =>
    '${h.hour.toString().padLeft(2, '0')}:${h.minute.toString().padLeft(2, '0')}';

/// Desplegable de consultorio o veterinario para pedir franjas. Si el valor
/// de partida ya no se ofrece (baja, agenda ajena) se vacía; si queda una
/// sola opción, se elige sola.
class SelectorDeAgenda<T> extends StatelessWidget {
  const SelectorDeAgenda({
    required this.etiqueta,
    required this.datos,
    required this.visible,
    required this.valor,
    required this.id,
    required this.nombre,
    required this.alElegir,
    super.key,
  });

  final String etiqueta;
  final AsyncValue<List<T>> datos;
  final bool Function(T) visible;
  final int? valor;
  final int Function(T) id;
  final String Function(T) nombre;
  final void Function(int?) alElegir;

  @override
  Widget build(BuildContext context) => datos.when(
    loading: () => const LinearProgressIndicator(),
    error: (e, _) => Text('$etiqueta: ${mensajeDeError(e)}'),
    data: (todos) {
      final lista = todos.where(visible).toList();
      final existe = lista.any((e) => id(e) == valor);
      final corregido = existe
          ? valor
          : lista.length == 1
          ? id(lista.single)
          : null;
      if (corregido != valor) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) alElegir(corregido);
        });
      }
      return DropdownButtonFormField<int>(
        key: ValueKey('$etiqueta-$corregido'),
        initialValue: corregido,
        isExpanded: true,
        decoration: InputDecoration(labelText: etiqueta),
        items: [
          for (final e in lista)
            DropdownMenuItem(
              value: id(e),
              child: Text(nombre(e), overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: alElegir,
      );
    },
  );
}

/// Franjas libres de `GET /disponibilidad`: solo las que manda el backend.
/// [franjas] es `null` mientras falte algún dato para pedirlas.
class SeccionDeFranjas extends StatelessWidget {
  const SeccionDeFranjas({
    required this.franjas,
    required this.cargando,
    required this.elegida,
    required this.alElegir,
    super.key,
  });

  final List<FranjaDisponible>? franjas;
  final bool cargando;
  final FranjaDisponible? elegida;
  final ValueChanged<FranjaDisponible> alElegir;

  @override
  Widget build(BuildContext context) {
    final lista = franjas;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Horarios libres', style: Theme.of(context).textTheme.titleSmall),
        if (cargando)
          const LinearProgressIndicator()
        else if (lista == null)
          const Text(
            'Elige día, consultorio y veterinario para ver los horarios.',
          )
        else if (lista.isEmpty)
          const Text('No hay horarios libres ese día.')
        else
          Wrap(
            spacing: VetcatEspaciado.s,
            runSpacing: VetcatEspaciado.xs,
            children: [
              for (final f in lista)
                ChoiceChip(
                  label: Text(_hora(f.inicio)),
                  selected: elegida?.inicioTexto == f.inicioTexto,
                  onSelected: (_) => alElegir(f),
                ),
            ],
          ),
      ],
    );
  }
}
