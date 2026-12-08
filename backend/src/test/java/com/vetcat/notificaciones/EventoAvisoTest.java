package com.vetcat.notificaciones;

import static org.assertj.core.api.Assertions.assertThat;

import com.vetcat.notificaciones.service.DetalleAviso;
import com.vetcat.notificaciones.service.EventoAviso;
import org.junit.jupiter.api.Test;

/** El texto de bandeja lleva el detalle; el de push se queda general (NOT-008/FR-005). */
class EventoAvisoTest {

  private static final DetalleAviso DETALLE =
      new DetalleAviso(
          "Luna", "04/01/2027 10:00", "CONFIRMADA", "04/01/2027 12:00", "APROBADA", "Cirugía");

  @Test
  void el_texto_de_la_bandeja_incluye_el_detalle() {
    assertThat(EventoAviso.CITA_CANCELADA_POR_BLOQUEO.texto(DETALLE))
        .contains("Luna", "04/01/2027 10:00", "Cirugía");
  }

  @Test
  void el_texto_del_push_no_lleva_el_detalle_ni_datos_clinicos() {
    for (EventoAviso evento : EventoAviso.values()) {
      assertThat(evento.textoPush())
          .doesNotContain("Luna", "04/01/2027", "CONFIRMADA", "APROBADA", "Cirugía");
    }
  }

  @Test
  void el_detalle_se_recorta_al_maximo_de_la_columna() {
    String largo = "x".repeat(600);
    assertThat(
            EventoAviso.CITA_CANCELADA.texto(new DetalleAviso(null, null, null, null, null, largo)))
        .hasSize(500);
  }
}
