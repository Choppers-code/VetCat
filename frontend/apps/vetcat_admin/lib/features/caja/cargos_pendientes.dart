import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_caja.dart';
import '../../datos/proveedores.dart';
import '../comunes.dart';
import 'tickets.dart';

/// Cargos en borrador pendientes de cobro (FAC-002 y VAC-006): los que dejó
/// una vacuna o se abrieron a mano, con filtros por propietario y mascota.
/// Aquí solo se listan; cobrar se hace siempre dentro del ticket.
class PestanaDeCargosPendientes extends ConsumerStatefulWidget {
  const PestanaDeCargosPendientes({super.key});

  @override
  ConsumerState<PestanaDeCargosPendientes> createState() =>
      _PestanaDeCargosPendientesState();
}

class _PestanaDeCargosPendientesState
    extends ConsumerState<PestanaDeCargosPendientes> {
  final _propietario = TextEditingController();
  final _mascota = TextEditingController();
  FiltrosDeCargosPendientes _filtros = sinFiltrosDeCargos;
  String? _errorDeFiltros;

  @override
  void dispose() {
    _propietario.dispose();
    _mascota.dispose();
    super.dispose();
  }

  static int? _entero(TextEditingController campo) =>
      int.tryParse(campo.text.trim());

  void _buscar() {
    final propietario = _entero(_propietario);
    final mascota = _entero(_mascota);
    final invalido =
        (_propietario.text.trim().isNotEmpty && propietario == null) ||
        (_mascota.text.trim().isNotEmpty && mascota == null);
    if (invalido) {
      setState(
        () => _errorDeFiltros =
            'El propietario y la mascota van por id numérico.',
      );
      return;
    }
    setState(() {
      _errorDeFiltros = null;
      _filtros = (propietarioId: propietario, mascotaId: mascota);
    });
  }

  void _limpiar() {
    _propietario.clear();
    _mascota.clear();
    setState(() {
      _errorDeFiltros = null;
      _filtros = sinFiltrosDeCargos;
    });
  }

  /// Abre el ticket del cargo con el flujo de caja de siempre y, al cerrar,
  /// refresca: si el cargo ya no está pendiente (se cobró, se canceló o se
  /// descartó), se explica en lugar de dejarlo en la lista.
  Future<void> _abrir(CargoPendiente cargo) async {
    await showDialog<void>(
      context: context,
      builder: (_) => DialogoTicketDetalle(ticketId: cargo.id),
    );
    if (!mounted) return;
    ref.invalidate(cargosPendientesDeCajaProvider(_filtros));
    try {
      final lista = await ref.read(
        cargosPendientesDeCajaProvider(_filtros).future,
      );
      if (!mounted) return;
      if (!lista.any((pendiente) => pendiente.id == cargo.id)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'El cargo #${cargo.id} ya no está pendiente; la lista se '
              'actualizó.',
            ),
          ),
        );
      }
    } on Object {
      // El fallo se muestra en la propia lista, con su botón de reintento.
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cargos = ref.watch(cargosPendientesDeCajaProvider(_filtros));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: VetcatEspaciado.s,
          runSpacing: VetcatEspaciado.s,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 160,
              child: _campo(_propietario, 'Propietario (id)'),
            ),
            SizedBox(width: 160, child: _campo(_mascota, 'Mascota (id)')),
            FilledButton.tonal(onPressed: _buscar, child: const Text('Buscar')),
            TextButton(onPressed: _limpiar, child: const Text('Limpiar')),
          ],
        ),
        if (_errorDeFiltros != null)
          Padding(
            padding: const EdgeInsets.only(top: VetcatEspaciado.s),
            child: Text(
              _errorDeFiltros!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        const SizedBox(height: VetcatEspaciado.m),
        Expanded(
          child: cargos.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => VetcatMensaje(
              mensajeDeError(error),
              alReintentar: () =>
                  ref.invalidate(cargosPendientesDeCajaProvider(_filtros)),
            ),
            data: (lista) => lista.isEmpty
                ? const Center(
                    child: Text(
                      'No hay cargos pendientes con esos filtros. Los cargos '
                      'nacen al aplicar una vacuna o al abrir un borrador.',
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.separated(
                    itemCount: lista.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: VetcatEspaciado.s),
                    itemBuilder: (_, indice) {
                      final cargo = lista[indice];
                      return Card(
                        child: ListTile(
                          onTap: () => _abrir(cargo),
                          leading: Icon(
                            cargo.origen == 'VACUNA'
                                ? Icons.vaccines_outlined
                                : Icons.point_of_sale_outlined,
                          ),
                          title: Row(
                            children: [
                              Expanded(child: Text(cargo.conceptosResumen)),
                              EtiquetaDeEstado(
                                cargo.origenVisible,
                                tono: cargo.origen == 'VACUNA'
                                    ? TonoDeEstado.aviso
                                    : TonoDeEstado.neutro,
                              ),
                            ],
                          ),
                          subtitle: Text(
                            [
                              'Mascota #${cargo.mascotaId ?? '—'}',
                              'Propietario #${cargo.propietarioId ?? '—'}',
                              fechaYHora(cargo.creadoEn),
                            ].join(' · '),
                          ),
                          trailing: Text(
                            cargo.importe.formato,
                            style: const TextStyle(
                              fontWeight: VetcatTipografia.pesoEnfasis,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Widget _campo(TextEditingController controlador, String etiqueta) =>
      TextField(
        controller: controlador,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: etiqueta),
        onSubmitted: (_) => _buscar(),
      );
}
