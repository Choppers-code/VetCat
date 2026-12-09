package com.vetcat.security;

import java.time.Clock;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicLong;
import org.springframework.stereotype.Component;

/**
 * Límite de peticiones en memoria por clínica y usuario, con ventana fija.
 *
 * <p>Cuenta por instancia: con varias instancias de la API cada una lleva su cuenta, así que no
 * sustituye a un límite compartido en la puerta de entrada. Es una primera barrera contra un
 * cliente que repite la búsqueda en bucle, no un control distribuido.
 *
 * <p>La clave la forman la clínica y el usuario, que quien llama toma del tenant ya validado y del
 * JWT; nunca datos de la petición. Las ventanas vencidas se barren cada cierto número de peticiones
 * para que el mapa no crezca sin fin.
 */
@Component
public class LimiteDeTasa {

  /** Cada cuántas peticiones se limpian las ventanas vencidas. */
  private static final int CADA_CUANTAS_LIMPIA = 256;

  private final ConcurrentHashMap<String, Ventana> ventanas = new ConcurrentHashMap<>();
  private final AtomicLong peticiones = new AtomicLong();
  private final LimiteDeTasaProperties propiedades;
  private final Clock reloj;

  public LimiteDeTasa(LimiteDeTasaProperties propiedades, Clock reloj) {
    this.propiedades = propiedades;
    this.reloj = reloj;
  }

  /**
   * Cuenta una petición del usuario en una clínica.
   *
   * @throws LimiteExcedidoException si la ventana ya alcanzó el máximo
   */
  public void exigir(long clinica, String usuario) {
    long ventana = ventanaActual();
    Ventana contada =
        ventanas.compute(
            clinica + ":" + usuario,
            (clave, anterior) ->
                anterior == null || anterior.numero() != ventana
                    ? new Ventana(ventana, 1)
                    : new Ventana(ventana, anterior.cuenta() + 1));
    if (peticiones.incrementAndGet() % CADA_CUANTAS_LIMPIA == 0) {
      limpiar(ventana);
    }
    if (contada.cuenta() > propiedades.maximo()) {
      throw new LimiteExcedidoException(segundosHastaLaSiguiente(ventana));
    }
  }

  private long ventanaActual() {
    return reloj.millis() / propiedades.ventana().toMillis();
  }

  /** Fuera de la ventana actual no hay nada que conservar. */
  private void limpiar(long ventana) {
    ventanas.entrySet().removeIf(entrada -> entrada.getValue().numero() < ventana);
  }

  private long segundosHastaLaSiguiente(long ventana) {
    long fin = (ventana + 1) * propiedades.ventana().toMillis();
    return Math.max(1, Math.ceilDiv(fin - reloj.millis(), 1000));
  }

  private record Ventana(long numero, long cuenta) {}
}
