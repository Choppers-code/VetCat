package com.vetcat.expediente.service;

import com.vetcat.citas.service.CitasFachada;
import com.vetcat.citas.service.CitasFachada.CitaParaConsulta;
import com.vetcat.expediente.dto.ConsultaEscrituraResponse;
import com.vetcat.expediente.dto.ConsultaRequest;
import com.vetcat.expediente.dto.ConsultaVersionRequest;
import com.vetcat.expediente.dto.MedicamentoRequest;
import com.vetcat.expediente.entity.Consulta;
import com.vetcat.expediente.entity.ConsultaVersion;
import com.vetcat.expediente.repository.AuditoriaRepository;
import com.vetcat.expediente.repository.ConsultaRepository;
import com.vetcat.expediente.repository.ConsultaVersionRepository;
import com.vetcat.expediente.repository.ContenidoRepository;
import com.vetcat.mascotas.dto.MascotaResponse;
import com.vetcat.mascotas.service.MascotaFachada;
import com.vetcat.propietarios.service.PropietarioFachada;
import com.vetcat.shared.AgendaException;
import java.time.Clock;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Consultas de la clínica activa (EXP-001 a EXP-008).
 *
 * <p>Toda operación corre en una sola transacción de la clínica: si la auditoría no se escribe, la
 * lectura falla y no entrega datos; si la cita no se puede marcar atendida, la consulta no se
 * cierra. Quien escribe o lee es siempre el sujeto del token, nunca un dato de la petición.
 */
@Service
@Transactional("tenantTransactionManager")
public class ConsultasService {

  private final ConsultaRepository consultas;
  private final ConsultaVersionRepository versiones;
  private final ContenidoRepository contenido;
  private final AuditoriaRepository auditoria;
  private final CitasFachada citas;
  private final MascotaFachada mascotas;
  private final PropietarioFachada propietarios;
  private final Clock reloj;

  public ConsultasService(
      ConsultaRepository consultas,
      ConsultaVersionRepository versiones,
      ContenidoRepository contenido,
      AuditoriaRepository auditoria,
      CitasFachada citas,
      MascotaFachada mascotas,
      PropietarioFachada propietarios,
      Clock reloj) {
    this.consultas = consultas;
    this.versiones = versiones;
    this.contenido = contenido;
    this.auditoria = auditoria;
    this.citas = citas;
    this.mascotas = mascotas;
    this.propietarios = propietarios;
    this.reloj = reloj;
  }

  /** Abre una consulta con cita (una como máximo por cita) o sin ella (EXP-001 y EXP-003). */
  public ConsultaEscrituraResponse abrir(ConsultaRequest peticion, UUID actor) {
    if ((peticion.citaId() == null) == (peticion.mascotaId() == null)) {
      throw error(HttpStatus.UNPROCESSABLE_CONTENT, "Indica la cita o la mascota, no las dos");
    }
    Long citaId = peticion.citaId();
    long mascotaId;
    if (citaId != null) {
      CitaParaConsulta cita = citas.tomarParaConsulta(citaId, actor);
      if (consultas.findByCitaId(citaId).isPresent()) {
        throw error(HttpStatus.CONFLICT, "La cita ya tiene una consulta");
      }
      mascotaId = cita.mascotaId();
    } else {
      mascotaId = peticion.mascotaId();
    }
    MascotaResponse mascota = mascotas.activa(mascotaId);
    propietarios.retenerActivo(mascota.propietarioId());

    Consulta consulta = consultas.saveAndFlush(new Consulta(mascotaId, citaId, actor));
    auditoria.registrar(actor, "CONSULTA_ABIERTA", "consulta", consulta.getId());
    return new ConsultaEscrituraResponse(consulta.getId(), consulta.getEstado(), 0);
  }

  /**
   * Guarda una versión nueva. La versión base debe ser la última: de dos guardados simultáneos
   * sobre la misma, uno recibe 409 (EXP-002 y EXP-006).
   */
  public ConsultaEscrituraResponse guardar(long id, ConsultaVersionRequest datos, UUID actor) {
    Consulta consulta = bloquear(id);
    int ultima = versiones.ultimoNumero(id);
    if (datos.versionBase() != ultima) {
      throw error(
          HttpStatus.CONFLICT,
          "La consulta ya tiene la versión " + ultima + "; vuelve a cargarla antes de guardar");
    }
    ConsultaVersion version =
        versiones.saveAndFlush(
            new ConsultaVersion(
                id,
                ultima + 1,
                actor,
                texto(datos.motivo()),
                datos.pesoKg(),
                datos.temperaturaC(),
                texto(datos.anamnesis()),
                texto(datos.exploracion())));
    long versionId = version.getId();
    datos.diagnosticos().forEach(t -> contenido.agregarDiagnostico(versionId, t.strip()));
    datos.tratamientos().forEach(t -> contenido.agregarTratamiento(versionId, t.strip()));
    datos.notas().forEach(t -> contenido.agregarNota(versionId, t.strip()));
    int orden = 1;
    for (MedicamentoRequest m : datos.medicamentos()) {
      contenido.agregarMedicamento(
          versionId,
          orden++,
          m.nombre().strip(),
          m.dosis().strip(),
          m.frecuencia().strip(),
          m.duracion().strip(),
          texto(m.indicaciones()));
    }
    auditoria.registrar(actor, "CONSULTA_GUARDADA", "consulta", id);
    return new ConsultaEscrituraResponse(id, consulta.getEstado(), ultima + 1);
  }

  private Consulta bloquear(long id) {
    return consultas.bloquear(id).orElseThrow(ConsultasService::noEncontrada);
  }

  private static String texto(String valor) {
    return valor == null || valor.isBlank() ? null : valor.strip();
  }

  private static AgendaException noEncontrada() {
    return new AgendaException(HttpStatus.NOT_FOUND, "No se encontró la consulta");
  }

  private static AgendaException error(HttpStatus estado, String mensaje) {
    return new AgendaException(estado, mensaje);
  }
}
