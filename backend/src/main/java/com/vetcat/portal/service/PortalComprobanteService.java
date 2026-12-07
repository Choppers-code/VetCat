package com.vetcat.portal.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.catalogo.service.CatalogoFachada.Membrete;
import com.vetcat.citas.service.ComprobanteDeCitaFachada;
import com.vetcat.citas.service.ComprobanteDeCitaFachada.DatosDeCita;
import com.vetcat.mascotas.dto.MascotaResponse;
import com.vetcat.mascotas.service.MascotaFachada;
import com.vetcat.portal.repository.VinculacionPortalRepository;
import com.vetcat.shared.AgendaException;
import com.vetcat.tenancy.TenantContext;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Comprobante de una cita propia (AGE-015). La propiedad se comprueba en cada petición con la misma
 * regla que la lista de citas: mascota activa de un propietario activo vinculado a la cuenta.
 */
@Service
@Transactional(value = "tenantTransactionManager", readOnly = true)
public class PortalComprobanteService {

  private final VinculacionPortalRepository vinculaciones;
  private final MascotaFachada mascotas;
  private final ComprobanteDeCitaFachada citas;
  private final CatalogoFachada catalogo;

  public PortalComprobanteService(
      VinculacionPortalRepository vinculaciones,
      MascotaFachada mascotas,
      ComprobanteDeCitaFachada citas,
      CatalogoFachada catalogo) {
    this.vinculaciones = vinculaciones;
    this.mascotas = mascotas;
    this.citas = citas;
    this.catalogo = catalogo;
  }

  public byte[] generar(long citaId, UUID cuenta) {
    DatosDeCita cita = citas.datos(citaId).orElseThrow(PortalComprobanteService::noEncontrada);
    // Una cita ajena responde igual que una que no existe.
    MascotaResponse mascota =
        mascotas.activasDe(vinculaciones.propietariosActivosDe(cuenta)).values().stream()
            .flatMap(List::stream)
            .filter(m -> m.id() == cita.mascotaId())
            .findFirst()
            .orElseThrow(PortalComprobanteService::noEncontrada);
    long clinicaId = TenantContext.actual().orElseThrow();
    Membrete clinica = catalogo.membrete(clinicaId);
    return ComprobanteDeCitaPdf.generar(
        clinica,
        mascota.nombre(),
        catalogo
            .nombreDeVeterinarioPorId(clinicaId, cita.veterinarioId())
            .orElse("Sin nombre registrado"),
        cita.consultorio() == null ? "A domicilio" : cita.consultorio(),
        cita.inicio().atZone(clinica.zona()),
        cita.estado());
  }

  private static AgendaException noEncontrada() {
    return new AgendaException(HttpStatus.NOT_FOUND, "No se encontró la cita");
  }
}
