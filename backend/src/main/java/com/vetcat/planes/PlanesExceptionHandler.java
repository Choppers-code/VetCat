package com.vetcat.planes;

import com.vetcat.planes.service.FuncionNoDisponibleException;
import com.vetcat.planes.service.LimiteDePlanException;
import com.vetcat.planes.service.PagoPlanInvalidoException;
import com.vetcat.planes.service.PlanInvalidoException;
import com.vetcat.planes.service.PlanNombreDuplicadoException;
import com.vetcat.plataforma.service.PlanNoDisponibleException;
import com.vetcat.shared.Sobre;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestControllerAdvice;

/** Errores del catálogo de planes y de la vigencia. */
@RestControllerAdvice
public class PlanesExceptionHandler {

  @ExceptionHandler(FuncionNoDisponibleException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> funcionNoDisponible(FuncionNoDisponibleException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(LimiteDePlanException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> limiteDePlan(LimiteDePlanException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(PlanNoDisponibleException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> planNoDisponible(PlanNoDisponibleException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(PlanInvalidoException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> planInvalido(PlanInvalidoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(PlanNombreDuplicadoException.class)
  @ResponseStatus(HttpStatus.CONFLICT)
  public Sobre<Void> planDuplicado(PlanNombreDuplicadoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(PagoPlanInvalidoException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> pagoInvalido(PagoPlanInvalidoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }
}
