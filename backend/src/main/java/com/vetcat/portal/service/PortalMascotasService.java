package com.vetcat.portal.service;

import com.vetcat.mascotas.dto.MascotaResponse;
import com.vetcat.mascotas.service.MascotaFachada;
import com.vetcat.mascotas.service.MascotaNoEncontradaException;
import com.vetcat.portal.dto.MascotaPortalResponse;
import com.vetcat.portal.repository.VinculacionPortalRepository;
import java.util.Comparator;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Mascotas de la cuenta de cliente en la clínica activa (POR-001).
 *
 * <p>La propiedad se calcula en cada petición a partir de la vinculación de la cuenta del token; no
 * hay nada guardado de una petición a otra (RNF-SEG-003).
 */
@Service
@Transactional(value = "tenantTransactionManager", readOnly = true)
public class PortalMascotasService {

  private final VinculacionPortalRepository vinculaciones;
  private final MascotaFachada mascotas;

  public PortalMascotasService(VinculacionPortalRepository vinculaciones, MascotaFachada mascotas) {
    this.vinculaciones = vinculaciones;
    this.mascotas = mascotas;
  }

  /** Mascotas activas de los propietarios activos vinculados a la cuenta. */
  public List<MascotaPortalResponse> listar(UUID cuenta) {
    List<Long> propietarios = vinculaciones.propietariosActivosDe(cuenta);
    return mascotas.activasDe(propietarios).values().stream()
        .flatMap(List::stream)
        .sorted(Comparator.comparing(MascotaResponse::nombre).thenComparing(MascotaResponse::id))
        .map(PortalMascotasService::aVista)
        .toList();
  }

  /**
   * Una mascota de la cuenta; de otra cuenta, de otra clínica o inexistente, la misma respuesta.
   */
  public MascotaPortalResponse obtener(UUID cuenta, long mascotaId) {
    Set<Long> propias = Set.copyOf(vinculaciones.propietariosActivosDe(cuenta));
    MascotaResponse mascota = mascotas.activa(mascotaId);
    if (!propias.contains(mascota.propietarioId())) {
      throw new MascotaNoEncontradaException();
    }
    return aVista(mascota);
  }

  private static MascotaPortalResponse aVista(MascotaResponse m) {
    return new MascotaPortalResponse(
        m.id(), m.nombre(), m.especie(), m.raza(), m.fechaNacimiento(), m.pesoKg());
  }
}
