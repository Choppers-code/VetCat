import 'package:flutter/material.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

// Mismos textos y colores que la agenda de la app
// (`vetcat_app/lib/features/agenda/estilo_de_cita.dart`), para que una cita se
// lea igual en los dos clientes.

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
