package com.vetcat.security;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.Test;

/** Ventana fija del límite: máximo, claves separadas y limpieza al vencer la ventana. */
class LimiteDeTasaTest {

  private final RelojDePrueba reloj = new RelojDePrueba(Instant.parse("2026-12-09T10:00:00Z"));
  private final LimiteDeTasa limite =
      new LimiteDeTasa(new LimiteDeTasaProperties(2, Duration.ofMinutes(1)), reloj);

  @Test
  void la_tercera_peticion_de_la_ventana_se_rechaza() {
    assertThatCode(() -> limite.exigir(1L, "ana")).doesNotThrowAnyException();
    assertThatCode(() -> limite.exigir(1L, "ana")).doesNotThrowAnyException();
    assertThatThrownBy(() -> limite.exigir(1L, "ana")).isInstanceOf(LimiteExcedidoException.class);
  }

  @Test
  void cada_usuario_y_cada_clinica_tienen_su_cuenta() {
    limite.exigir(1L, "ana");
    limite.exigir(1L, "ana");

    assertThatCode(() -> limite.exigir(1L, "luis")).doesNotThrowAnyException();
    assertThatCode(() -> limite.exigir(2L, "ana")).doesNotThrowAnyException();
  }

  @Test
  void al_vencer_la_ventana_se_vuelve_a_permitir_y_dice_cuando_reintentar() {
    limite.exigir(1L, "ana");
    limite.exigir(1L, "ana");
    assertThatThrownBy(() -> limite.exigir(1L, "ana"))
        .isInstanceOf(LimiteExcedidoException.class)
        .satisfies(
            error ->
                assertThat(((LimiteExcedidoException) error).segundosParaReintentar())
                    .isBetween(1L, 60L));

    reloj.avanzar(Duration.ofMinutes(1));

    assertThatCode(() -> limite.exigir(1L, "ana")).doesNotThrowAnyException();
  }

  /** Reloj que se puede avanzar a mano, para no esperar la ventana real. */
  private static final class RelojDePrueba extends Clock {

    private final AtomicReference<Instant> instante;

    RelojDePrueba(Instant inicial) {
      this.instante = new AtomicReference<>(inicial);
    }

    void avanzar(Duration duracion) {
      instante.updateAndGet(actual -> actual.plus(duracion));
    }

    @Override
    public ZoneId getZone() {
      return ZoneOffset.UTC;
    }

    @Override
    public Clock withZone(ZoneId zona) {
      return this;
    }

    @Override
    public Instant instant() {
      return instante.get();
    }
  }
}
