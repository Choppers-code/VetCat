package com.vetcat.sesion;

import com.vetcat.security.LimiteExcedidoException;
import java.time.Clock;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicLong;
import org.springframework.stereotype.Component;

/**
 * Límite de intentos de login en memoria por IP, con ventana fija.
 *
 * <p>Primera barrera contra quien prueba contraseñas en bucle; Keycloak además bloquea la cuenta.
 * Cuenta por instancia, como el límite de búsquedas: con varias réplicas hace falta también un
 * límite en la puerta de entrada. La clave es la IP del cliente, nunca el correo, para no dejar que
 * alguien bloquee la cuenta de otra persona.
 */
@Component
public class LimiteDeLogin {

  /** Cada cuántos intentos se limpian las ventanas vencidas. */
  private static final int CADA_CUANTOS_LIMPIA = 256;

  private final ConcurrentHashMap<String, Ventana> ventanas = new ConcurrentHashMap<>();
  private final AtomicLong intentos = new AtomicLong();
  private final LimiteDeLoginProperties propiedades;
  private final Clock reloj;

  public LimiteDeLogin(LimiteDeLoginProperties propiedades, Clock reloj) {
    this.propiedades = propiedades;
    this.reloj = reloj;
  }

  /**
   * Cuenta un intento de login de una IP.
   *
   * @throws LimiteExcedidoException si la ventana ya alcanzó el máximo
   */
  public void exigir(String ip) {
    long numero = ventanaActual();
    String clave = ip == null || ip.isBlank() ? "desconocida" : ip;
    Ventana contada =
        ventanas.compute(
            clave,
            (ignorada, anterior) ->
                anterior == null || anterior.numero() != numero
                    ? new Ventana(numero, 1)
                    : new Ventana(numero, anterior.cuenta() + 1));
    if (intentos.incrementAndGet() % CADA_CUANTOS_LIMPIA == 0) {
      limpiar(numero);
    }
    if (contada.cuenta() > propiedades.maximo()) {
      throw new LimiteExcedidoException(segundosHastaLaSiguiente(numero));
    }
  }

  private long ventanaActual() {
    return reloj.millis() / propiedades.ventana().toMillis();
  }

  private void limpiar(long numero) {
    ventanas.entrySet().removeIf(entrada -> entrada.getValue().numero() < numero);
  }

  private long segundosHastaLaSiguiente(long numero) {
    long fin = (numero + 1) * propiedades.ventana().toMillis();
    return Math.max(1, Math.ceilDiv(fin - reloj.millis(), 1000));
  }

  private record Ventana(long numero, long cuenta) {}
}
