package com.vetcat.inventario.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.PositiveOrZero;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.UUID;

public final class InventarioDtos {

  private InventarioDtos() {}

  public record ProductoRequest(
      @NotBlank @Size(max = 30) String unidad,
      @NotNull @PositiveOrZero Integer stockMinimo,
      @NotNull Boolean tieneCaducidad) {}

  public record EntradaRequest(@NotNull @Positive Integer cantidad, LocalDate fechaCaducidad) {}

  public record AjusteRequest(
      @NotNull Integer cantidad, @NotBlank @Size(max = 500) String motivo) {}

  public record ProductoResponse(
      long productoId, String unidad, int stockMinimo, boolean tieneCaducidad, int existencia) {}

  public record MovimientoResponse(
      long id,
      long productoId,
      Long entradaId,
      String tipo,
      int cantidad,
      int saldo,
      UUID autor,
      OffsetDateTime ocurridoEn,
      String motivo) {}

  public record AlertaStockBajoResponse(long productoId, int existencia, int stockMinimo) {}

  public record AlertaCaducidadResponse(
      long productoId, long entradaId, LocalDate fechaCaducidad, int restante, int diasRestantes) {}
}
