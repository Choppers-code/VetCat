package com.vetcat.vacunas;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.vetcat.vacunas.service.CalculoProximaDosis;
import com.vetcat.vacunas.service.VacunasException;
import java.time.LocalDate;
import java.util.List;
import org.junit.jupiter.api.Test;

/** Cálculo de la próxima dosis (VAC-003 y VAC-004): días calendario y ajuste manual. */
class CalculoProximaDosisTest {

  @Test
  void suma_dias_calendario_y_cruza_el_ano() {
    assertThat(CalculoProximaDosis.de(LocalDate.of(2026, 1, 10), 365, null).calculada())
        .isEqualTo(LocalDate.of(2027, 1, 10));
    assertThat(CalculoProximaDosis.de(LocalDate.of(2026, 12, 20), 30, null).calculada())
        .isEqualTo(LocalDate.of(2027, 1, 19));
  }

  @Test
  void el_29_de_febrero_suma_dias_y_no_meses() {
    assertThat(CalculoProximaDosis.de(LocalDate.of(2024, 2, 29), 365, null).calculada())
        .isEqualTo(LocalDate.of(2025, 2, 28));
    assertThat(CalculoProximaDosis.de(LocalDate.of(2024, 2, 29), 1, null).calculada())
        .isEqualTo(LocalDate.of(2024, 3, 1));
  }

  @Test
  void el_ajuste_debe_ser_estrictamente_posterior_a_la_aplicacion() {
    for (LocalDate invalida : List.of(LocalDate.of(2026, 1, 10), LocalDate.of(2026, 1, 9))) {
      assertThatThrownBy(() -> CalculoProximaDosis.de(LocalDate.of(2026, 1, 10), 365, invalida))
          .isInstanceOf(VacunasException.class)
          .hasMessageContaining("posterior");
    }
  }
}
