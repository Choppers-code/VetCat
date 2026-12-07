package com.vetcat.expediente.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.catalogo.service.CatalogoFachada.Membrete;
import com.vetcat.expediente.entity.Consulta;
import com.vetcat.expediente.entity.ConsultaVersion;
import com.vetcat.expediente.repository.AuditoriaRepository;
import com.vetcat.expediente.repository.ConsultaRepository;
import com.vetcat.expediente.repository.ConsultaVersionRepository;
import com.vetcat.expediente.repository.ContenidoRepository;
import com.vetcat.mascotas.service.MascotaFachada;
import com.vetcat.shared.AgendaException;
import com.vetcat.tenancy.TenantContext;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Receta en PDF de una consulta cerrada (EXP-009). Cada descarga queda auditada. */
@Service
public class RecetaService {

  private final ConsultaRepository consultas;
  private final ConsultaVersionRepository versiones;
  private final ContenidoRepository contenido;
  private final AuditoriaRepository auditoria;
  private final MascotaFachada mascotas;
  private final CatalogoFachada catalogo;

  public RecetaService(
      ConsultaRepository consultas,
      ConsultaVersionRepository versiones,
      ContenidoRepository contenido,
      AuditoriaRepository auditoria,
      MascotaFachada mascotas,
      CatalogoFachada catalogo) {
    this.consultas = consultas;
    this.versiones = versiones;
    this.contenido = contenido;
    this.auditoria = auditoria;
    this.mascotas = mascotas;
    this.catalogo = catalogo;
  }

  /** Genera la receta con los medicamentos de la última versión. */
  @Transactional("tenantTransactionManager")
  public byte[] descargar(long consultaId, UUID actor) {
    Consulta consulta =
        consultas
            .findById(consultaId)
            .orElseThrow(
                () -> new AgendaException(HttpStatus.NOT_FOUND, "No se encontró la consulta"));
    if (!consulta.estaCerrada()) {
      throw new AgendaException(
          HttpStatus.CONFLICT, "La receta se descarga cuando la consulta está cerrada");
    }
    ConsultaVersion ultima =
        versiones.findFirstByConsultaIdOrderByNumeroDesc(consultaId).orElseThrow();
    List<ContenidoRepository.Medicamento> medicamentos = contenido.medicamentos(ultima.getId());
    if (medicamentos.isEmpty()) {
      throw new AgendaException(
          HttpStatus.UNPROCESSABLE_CONTENT, "La consulta no tiene medicamentos");
    }
    long clinicaId = TenantContext.actual().orElseThrow();
    Membrete clinica = catalogo.membrete(clinicaId);
    String veterinario =
        catalogo.nombreDeVeterinario(clinicaId, consulta.getVeterinarioKeycloakId()).orElse(null);
    LocalDate fecha = consulta.getCerradaEn().atZone(clinica.zona()).toLocalDate();
    byte[] pdf =
        RecetaPdf.generar(
            clinica, mascotas.nombreDe(consulta.getMascotaId()), fecha, medicamentos, veterinario);
    auditoria.registrar(actor, "RECETA_DESCARGADA", "consulta", consultaId);
    return pdf;
  }
}
