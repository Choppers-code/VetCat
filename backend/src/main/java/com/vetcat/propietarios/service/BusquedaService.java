package com.vetcat.propietarios.service;

import com.vetcat.mascotas.dto.MascotaResponse;
import com.vetcat.mascotas.service.MascotaFachada;
import com.vetcat.planes.service.VerificadorDePlan;
import com.vetcat.propietarios.dto.BusquedaRequest;
import com.vetcat.propietarios.dto.PropietarioResponse;
import com.vetcat.propietarios.dto.ResultadoBusquedaResponse;
import com.vetcat.propietarios.entity.Propietario;
import com.vetcat.propietarios.repository.BusquedaRepository;
import com.vetcat.propietarios.repository.PropietarioRepository;
import com.vetcat.security.LimiteDeTasa;
import com.vetcat.shared.PaginaResponse;
import com.vetcat.tenancy.TenantAusenteException;
import com.vetcat.tenancy.TenantContext;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Búsqueda en la clínica activa (PRO-009). La lista pone primero los propietarios y después las
 * mascotas, cada grupo por nombre, y se pagina como una sola.
 */
@Service
@Transactional(value = "tenantTransactionManager", readOnly = true)
public class BusquedaService {

  /** Lo que puede escribirse en un teléfono: solo entonces se compara por dígitos. */
  private static final String SOLO_TELEFONO = "[0-9 +().-]+";

  private final PropietarioRepository propietarios;
  private final BusquedaRepository busquedas;
  private final MascotaFachada mascotas;
  private final VerificadorDePlan planes;
  private final LimiteDeTasa limites;

  public BusquedaService(
      PropietarioRepository propietarios,
      BusquedaRepository busquedas,
      MascotaFachada mascotas,
      VerificadorDePlan planes,
      LimiteDeTasa limites) {
    this.propietarios = propietarios;
    this.busquedas = busquedas;
    this.mascotas = mascotas;
    this.planes = planes;
    this.limites = limites;
  }

  public PaginaResponse<ResultadoBusquedaResponse> buscar(
      BusquedaRequest peticion, String usuario) {
    limites.exigir(clinicaId(), usuario);
    String texto = peticion.q();
    String digitos = digitosDe(texto);
    boolean inactivos = peticion.incluirInactivos();
    int tamano = peticion.size();
    long desde = (long) peticion.page() * tamano;
    boolean incluirDireccion = incluyeDireccion();

    long totalPropietarios = busquedas.contarCoincidencias(texto, digitos, inactivos);
    long totalMascotas = mascotas.contarCoincidencias(texto, inactivos);

    List<Propietario> hallados = busquedas.coincidencias(texto, digitos, inactivos, desde, tamano);
    int libres = tamano - hallados.size();
    List<MascotaResponse> pacientes =
        libres == 0
            ? List.of()
            : mascotas.coincidencias(
                texto, inactivos, Math.max(0, desde - totalPropietarios), libres);

    Map<Long, PropietarioResponse> fichas = fichas(hallados, pacientes, incluirDireccion);
    List<ResultadoBusquedaResponse> contenido = new ArrayList<>();
    hallados.forEach(
        p -> contenido.add(new ResultadoBusquedaResponse(fichas.get(p.getId()), null)));
    pacientes.forEach(
        m -> contenido.add(new ResultadoBusquedaResponse(fichas.get(m.propietarioId()), m)));
    return new PaginaResponse<>(
        contenido, peticion.page(), tamano, totalPropietarios + totalMascotas);
  }

  /** Fichas de los propietarios de la página, en dos consultas y no una por fila. */
  private Map<Long, PropietarioResponse> fichas(
      List<Propietario> hallados, List<MascotaResponse> pacientes, boolean incluirDireccion) {
    Set<Long> ids = new LinkedHashSet<>();
    hallados.forEach(p -> ids.add(p.getId()));
    pacientes.forEach(m -> ids.add(m.propietarioId()));
    Map<Long, List<MascotaResponse>> activas = mascotas.activasDe(ids);
    return propietarios.findAllById(ids).stream()
        .map(
            p ->
                PropietarioService.aFicha(
                    p, activas.getOrDefault(p.getId(), List.of()), incluirDireccion))
        .collect(Collectors.toMap(PropietarioResponse::id, Function.identity()));
  }

  private boolean incluyeDireccion() {
    return planes.incluyeFuncion(clinicaId(), "visitas_domicilio");
  }

  private static long clinicaId() {
    return TenantContext.actual().orElseThrow(TenantAusenteException::new);
  }

  private static String digitosDe(String texto) {
    if (!texto.matches(SOLO_TELEFONO)) {
      return "";
    }
    String digitos = texto.replaceAll("[^0-9]", "");
    return digitos.length() < 3 ? "" : digitos;
  }
}
