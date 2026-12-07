package com.vetcat.inventario.service;

import com.vetcat.inventario.dto.InventarioDtos.AjusteRequest;
import com.vetcat.inventario.dto.InventarioDtos.AlertaCaducidadResponse;
import com.vetcat.inventario.dto.InventarioDtos.AlertaStockBajoResponse;
import com.vetcat.inventario.dto.InventarioDtos.EntradaRequest;
import com.vetcat.inventario.dto.InventarioDtos.MovimientoResponse;
import com.vetcat.inventario.dto.InventarioDtos.ProductoRequest;
import com.vetcat.inventario.dto.InventarioDtos.ProductoResponse;
import com.vetcat.inventario.repository.InventarioRepository;
import com.vetcat.tenancy.TenantAusenteException;
import com.vetcat.tenancy.TenantContext;
import java.time.Clock;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@Transactional("tenantTransactionManager")
public class InventarioService {

  private final InventarioRepository inventario;
  private final ConceptoInventario conceptos;
  private final Clock reloj;

  public InventarioService(
      InventarioRepository inventario, ConceptoInventario conceptos, Clock reloj) {
    this.inventario = inventario;
    this.conceptos = conceptos;
    this.reloj = reloj;
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  @PreAuthorize("hasRole('clinica_admin')")
  public List<ProductoResponse> listarProductos() {
    return inventario.listarProductos();
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  @PreAuthorize("hasRole('clinica_admin')")
  public List<AlertaStockBajoResponse> listarStockBajo() {
    return inventario.listarStockBajo();
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  @PreAuthorize("hasRole('clinica_admin')")
  public List<AlertaCaducidadResponse> listarCaducidades() {
    return inventario.listarCaducidades();
  }

  @PreAuthorize("hasRole('clinica_admin')")
  public void retirarEntradaCaducada(long entradaId, Jwt identidad) {
    if (entradaId <= 0) {
      throw error(
          HttpStatus.UNPROCESSABLE_CONTENT, "La entrada debe tener un identificador válido");
    }
    InventarioRepository.ResultadoRetiro resultado =
        inventario.retirarCaducada(entradaId, autor(identidad));
    if (resultado == InventarioRepository.ResultadoRetiro.INEXISTENTE) {
      throw error(HttpStatus.NOT_FOUND, "La entrada no existe");
    }
    if (resultado == InventarioRepository.ResultadoRetiro.NO_CADUCADA) {
      throw error(
          HttpStatus.UNPROCESSABLE_CONTENT,
          "Solo se pueden retirar entradas caducadas con existencias");
    }
  }

  @PreAuthorize("hasRole('clinica_admin')")
  public void configurarProducto(long conceptoId, ProductoRequest request) {
    if (conceptoId <= 0) {
      throw error(
          HttpStatus.UNPROCESSABLE_CONTENT, "El concepto debe tener un identificador válido");
    }
    ConceptoInventario.Tipo tipo =
        conceptos
            .tipoEnClinica(clinicaId(), conceptoId)
            .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "El concepto no existe en la clínica"));
    if (tipo != ConceptoInventario.Tipo.PRODUCTO) {
      throw error(HttpStatus.UNPROCESSABLE_CONTENT, "Solo se puede controlar un concepto PRODUCTO");
    }
    if (inventario.configurar(
            conceptoId, request.unidad().trim(), request.stockMinimo(), request.tieneCaducidad())
        == 0) {
      throw error(
          HttpStatus.UNPROCESSABLE_CONTENT,
          "No se puede cambiar la unidad de un producto con movimientos");
    }
  }

  @PreAuthorize("hasAnyRole('clinica_admin', 'recepcionista')")
  public void registrarEntrada(long conceptoId, EntradaRequest request, Jwt identidad) {
    if (conceptoId <= 0) {
      throw error(
          HttpStatus.UNPROCESSABLE_CONTENT, "El producto debe tener un identificador válido");
    }
    boolean tieneCaducidad =
        inventario
            .bloquearProducto(conceptoId)
            .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "El producto controlado no existe"));
    LocalDate caducidad = request.fechaCaducidad();
    if (tieneCaducidad && caducidad == null) {
      throw error(HttpStatus.UNPROCESSABLE_CONTENT, "La fecha de caducidad es obligatoria");
    }
    if (tieneCaducidad && caducidad.isBefore(LocalDate.now(reloj))) {
      throw error(HttpStatus.UNPROCESSABLE_CONTENT, "La fecha de caducidad no puede ser pasada");
    }
    inventario.registrarEntrada(conceptoId, caducidad, request.cantidad(), autor(identidad));
  }

  @PreAuthorize("hasRole('clinica_admin')")
  public void ajustarProducto(long conceptoId, AjusteRequest request, Jwt identidad) {
    if (conceptoId <= 0 || request.cantidad() == null || request.cantidad() == 0) {
      throw error(HttpStatus.UNPROCESSABLE_CONTENT, "El producto y la cantidad deben ser válidos");
    }
    inventario
        .bloquearProducto(conceptoId)
        .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "El producto controlado no existe"));
    int saldo = inventario.existenciaVigente(conceptoId);
    long nuevoSaldo = (long) saldo + request.cantidad();
    if (nuevoSaldo < 0 || nuevoSaldo > Integer.MAX_VALUE) {
      throw error(HttpStatus.UNPROCESSABLE_CONTENT, "El ajuste no puede dejar un saldo inválido");
    }
    if (!inventario.ajustar(
        conceptoId,
        request.cantidad(),
        request.motivo().strip(),
        autor(identidad),
        (int) nuevoSaldo)) {
      throw error(HttpStatus.UNPROCESSABLE_CONTENT, "El ajuste supera el saldo vigente");
    }
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  @PreAuthorize("hasRole('clinica_admin')")
  public List<MovimientoResponse> listarMovimientos(long conceptoId) {
    if (conceptoId <= 0) {
      throw error(
          HttpStatus.UNPROCESSABLE_CONTENT, "El producto debe tener un identificador válido");
    }
    if (!inventario.existeProducto(conceptoId)) {
      throw error(HttpStatus.NOT_FOUND, "El producto controlado no existe");
    }
    return inventario.listarMovimientos(conceptoId);
  }

  private long clinicaId() {
    return TenantContext.actual().orElseThrow(TenantAusenteException::new);
  }

  private static UUID autor(Jwt identidad) {
    try {
      return UUID.fromString(identidad.getSubject());
    } catch (IllegalArgumentException excepcion) {
      throw error(HttpStatus.UNPROCESSABLE_CONTENT, "El usuario de la sesión no es válido");
    }
  }

  private static InventarioException error(HttpStatus estado, String mensaje) {
    return new InventarioException(estado, mensaje);
  }
}
