package com.vetcat.portal.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.citas.service.CitasDelClienteFachada;
import com.vetcat.citas.service.CitasDelClienteFachada.CitaDelCliente;
import com.vetcat.mascotas.dto.MascotaResponse;
import com.vetcat.mascotas.service.MascotaFachada;
import com.vetcat.portal.dto.CitaPortalResponse;
import com.vetcat.portal.repository.VinculacionPortalRepository;
import com.vetcat.shared.AgendaException;
import com.vetcat.tenancy.TenantContext;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Citas de las mascotas de la cuenta de cliente en la clínica activa (AGE-014 y POR-002).
 *
 * <p>Solo se consultan citas de mascotas activas de propietarios activos vinculados a la cuenta del
 * token; el cliente no puede pedir las de otro aunque conozca su identificador.
 */
@Service
@Transactional(value = "tenantTransactionManager", readOnly = true)
public class PortalCitasService {

  private final VinculacionPortalRepository vinculaciones;
  private final MascotaFachada mascotas;
  private final CitasDelClienteFachada citas;
  private final CatalogoFachada catalogo;

  public PortalCitasService(
      VinculacionPortalRepository vinculaciones,
      MascotaFachada mascotas,
      CitasDelClienteFachada citas,
      CatalogoFachada catalogo) {
    this.vinculaciones = vinculaciones;
    this.mascotas = mascotas;
    this.citas = citas;
    this.catalogo = catalogo;
  }

  /** Una cita propia; una ajena o inexistente responde lo mismo (RNF-SEG-003). */
  public CitaPortalResponse consultar(UUID cuenta, long id) {
    return listar(cuenta, false).stream()
        .filter(cita -> cita.id() == id)
        .findFirst()
        .orElseThrow(() -> new AgendaException(HttpStatus.NOT_FOUND, "No se encontró la cita"));
  }

  /** Citas del cliente; con {@code soloProximas}, las vivas que empiezan desde ahora. */
  public List<CitaPortalResponse> listar(UUID cuenta, boolean soloProximas) {
    Map<Long, String> nombres =
        mascotas.activasDe(vinculaciones.propietariosActivosDe(cuenta)).values().stream()
            .flatMap(List::stream)
            .collect(Collectors.toMap(MascotaResponse::id, MascotaResponse::nombre));
    List<CitaDelCliente> encontradas =
        soloProximas ? citas.proximasDe(nombres.keySet()) : citas.deMascotas(nombres.keySet());
    // Hora de pared de la clínica, con su desplazamiento: la app no la convierte.
    ZoneId zona =
        TenantContext.actual()
            .flatMap(clinicaId -> catalogo.zonaHorariaActiva(clinicaId))
            .orElse(ZoneOffset.UTC);
    return encontradas.stream()
        .map(
            c ->
                new CitaPortalResponse(
                    c.id(),
                    c.mascotaId(),
                    nombres.get(c.mascotaId()),
                    c.inicio().atZone(zona).toOffsetDateTime(),
                    c.fin().atZone(zona).toOffsetDateTime(),
                    c.estado(),
                    c.tipo(),
                    c.motivo(),
                    c.cancelacionSolicitada(),
                    c.motivoRechazoCancelacion()))
        .toList();
  }
}
