package com.vetcat.vacunas.controller;

import com.vetcat.shared.Sobre;
import com.vetcat.vacunas.dto.VacunaCatalogoRequest;
import com.vetcat.vacunas.dto.VacunaCatalogoResponse;
import com.vetcat.vacunas.service.VacunasCatalogoService;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/vacunas/catalogo")
public class VacunasCatalogoController {

  private final VacunasCatalogoService catalogo;

  public VacunasCatalogoController(VacunasCatalogoService catalogo) {
    this.catalogo = catalogo;
  }

  @GetMapping
  public Sobre<List<?>> listar(
      @RequestParam(defaultValue = "false") boolean incluirInactivos,
      Authentication autenticacion) {
    boolean personalClinico =
        autenticacion.getAuthorities().stream()
            .anyMatch(
                autoridad ->
                    "ROLE_clinica_admin".equals(autoridad.getAuthority())
                        || "ROLE_veterinario".equals(autoridad.getAuthority()));
    return personalClinico
        ? Sobre.ok(catalogo.listarCatalogo(incluirInactivos))
        : Sobre.ok(catalogo.listarParaRecepcion(incluirInactivos));
  }

  @PostMapping
  @ResponseStatus(HttpStatus.CREATED)
  public Sobre<VacunaCatalogoResponse> crear(@Valid @RequestBody VacunaCatalogoRequest request) {
    return Sobre.ok(catalogo.crear(request));
  }

  @PutMapping("/{id}")
  public Sobre<VacunaCatalogoResponse> editar(
      @PathVariable long id, @Valid @RequestBody VacunaCatalogoRequest request) {
    return Sobre.ok(catalogo.editar(id, request));
  }
}
