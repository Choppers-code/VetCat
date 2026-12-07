package com.vetcat.inventario.controller;

import com.vetcat.inventario.dto.InventarioDtos.AjusteRequest;
import com.vetcat.inventario.dto.InventarioDtos.AlertaCaducidadResponse;
import com.vetcat.inventario.dto.InventarioDtos.AlertaStockBajoResponse;
import com.vetcat.inventario.dto.InventarioDtos.EntradaRequest;
import com.vetcat.inventario.dto.InventarioDtos.MovimientoResponse;
import com.vetcat.inventario.dto.InventarioDtos.ProductoRequest;
import com.vetcat.inventario.dto.InventarioDtos.ProductoResponse;
import com.vetcat.inventario.service.InventarioService;
import com.vetcat.planes.web.RequiereFuncion;
import com.vetcat.shared.Sobre;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/inventario")
@RequiereFuncion("inventario")
public class InventarioController {

  private final InventarioService inventario;

  public InventarioController(InventarioService inventario) {
    this.inventario = inventario;
  }

  @GetMapping("/productos")
  public Sobre<List<ProductoResponse>> listarProductos() {
    return Sobre.ok(inventario.listarProductos());
  }

  @PutMapping("/productos/{id}")
  public Sobre<Void> configurarProducto(
      @PathVariable long id, @Valid @RequestBody ProductoRequest request) {
    inventario.configurarProducto(id, request);
    return Sobre.ok(null);
  }

  @PostMapping("/productos/{id}/entradas")
  @ResponseStatus(HttpStatus.CREATED)
  public Sobre<Void> registrarEntrada(
      @PathVariable long id,
      @Valid @RequestBody EntradaRequest request,
      @AuthenticationPrincipal Jwt identidad) {
    inventario.registrarEntrada(id, request, identidad);
    return Sobre.ok(null);
  }

  @PostMapping("/productos/{id}/ajustes")
  @ResponseStatus(HttpStatus.CREATED)
  public Sobre<Void> ajustarProducto(
      @PathVariable long id,
      @Valid @RequestBody AjusteRequest request,
      @AuthenticationPrincipal Jwt identidad) {
    inventario.ajustarProducto(id, request, identidad);
    return Sobre.ok(null);
  }

  @GetMapping("/productos/{id}/movimientos")
  public Sobre<List<MovimientoResponse>> movimientos(@PathVariable long id) {
    return Sobre.ok(inventario.listarMovimientos(id));
  }

  @GetMapping("/alertas/stock-bajo")
  public Sobre<List<AlertaStockBajoResponse>> stockBajo() {
    return Sobre.ok(inventario.listarStockBajo());
  }

  @GetMapping("/alertas/caducidades")
  public Sobre<List<AlertaCaducidadResponse>> caducidades() {
    return Sobre.ok(inventario.listarCaducidades());
  }

  @PostMapping("/entradas/{id}/retiro")
  @ResponseStatus(HttpStatus.CREATED)
  public Sobre<Void> retirarEntradaCaducada(
      @PathVariable long id, @AuthenticationPrincipal Jwt identidad) {
    inventario.retirarEntradaCaducada(id, identidad);
    return Sobre.ok(null);
  }
}
