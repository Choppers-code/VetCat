package com.vetcat.configuracion.service;

import com.vetcat.catalogo.entity.Clinica;
import com.vetcat.catalogo.repository.ClinicaRepository;
import com.vetcat.configuracion.dto.DatosClinicaRequest;
import com.vetcat.configuracion.dto.DatosClinicaResponse;
import com.vetcat.plataforma.service.ClinicaNoEncontradaException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Datos generales de la clínica del token (CON-001).
 *
 * <p>El identificador llega del contexto de tenant, nunca de la petición; por eso dos clínicas no
 * pueden editarse entre sí. La zona horaria no se toca.
 */
@Service
public class DatosClinicaService {

  private final ClinicaRepository clinicas;

  public DatosClinicaService(ClinicaRepository clinicas) {
    this.clinicas = clinicas;
  }

  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public DatosClinicaResponse consultar(long clinicaId) {
    return aRespuesta(buscar(clinicaId));
  }

  @Transactional("catalogoTransactionManager")
  public DatosClinicaResponse editar(long clinicaId, DatosClinicaRequest datos) {
    // La fila se bloquea antes de leer y escribir: el flush guarda la entidad completa, estado
    // incluido (Clinica no es @DynamicUpdate), y una baja concurrente no puede quedar revertida.
    Clinica clinica =
        clinicas.bloquearPorId(clinicaId).orElseThrow(ClinicaNoEncontradaException::new);
    clinica.editarDatosGenerales(
        datos.nombre().strip(),
        opcional(datos.direccion()),
        opcional(datos.telefono()),
        opcional(datos.correo()),
        opcional(datos.horarioAtencion()));
    return aRespuesta(clinica);
  }

  private Clinica buscar(long clinicaId) {
    return clinicas.findById(clinicaId).orElseThrow(ClinicaNoEncontradaException::new);
  }

  private static String opcional(String valor) {
    return valor == null || valor.isBlank() ? null : valor.strip();
  }

  private static DatosClinicaResponse aRespuesta(Clinica clinica) {
    return new DatosClinicaResponse(
        clinica.getNombre(),
        clinica.getDireccion(),
        clinica.getTelefonoContacto(),
        clinica.getCorreoContacto(),
        clinica.getHorarioAtencion(),
        clinica.getZonaHoraria());
  }
}
