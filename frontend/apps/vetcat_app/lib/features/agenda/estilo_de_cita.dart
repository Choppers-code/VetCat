import 'package:flutter/material.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

/// Texto del estado: el color nunca es lo único que lo distingue (AGE-012).
String textoDeEstado(EstadoDeCita estado) => switch (estado) {
  EstadoDeCita.pendiente => 'Pendiente',
  EstadoDeCita.confirmada => 'Confirmada',
  EstadoDeCita.atendida => 'Atendida',
  EstadoDeCita.noAsistio => 'No asistió',
  EstadoDeCita.cancelada => 'Cancelada',
};

Color colorDeEstado(EstadoDeCita estado) => switch (estado) {
  EstadoDeCita.pendiente => VetcatColores.aviso,
  EstadoDeCita.confirmada => VetcatColores.principal,
  EstadoDeCita.atendida => VetcatColores.exito,
  EstadoDeCita.noAsistio => VetcatColores.textoSecundario,
  EstadoDeCita.cancelada => VetcatColores.error,
};

/// Color fijo por veterinario: depende solo de su id, así que no cambia al
/// moverse de día ni al filtrar.
Color colorDeVeterinario(int id) =>
    VetcatAgenda.veterinarios[id % VetcatAgenda.veterinarios.length];

/// Nombre del veterinario cuando el contrato lo trae; si no, su id.
String nombreDeVeterinario(int id, [String? nombre]) =>
    nombre ?? 'Veterinario $id';

/// Estado de la cita con texto y color.
class EtiquetaDeEstado extends StatelessWidget {
  const EtiquetaDeEstado(this.estado, {super.key});

  final EstadoDeCita estado;

  @override
  Widget build(BuildContext context) => Chip(
    label: Text(textoDeEstado(estado)),
    backgroundColor: colorDeEstado(estado),
    labelStyle: const TextStyle(color: VetcatColores.sobreEstado),
    side: BorderSide.none,
  );
}
