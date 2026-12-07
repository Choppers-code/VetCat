package com.vetcat.expediente.service;

import com.vetcat.expediente.dto.MedicamentoResponse;
import com.vetcat.expediente.entity.Consulta;
import com.vetcat.expediente.repository.AuditoriaRepository;
import com.vetcat.expediente.repository.ConsultaRepository;
import com.vetcat.expediente.repository.ConsultaVersionRepository;
import com.vetcat.expediente.repository.ContenidoRepository;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Lo que el portal puede leer del expediente (POR-004). No comprueba de quién es la mascota: eso lo
 * hace quien llama, antes de pedir nada.
 */
@Service
@Transactional("tenantTransactionManager")
public class ExpedienteDelClienteFachada {

  /** Los datos que el cliente puede ver de una consulta cerrada; no hay más en este tipo. */
  public record ResumenDeConsulta(
      Long id,
      Instant fecha,
      String motivo,
      List<String> diagnosticos,
      List<String> tratamientos,
      List<MedicamentoResponse> medicamentos) {}

  private final ConsultaRepository consultas;
  private final ConsultaVersionRepository versiones;
  private final ContenidoRepository contenido;
  private final AuditoriaRepository auditoria;
  private final RecetaService recetas;

  public ExpedienteDelClienteFachada(
      ConsultaRepository consultas,
      ConsultaVersionRepository versiones,
      ContenidoRepository contenido,
      AuditoriaRepository auditoria,
      RecetaService recetas) {
    this.consultas = consultas;
    this.versiones = versiones;
    this.contenido = contenido;
    this.auditoria = auditoria;
    this.recetas = recetas;
  }

  /** Consultas cerradas de la mascota, la más reciente primero; la lectura queda auditada. */
  public List<ResumenDeConsulta> resumen(long mascotaId, UUID actor) {
    List<ResumenDeConsulta> cerradas =
        consultas
            .findByMascotaIdAndEstadoOrderByAbiertaEnDescIdDesc(mascotaId, Consulta.CERRADA)
            .stream()
            .map(this::aResumen)
            .toList();
    auditoria.registrar(actor, "HISTORIAL_LEIDO_CLIENTE", "mascota", mascotaId);
    return cerradas;
  }

  /** Deja constancia de que el cliente leyó el carnet de una mascota (RNF-AUD-002). */
  public void auditarCarnetLeido(long mascotaId, UUID actor) {
    auditoria.registrar(actor, "CARNET_LEIDO_CLIENTE", "mascota", mascotaId);
  }

  /** Mascota de una consulta cerrada; para el cliente, una abierta no existe. */
  public Optional<Long> mascotaDeConsultaCerrada(long consultaId) {
    return consultas.findById(consultaId).filter(Consulta::estaCerrada).map(Consulta::getMascotaId);
  }

  /** Receta en PDF (EXP-009), auditada. */
  public byte[] receta(long consultaId, UUID actor) {
    return recetas.descargar(consultaId, actor);
  }

  private ResumenDeConsulta aResumen(Consulta consulta) {
    var version = versiones.findFirstByConsultaIdOrderByNumeroDesc(consulta.getId()).orElseThrow();
    List<MedicamentoResponse> medicamentos =
        contenido.medicamentos(version.getId()).stream()
            .map(
                m ->
                    new MedicamentoResponse(
                        m.getNombre(),
                        m.getDosis(),
                        m.getFrecuencia(),
                        m.getDuracion(),
                        m.getIndicaciones()))
            .toList();
    return new ResumenDeConsulta(
        consulta.getId(),
        consulta.getAbiertaEn(),
        version.getMotivo(),
        contenido.diagnosticos(version.getId()),
        contenido.tratamientos(version.getId()),
        medicamentos);
  }
}
