package com.vetcat.security;

/** Se agotó la ventana del límite de peticiones (429). */
public class LimiteExcedidoException extends RuntimeException {

  private final long segundosParaReintentar;

  public LimiteExcedidoException(long segundosParaReintentar) {
    super("Demasiadas peticiones");
    this.segundosParaReintentar = segundosParaReintentar;
  }

  /** Segundos que faltan para que empiece la siguiente ventana. */
  public long segundosParaReintentar() {
    return segundosParaReintentar;
  }
}
