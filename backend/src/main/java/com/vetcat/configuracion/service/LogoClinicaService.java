package com.vetcat.configuracion.service;

import com.vetcat.catalogo.entity.Clinica;
import com.vetcat.catalogo.repository.ClinicaRepository;
import com.vetcat.configuracion.dto.LogoResponse;
import com.vetcat.plataforma.service.ClinicaNoEncontradaException;
import java.util.Optional;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Logo de la clínica (CON-010): PNG o JPG de hasta 500 KB, guardado en la base y nunca en un
 * almacén de objetos (ADR-0009).
 */
@Service
public class LogoClinicaService {

  static final int MAXIMO_BYTES = 512_000;

  private final ClinicaRepository clinicas;

  public LogoClinicaService(ClinicaRepository clinicas) {
    this.clinicas = clinicas;
  }

  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public Optional<LogoResponse> consultar(long clinicaId) {
    Clinica clinica = buscar(clinicaId);
    byte[] logo = clinica.getLogo();
    return logo == null
        ? Optional.empty()
        : Optional.of(new LogoResponse(clinica.getLogoTipo(), logo));
  }

  @Transactional("catalogoTransactionManager")
  public LogoResponse guardar(long clinicaId, String tipo, byte[] contenido) {
    String normalizado = tipo == null ? "" : tipo.toLowerCase();
    if (!normalizado.equals("image/png") && !normalizado.equals("image/jpeg")) {
      throw new LogoInvalidoException("El logo debe ser PNG o JPG");
    }
    if (contenido == null || contenido.length == 0) {
      throw new LogoInvalidoException("El logo está vacío");
    }
    if (contenido.length > MAXIMO_BYTES) {
      throw new LogoInvalidoException("El logo no puede pasar de 500 KB");
    }
    Clinica clinica = buscar(clinicaId);
    clinica.cambiarLogo(normalizado, contenido);
    return new LogoResponse(normalizado, clinica.getLogo());
  }

  @Transactional("catalogoTransactionManager")
  public void quitar(long clinicaId) {
    buscar(clinicaId).quitarLogo();
  }

  private Clinica buscar(long clinicaId) {
    return clinicas.findById(clinicaId).orElseThrow(ClinicaNoEncontradaException::new);
  }
}
