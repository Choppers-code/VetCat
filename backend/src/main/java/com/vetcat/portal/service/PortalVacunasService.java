package com.vetcat.portal.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.expediente.service.ExpedienteDelClienteFachada;
import com.vetcat.mascotas.service.MascotaFachada;
import com.vetcat.mascotas.service.MascotaNoEncontradaException;
import com.vetcat.portal.dto.CarnetVacunaResponse;
import com.vetcat.portal.repository.VinculacionPortalRepository;
import com.vetcat.tenancy.TenantContext;
import com.vetcat.vacunas.service.VacunacionFachada;
import java.time.Clock;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Carnet de vacunación de las mascotas de la cuenta (POR-003). La propiedad se comprueba en cada
 * petición; una mascota dada de baja conserva su carnet mientras el propietario siga activo.
 */
@Service
@Transactional("tenantTransactionManager")
public class PortalVacunasService {

  private final VinculacionPortalRepository vinculaciones;
  private final MascotaFachada mascotas;
  private final VacunacionFachada vacunas;
  private final ExpedienteDelClienteFachada expediente;
  private final CatalogoFachada catalogo;
  private final Clock reloj;

  public PortalVacunasService(
      VinculacionPortalRepository vinculaciones,
      MascotaFachada mascotas,
      VacunacionFachada vacunas,
      ExpedienteDelClienteFachada expediente,
      CatalogoFachada catalogo,
      Clock reloj) {
    this.vinculaciones = vinculaciones;
    this.mascotas = mascotas;
    this.vacunas = vacunas;
    this.expediente = expediente;
    this.catalogo = catalogo;
    this.reloj = reloj;
  }

  /** Carnet de una mascota propia; de otra cuenta, de otra clínica o inexistente, el mismo 404. */
  public List<CarnetVacunaResponse> carnet(UUID cuenta, long mascotaId) {
    if (!mascotas.perteneceA(mascotaId, vinculaciones.propietariosActivosDe(cuenta))) {
      throw new MascotaNoEncontradaException();
    }
    // Hora de pared de la clínica, como en las citas y las consultas del portal.
    ZoneId zona = catalogo.membrete(TenantContext.actual().orElseThrow()).zona();
    LocalDate hoy = LocalDate.now(reloj.withZone(zona));
    // El query agrupa por vacuna con la aplicación más reciente primero: solo esa puede estar
    // vencida, porque una dosis deja de contar al registrarse la siguiente (POR-003, VAC-007).
    Set<Long> vistas = new HashSet<>();
    List<CarnetVacunaResponse> carnet =
        vacunas.carnet(mascotaId).stream()
            .map(
                d ->
                    new CarnetVacunaResponse(
                        d.vacunaId(),
                        d.vacunaNombre(),
                        d.fechaAplicacion(),
                        d.proximaDosis(),
                        vistas.add(d.vacunaId()) && d.proximaDosis().isBefore(hoy)))
            .toList();
    expediente.auditarCarnetLeido(mascotaId, cuenta);
    return carnet;
  }
}
