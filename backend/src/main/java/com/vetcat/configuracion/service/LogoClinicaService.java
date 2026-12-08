package com.vetcat.configuracion.service;

import com.vetcat.catalogo.entity.Clinica;
import com.vetcat.catalogo.repository.ClinicaRepository;
import com.vetcat.configuracion.dto.LogoResponse;
import com.vetcat.plataforma.service.ClinicaNoEncontradaException;
import java.util.Optional;
import org.springframework.http.MediaType;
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
    String normalizado = tipoDeImagen(tipo);
    if (normalizado == null) {
      throw new LogoInvalidoException("El logo debe ser PNG o JPG");
    }
    if (contenido == null || contenido.length == 0) {
      throw new LogoInvalidoException("El logo está vacío");
    }
    if (contenido.length > MAXIMO_BYTES) {
      throw new LogoInvalidoException("El logo no puede pasar de 500 KB");
    }
    Clinica clinica = bloquear(clinicaId);
    clinica.cambiarLogo(normalizado, contenido);
    return new LogoResponse(normalizado, clinica.getLogo());
  }

  @Transactional("catalogoTransactionManager")
  public void quitar(long clinicaId) {
    bloquear(clinicaId).quitarLogo();
  }

  /** Tipo normalizado sin parámetros; {@code null} si no es PNG ni JPG. */
  private static String tipoDeImagen(String tipo) {
    if (tipo == null || tipo.isBlank()) {
      return null;
    }
    try {
      MediaType medio = MediaType.parseMediaType(tipo);
      String base = medio.getType() + "/" + medio.getSubtype();
      return base.equals("image/png") || base.equals("image/jpeg") ? base : null;
    } catch (IllegalArgumentException noEsUnTipo) {
      return null;
    }
  }

  private Clinica buscar(long clinicaId) {
    return clinicas.findById(clinicaId).orElseThrow(ClinicaNoEncontradaException::new);
  }

  /**
   * Fila bloqueada antes de leer y escribir: el flush guarda la entidad completa, estado incluido
   * (Clinica no es @DynamicUpdate), y una baja concurrente no puede quedar revertida.
   */
  private Clinica bloquear(long clinicaId) {
    return clinicas.bloquearPorId(clinicaId).orElseThrow(ClinicaNoEncontradaException::new);
  }
}
