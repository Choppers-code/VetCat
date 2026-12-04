package com.vetcat.expediente.service;

import com.vetcat.citas.service.CitasFachada;
import com.vetcat.citas.service.CitasFachada.CitaParaConsulta;
import com.vetcat.expediente.dto.ConsultaEscrituraResponse;
import com.vetcat.expediente.dto.ConsultaRequest;
import com.vetcat.expediente.dto.ConsultaResponse;
import com.vetcat.expediente.dto.ConsultaResumenResponse;
import com.vetcat.expediente.dto.ConsultaVersionRequest;
import com.vetcat.expediente.dto.ConsultaVersionResponse;
import com.vetcat.expediente.dto.ConsultaVersionResumenResponse;
import com.vetcat.expediente.dto.MedicamentoRequest;
import com.vetcat.expediente.dto.MedicamentoResponse;
import com.vetcat.expediente.entity.Consulta;
import com.vetcat.expediente.entity.ConsultaVersion;
import com.vetcat.expediente.repository.AuditoriaRepository;
import com.vetcat.expediente.repository.ConsultaRepository;
import com.vetcat.expediente.repository.ConsultaVersionRepository;
import com.vetcat.expediente.repository.ContenidoRepository;
import com.vetcat.mascotas.dto.MascotaResponse;
import com.vetcat.mascotas.service.MascotaFachada;
import com.vetcat.mascotas.service.MascotaNoEncontradaException;
import com.vetcat.propietarios.service.PropietarioFachada;
import com.vetcat.shared.AgendaException;
import com.vetcat.shared.PaginaResponse;
import java.time.Clock;
import java.util.ArrayList;
import java.util.List;
import java.util.Objects;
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
   * Guarda una versión nueva; también en una consulta cerrada, que así se corrige (EXP-006). La
   * versión base debe ser la última: de dos guardados simultáneos sobre la misma, uno recibe 409.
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
    if (consulta.estaCerrada()) {
      actualizarPesoDeLaFicha(consulta.getMascotaId());
    }
    auditoria.registrar(actor, "CONSULTA_GUARDADA", "consulta", id);
    return new ConsultaEscrituraResponse(id, consulta.getEstado(), ultima + 1);
  }

  /** Cierra la consulta: exige diagnóstico y tratamiento y marca atendida su cita (EXP-005). */
  public ConsultaEscrituraResponse cerrar(long id, UUID actor) {
    Consulta consulta = bloquear(id);
    if (consulta.estaCerrada()) {
      throw error(HttpStatus.CONFLICT, "La consulta ya está cerrada");
    }
    ConsultaVersion ultima = versiones.findFirstByConsultaIdOrderByNumeroDesc(id).orElse(null);
    if (ultima == null
        || contenido.diagnosticos(ultima.getId()).isEmpty()
        || contenido.tratamientos(ultima.getId()).isEmpty()) {
      throw error(
          HttpStatus.UNPROCESSABLE_CONTENT,
          "Para cerrar la consulta hacen falta diagnóstico y tratamiento");
    }
    if (consulta.getCitaId() != null) {
      citas.marcarAtendida(consulta.getCitaId(), actor);
    }
    consulta.cerrar(reloj.instant());
    consultas.saveAndFlush(consulta);
    actualizarPesoDeLaFicha(consulta.getMascotaId());
    auditoria.registrar(actor, "CONSULTA_CERRADA", "consulta", id);
    return new ConsultaEscrituraResponse(id, consulta.getEstado(), ultima.getNumero());
  }

  /** Consulta con su última versión; la lectura queda auditada (EXP-008, RNF-AUD-002). */
  public ConsultaResponse leer(long id, UUID actor) {
    Consulta consulta = consultas.findById(id).orElseThrow(ConsultasService::noEncontrada);
    ConsultaVersionResponse version =
        versiones.findFirstByConsultaIdOrderByNumeroDesc(id).map(this::aRespuesta).orElse(null);
    auditoria.registrar(actor, "CONSULTA_LEIDA", "consulta", id);
    return new ConsultaResponse(
        consulta.getId(),
        consulta.getMascotaId(),
        consulta.getCitaId(),
        consulta.getEstado(),
        consulta.getAbiertaEn(),
        consulta.getCerradaEn(),
        version);
  }

  /** Historial de la mascota, de la consulta más reciente a la más antigua (EXP-007). */
  public PaginaResponse<ConsultaResumenResponse> historial(
      long mascotaId, int pagina, int tamano, UUID actor) {
    if (!mascotas.existe(mascotaId)) {
      throw new MascotaNoEncontradaException();
    }
    List<ConsultaResumenResponse> contenidoPagina =
        consultas.historial(mascotaId, tamano, (long) pagina * tamano).stream()
            .map(
                r ->
                    new ConsultaResumenResponse(
                        r.getId(),
                        r.getCitaId(),
                        r.getAbiertaEn(),
                        r.getVeterinarioKeycloakId(),
                        r.getMotivo(),
                        r.getDiagnostico()))
            .toList();
    auditoria.registrar(actor, "HISTORIAL_LEIDO", "mascota", mascotaId);
    return new PaginaResponse<>(
        contenidoPagina, pagina, tamano, consultas.countByMascotaId(mascotaId));
  }

  /** Versiones de la más reciente a la más antigua, con los campos que cambió cada una. */
  public List<ConsultaVersionResumenResponse> listarVersiones(long id, UUID actor) {
    if (!consultas.existsById(id)) {
      throw noEncontrada();
    }
    List<ConsultaVersion> todas = versiones.findByConsultaIdOrderByNumeroDesc(id);
    List<ConsultaVersionResumenResponse> lista = new ArrayList<>();
    for (int i = 0; i < todas.size(); i++) {
      ConsultaVersionResponse actual = aRespuesta(todas.get(i));
      ConsultaVersionResponse anterior = i + 1 < todas.size() ? aRespuesta(todas.get(i + 1)) : null;
      lista.add(
          new ConsultaVersionResumenResponse(
              actual.numero(),
              actual.autorKeycloakId(),
              actual.creadaEn(),
              camposCambiados(anterior, actual)));
    }
    auditoria.registrar(actor, "VERSIONES_LEIDAS", "consulta", id);
    return lista;
  }

  /** Una versión concreta, auditada. */
  public ConsultaVersionResponse leerVersion(long id, int numero, UUID actor) {
    ConsultaVersionResponse version =
        versiones
            .findByConsultaIdAndNumero(id, numero)
            .map(this::aRespuesta)
            .orElseThrow(ConsultasService::noEncontrada);
    auditoria.registrar(actor, "VERSION_LEIDA", "consulta", id);
    return version;
  }

  private Consulta bloquear(long id) {
    return consultas.bloquear(id).orElseThrow(ConsultasService::noEncontrada);
  }

  private void actualizarPesoDeLaFicha(long mascotaId) {
    consultas
        .pesoMasReciente(mascotaId)
        .ifPresent(peso -> mascotas.actualizarPeso(mascotaId, peso));
  }

  private ConsultaVersionResponse aRespuesta(ConsultaVersion v) {
    long id = v.getId();
    List<MedicamentoResponse> medicamentos =
        contenido.medicamentos(id).stream()
            .map(
                m ->
                    new MedicamentoResponse(
                        m.getNombre(),
                        m.getDosis(),
                        m.getFrecuencia(),
                        m.getDuracion(),
                        m.getIndicaciones()))
            .toList();
    return new ConsultaVersionResponse(
        v.getNumero(),
        v.getAutorKeycloakId(),
        v.getCreadaEn(),
        v.getMotivo(),
        v.getPesoKg(),
        v.getTemperaturaC(),
        v.getAnamnesis(),
        v.getExploracion(),
        contenido.diagnosticos(id),
        contenido.tratamientos(id),
        contenido.notas(id),
        medicamentos);
  }

  /** Campos que difieren de la versión anterior; para la primera, los que trae con contenido. */
  private static List<String> camposCambiados(
      ConsultaVersionResponse anterior, ConsultaVersionResponse actual) {
    ConsultaVersionResponse base =
        anterior != null
            ? anterior
            : new ConsultaVersionResponse(
                0, null, null, null, null, null, null, null, List.of(), List.of(), List.of(),
                List.of());
    List<String> cambios = new ArrayList<>();
    comparar(cambios, "motivo", base.motivo(), actual.motivo());
    comparar(cambios, "pesoKg", base.pesoKg(), actual.pesoKg());
    comparar(cambios, "temperaturaC", base.temperaturaC(), actual.temperaturaC());
    comparar(cambios, "anamnesis", base.anamnesis(), actual.anamnesis());
    comparar(cambios, "exploracion", base.exploracion(), actual.exploracion());
    comparar(cambios, "diagnosticos", base.diagnosticos(), actual.diagnosticos());
    comparar(cambios, "tratamientos", base.tratamientos(), actual.tratamientos());
    comparar(cambios, "notas", base.notas(), actual.notas());
    comparar(cambios, "medicamentos", base.medicamentos(), actual.medicamentos());
    return cambios;
  }

  private static void comparar(List<String> cambios, String campo, Object antes, Object ahora) {
    if (!Objects.equals(antes, ahora)) {
      cambios.add(campo);
    }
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
