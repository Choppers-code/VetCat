package com.vetcat.facturacion.controller;

import com.vetcat.facturacion.dto.CancelarTicketRequest;
import com.vetcat.facturacion.dto.CargoPendienteResponse;
import com.vetcat.facturacion.dto.EmitirTicketRequest;
import com.vetcat.facturacion.dto.TicketListadoResponse;
import com.vetcat.facturacion.dto.TicketRequest;
import com.vetcat.facturacion.dto.TicketResponse;
import com.vetcat.facturacion.service.TicketsService;
import com.vetcat.planes.web.RequiereFuncion;
import com.vetcat.shared.Sobre;
import jakarta.validation.Valid;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.CacheControl;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Tickets de venta interna en efectivo (FAC-002 a FAC-004). */
@RestController
@RequestMapping("/api/v1/tickets")
@PreAuthorize("hasAnyRole('clinica_admin', 'recepcionista')")
@RequiereFuncion("ventas")
public class TicketsController {

  private final TicketsService tickets;

  public TicketsController(TicketsService tickets) {
    this.tickets = tickets;
  }

  @GetMapping
  public Sobre<TicketListadoResponse> listar(
      @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE)
          LocalDate desde,
      @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE)
          LocalDate hasta,
      @RequestParam(required = false) Long folio,
      @RequestParam(required = false) String estado,
      @RequestParam(required = false) Long propietarioId) {
    return Sobre.ok(tickets.listar(desde, hasta, folio, estado, propietarioId));
  }

  /** Cargos en borrador pendientes de cobro para recepción (FAC-002 y VAC-006). */
  @GetMapping("/pendientes")
  public Sobre<List<CargoPendienteResponse>> pendientes(
      @RequestParam(required = false) Long propietarioId,
      @RequestParam(required = false) Long mascotaId) {
    return Sobre.ok(tickets.pendientes(propietarioId, mascotaId));
  }

  @PostMapping
  @ResponseStatus(HttpStatus.CREATED)
  public Sobre<TicketResponse> crear(@Valid @RequestBody TicketRequest datos) {
    return Sobre.ok(tickets.crear(datos));
  }

  @PutMapping("/{id}")
  public Sobre<TicketResponse> editar(
      @PathVariable long id, @Valid @RequestBody TicketRequest datos) {
    return Sobre.ok(tickets.editar(id, datos));
  }

  @DeleteMapping("/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void descartar(@PathVariable long id) {
    tickets.descartar(id);
  }

  @PostMapping("/{id}/emitir")
  public Sobre<TicketResponse> emitir(
      @PathVariable long id,
      @Valid @RequestBody EmitirTicketRequest datos,
      @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(tickets.emitir(id, datos, UUID.fromString(jwt.getSubject())));
  }

  @PostMapping("/{id}/cancelar")
  @PreAuthorize("hasRole('clinica_admin')")
  public Sobre<TicketResponse> cancelar(
      @PathVariable long id,
      @Valid @RequestBody CancelarTicketRequest datos,
      @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(tickets.cancelar(id, datos.motivo(), UUID.fromString(jwt.getSubject())));
  }

  @GetMapping("/{id}")
  public Sobre<TicketResponse> consultar(@PathVariable long id) {
    return Sobre.ok(tickets.consultar(id));
  }

  /** Comprobante en PDF de un ticket cobrado (FAC-008): al vuelo y sin caché. */
  @GetMapping("/{id}/comprobante.pdf")
  public ResponseEntity<byte[]> comprobante(@PathVariable long id) {
    return ResponseEntity.ok()
        .contentType(MediaType.APPLICATION_PDF)
        .cacheControl(CacheControl.noStore())
        .header(
            HttpHeaders.CONTENT_DISPOSITION,
            ContentDisposition.attachment()
                .filename("comprobante-" + id + ".pdf")
                .build()
                .toString())
        .body(tickets.comprobante(id));
  }
}
