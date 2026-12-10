package com.vetcat.sesion;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.vetcat.security.LimiteExcedidoException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.Test;

/** Ventana del límite de login: máximo por IP, claves separadas y reinicio al vencer. */
class LimiteDeLoginTest {

  private final RelojDePrueba reloj = new RelojDePrueba(Instant.parse("2026-12-10T10:00:00Z"));
  private final LimiteDeLogin limite =
      new LimiteDeLogin(new LimiteDeLoginProperties(2, Duration.ofMinutes(1)), reloj);

  @Test
  void el_tercer_intento_de_la_ventana_se_rechaza() {
    assertThatCode(() -> limite.exigir("10.0.0.1")).doesNotThrowAnyException();
    assertThatCode(() -> limite.exigir("10.0.0.1")).doesNotThrowAnyException();
    assertThatThrownBy(() -> limite.exigir("10.0.0.1")).isInstanceOf(LimiteExcedidoException.class);
  }

  @Test
  void cada_ip_tiene_su_cuenta() {
    limite.exigir("10.0.0.1");
    limite.exigir("10.0.0.1");

    assertThatCode(() -> limite.exigir("10.0.0.2")).doesNotThrowAnyException();
  }

  @Test
  void al_vencer_la_ventana_se_vuelve_a_permitir() {
    limite.exigir("10.0.0.1");
    limite.exigir("10.0.0.1");
    assertThatThrownBy(() -> limite.exigir("10.0.0.1"))
        .isInstanceOf(LimiteExcedidoException.class)
        .satisfies(
            error ->
                assertThat(((LimiteExcedidoException) error).segundosParaReintentar())
                    .isBetween(1L, 60L));

    reloj.avanzar(Duration.ofMinutes(1));

    assertThatCode(() -> limite.exigir("10.0.0.1")).doesNotThrowAnyException();
  }

  @Test
  void rechaza_configuracion_invalida() {
    assertThatThrownBy(() -> new LimiteDeLoginProperties(0, Duration.ofMinutes(1)))
        .isInstanceOf(IllegalArgumentException.class);
    assertThatThrownBy(() -> new LimiteDeLoginProperties(10, Duration.ofMillis(500)))
        .isInstanceOf(IllegalArgumentException.class);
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
