package com.vetcat.portal.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.expediente.service.ExpedienteDelClienteFachada;
import com.vetcat.mascotas.service.MascotaFachada;
import com.vetcat.mascotas.service.MascotaNoEncontradaException;
import com.vetcat.portal.dto.ConsultaPortalResponse;
import com.vetcat.portal.repository.VinculacionPortalRepository;
import com.vetcat.shared.AgendaException;
import com.vetcat.tenancy.TenantContext;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Consultas y receta de las mascotas de la cuenta (POR-004 y EXP-009). La propiedad se comprueba en
 * cada petición; una mascota dada de baja conserva su historial mientras el propietario siga
 * activo.
 */
@Service
@Transactional("tenantTransactionManager")
public class PortalConsultasService {

  private final VinculacionPortalRepository vinculaciones;
  private final MascotaFachada mascotas;
  private final ExpedienteDelClienteFachada expediente;
  private final CatalogoFachada catalogo;

  public PortalConsultasService(
      VinculacionPortalRepository vinculaciones,
      MascotaFachada mascotas,
      ExpedienteDelClienteFachada expediente,
      CatalogoFachada catalogo) {
    this.vinculaciones = vinculaciones;
    this.mascotas = mascotas;
    this.expediente = expediente;
    this.catalogo = catalogo;
  }

  public List<ConsultaPortalResponse> listar(UUID cuenta, long mascotaId) {
    if (!esSuya(cuenta, mascotaId)) {
      throw new MascotaNoEncontradaException();
    }
    // Hora de pared de la clínica, como en las citas del portal.
    ZoneId zona = catalogo.membrete(TenantContext.actual().orElseThrow()).zona();
    return expediente.resumen(mascotaId, cuenta).stream()
        .map(
            c ->
                new ConsultaPortalResponse(
                    c.id(),
                    c.fecha().atZone(zona).toOffsetDateTime(),
                    c.motivo(),
                    c.diagnosticos(),
                    c.tratamientos(),
                    c.medicamentos()))
        .toList();
  }

  /** Receta de una consulta propia; ajena, abierta o inexistente responden igual. */
  public byte[] receta(UUID cuenta, long consultaId) {
    expediente
        .mascotaDeConsultaCerrada(consultaId)
        .filter(mascotaId -> esSuya(cuenta, mascotaId))
        .orElseThrow(() -> new AgendaException(HttpStatus.NOT_FOUND, "No se encontró la consulta"));
    return expediente.receta(consultaId, cuenta);
  }

  private boolean esSuya(UUID cuenta, long mascotaId) {
    return mascotas.perteneceA(mascotaId, vinculaciones.propietariosActivosDe(cuenta));
  }
}
