package com.vetcat.expediente.controller;

import com.vetcat.expediente.dto.ConsultaEscrituraResponse;
import com.vetcat.expediente.dto.ConsultaRequest;
import com.vetcat.expediente.dto.ConsultaResponse;
import com.vetcat.expediente.dto.ConsultaVersionRequest;
import com.vetcat.expediente.dto.ConsultaVersionResponse;
import com.vetcat.expediente.dto.ConsultaVersionResumenResponse;
import com.vetcat.expediente.service.ConsultasService;
import com.vetcat.expediente.service.RecetaService;
import com.vetcat.shared.Sobre;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.CacheControl;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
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

/**
 * Consultas del expediente. Escribe solo el {@code veterinario}; leen el {@code veterinario} y el
 * {@code clinica_admin}. La clínica sale del token y el autor, de su {@code sub}.
 */
@RestController
@RequestMapping("/api/v1/consultas")
public class ConsultasController {

  private static final String LEEN = "hasAnyRole('veterinario', 'clinica_admin')";

  private final ConsultasService consultas;
  private final RecetaService recetas;

  public ConsultasController(ConsultasService consultas, RecetaService recetas) {
    this.consultas = consultas;
    this.recetas = recetas;
  }

  @PostMapping
  @ResponseStatus(HttpStatus.CREATED)
  @PreAuthorize("hasRole('veterinario')")
  public Sobre<ConsultaEscrituraResponse> abrir(
      @RequestBody ConsultaRequest peticion, @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(consultas.abrir(peticion, actor(jwt)));
  }

  @GetMapping("/{id}")
  @PreAuthorize(LEEN)
  public Sobre<ConsultaResponse> leer(@PathVariable long id, @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(consultas.leer(id, actor(jwt)));
  }

  @PutMapping("/{id}")
  @PreAuthorize("hasRole('veterinario')")
  public Sobre<ConsultaEscrituraResponse> guardar(
      @PathVariable long id,
      @Valid @RequestBody ConsultaVersionRequest datos,
      @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(consultas.guardar(id, datos, actor(jwt)));
  }

  @PostMapping("/{id}/cerrar")
  @PreAuthorize("hasRole('veterinario')")
  public Sobre<ConsultaEscrituraResponse> cerrar(
      @PathVariable long id, @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(consultas.cerrar(id, actor(jwt)));
  }

  @GetMapping("/{id}/versiones")
  @PreAuthorize(LEEN)
  public Sobre<List<ConsultaVersionResumenResponse>> versiones(
      @PathVariable long id, @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(consultas.listarVersiones(id, actor(jwt)));
  }

  @GetMapping("/{id}/versiones/{numero}")
  @PreAuthorize(LEEN)
  public Sobre<ConsultaVersionResponse> version(
      @PathVariable long id, @PathVariable int numero, @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(consultas.leerVersion(id, numero, actor(jwt)));
  }

  /** Receta en PDF (EXP-009): se genera al momento y nadie la guarda en caché. */
  @GetMapping("/{id}/receta.pdf")
  @PreAuthorize("hasRole('veterinario')")
  public ResponseEntity<byte[]> receta(@PathVariable long id, @AuthenticationPrincipal Jwt jwt) {
    return ResponseEntity.ok()
        .contentType(MediaType.APPLICATION_PDF)
        .cacheControl(CacheControl.noStore())
        .header(
            HttpHeaders.CONTENT_DISPOSITION,
            ContentDisposition.attachment().filename("receta-" + id + ".pdf").build().toString())
        .body(recetas.descargar(id, actor(jwt)));
  }

  static UUID actor(Jwt jwt) {
    return UUID.fromString(jwt.getSubject());
  }
}
