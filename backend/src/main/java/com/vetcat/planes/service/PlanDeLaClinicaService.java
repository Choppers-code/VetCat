package com.vetcat.planes.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.configuracion.service.PersonalClinicaService;
import com.vetcat.mascotas.service.MascotaFachada;
import com.vetcat.planes.dto.PlanDeClinicaResponse;
import com.vetcat.planes.dto.UsoDeLimiteResponse;
import com.vetcat.planes.dto.VigenciaResponse;
import com.vetcat.plataforma.service.PlanNoDisponibleException;
import java.util.List;
import java.util.Map;
import java.util.OptionalLong;
import org.springframework.stereotype.Service;

/**
 * Consulta del plan de la clínica con su vigencia y el uso actual (PLA-005).
 *
 * <p>Los contadores salen de su dueño: las mascotas por la fachada de mascotas y el personal por la
 * del catálogo, con el mismo conjunto de roles que usa Configuración. Un límite cuyo recurso el
 * código no sabe medir no se inventa: no se muestra.
 */
@Service
public class PlanDeLaClinicaService {

  private final VerificadorDePlan verificador;
  private final VigenciaDePlan vigencia;
  private final MascotaFachada mascotas;
  private final CatalogoFachada catalogo;

  public PlanDeLaClinicaService(
      VerificadorDePlan verificador,
      VigenciaDePlan vigencia,
      MascotaFachada mascotas,
      CatalogoFachada catalogo) {
    this.verificador = verificador;
    this.vigencia = vigencia;
    this.mascotas = mascotas;
    this.catalogo = catalogo;
  }

  /**
   * Plan de la clínica, su vigencia y el uso frente a cada límite.
   *
   * @throws PlanNoDisponibleException si la clínica no tiene plan
   */
  public PlanDeClinicaResponse consultar(long clinicaId) {
    PlanDeClinica plan = verificador.planDe(clinicaId).orElseThrow(PlanNoDisponibleException::new);
    VigenciaDePlan.Situacion situacion = vigencia.situacion(clinicaId);
    return new PlanDeClinicaResponse(
        plan.nombre(),
        plan.funciones().stream().sorted().toList(),
        new VigenciaResponse(
            situacion.hasta(),
            situacion.diasRestantes(),
            situacion.enGracia(),
            situacion.vencida()),
        limites(plan, clinicaId));
  }

  private List<UsoDeLimiteResponse> limites(PlanDeClinica plan, long clinicaId) {
    return plan.limites().entrySet().stream()
        .sorted(Map.Entry.comparingByKey())
        .flatMap(
            limite ->
                usoDe(clinicaId, limite.getKey()).stream()
                    .mapToObj(
                        uso -> new UsoDeLimiteResponse(limite.getKey(), limite.getValue(), uso)))
        .toList();
  }

  private OptionalLong usoDe(long clinicaId, String recurso) {
    return switch (recurso) {
      case "mascotas" -> OptionalLong.of(mascotas.contarActivas());
      case "usuarios" ->
          OptionalLong.of(
              catalogo.contarPersonalActivo(clinicaId, PersonalClinicaService.ROLES_DE_PERSONAL));
      case "veterinarios" -> OptionalLong.of(catalogo.contarVeterinariosActivos(clinicaId));
      default -> OptionalLong.empty();
    };
  }
}
