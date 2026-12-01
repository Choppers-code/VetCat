package com.vetcat.planes.web;

import com.vetcat.planes.service.VerificadorDePlan;
import com.vetcat.tenancy.TenantAusenteException;
import com.vetcat.tenancy.TenantContext;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.core.annotation.AnnotatedElementUtils;
import org.springframework.stereotype.Component;
import org.springframework.web.method.HandlerMethod;
import org.springframework.web.servlet.HandlerInterceptor;

/**
 * Comprueba la función del plan antes de ejecutar el controlador (PLA-004).
 *
 * <p>La clínica sale del tenant de la petición, que a su vez sale del token; nunca de un parámetro.
 * La lectura del plan se hace en cada petición: no hay caché que sobreviva a un cambio de plan.
 */
@Component
public class PlanInterceptor implements HandlerInterceptor {

  private final VerificadorDePlan planes;

  public PlanInterceptor(VerificadorDePlan planes) {
    this.planes = planes;
  }

  @Override
  public boolean preHandle(
      HttpServletRequest peticion, HttpServletResponse respuesta, Object manejador) {
    if (!(manejador instanceof HandlerMethod metodo)) {
      return true;
    }
    RequiereFuncion anotacion =
        AnnotatedElementUtils.findMergedAnnotation(metodo.getMethod(), RequiereFuncion.class);
    if (anotacion == null) {
      anotacion =
          AnnotatedElementUtils.findMergedAnnotation(metodo.getBeanType(), RequiereFuncion.class);
    }
    if (anotacion == null) {
      return true;
    }
    long clinicaId = TenantContext.actual().orElseThrow(TenantAusenteException::new);
    planes.exigirFuncion(clinicaId, anotacion.value());
    return true;
  }
}
