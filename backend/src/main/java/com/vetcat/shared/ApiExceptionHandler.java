package com.vetcat.shared;

import com.vetcat.configuracion.service.AutoasignacionDeRolesException;
import com.vetcat.configuracion.service.LogoInvalidoException;
import com.vetcat.configuracion.service.MiembroExistenteException;
import com.vetcat.configuracion.service.MiembroNoEncontradoException;
import com.vetcat.configuracion.service.PersonalInvalidoException;
import com.vetcat.configuracion.service.UltimoAdministradorException;
import com.vetcat.inventario.service.InventarioException;
import com.vetcat.mascotas.service.CitasFuturasException;
import com.vetcat.mascotas.service.MascotaNoEncontradaException;
import com.vetcat.mascotas.service.PropietarioInactivoException;
import com.vetcat.planes.service.FuncionNoDisponibleException;
import com.vetcat.planes.service.LimiteDePlanException;
import com.vetcat.planes.service.PagoPlanInvalidoException;
import com.vetcat.planes.service.PlanInvalidoException;
import com.vetcat.planes.service.PlanNombreDuplicadoException;
import com.vetcat.plataforma.service.ClinicaNoEncontradaException;
import com.vetcat.plataforma.service.PlanNoDisponibleException;
import com.vetcat.portal.service.CodigoInvalidoException;
import com.vetcat.portal.service.PropietarioYaVinculadoException;
import com.vetcat.propietarios.service.PropietarioNoEncontradoException;
import com.vetcat.propietarios.service.TelefonoDuplicadoException;
import com.vetcat.reportes.service.RangoDeReporteInvalidoException;
import com.vetcat.security.TokenTenantInvalidoException;
import com.vetcat.sesion.SinAccesoALaClinicaException;
import jakarta.validation.ConstraintViolationException;
import java.util.Comparator;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.validation.FieldError;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.MissingServletRequestParameterException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;

/**
 * Todo error sale por aquí con el sobre y sin filtrar trazas ni nombres internos.
 *
 * <p>Crece con cada módulo: una excepción de negocio, un manejador.
 */
@RestControllerAdvice
public class ApiExceptionHandler {

  @ExceptionHandler(SinAccesoALaClinicaException.class)
  @ResponseStatus(HttpStatus.FORBIDDEN)
  public Sobre<Void> sinAcceso(SinAccesoALaClinicaException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(TokenTenantInvalidoException.class)
  @ResponseStatus(HttpStatus.UNAUTHORIZED)
  public Sobre<Void> tokenInvalido(TokenTenantInvalidoException excepcion) {
    return Sobre.error("La sesión no es válida");
  }

  @ExceptionHandler(PropietarioNoEncontradoException.class)
  @ResponseStatus(HttpStatus.NOT_FOUND)
  public Sobre<Void> noEncontrado(PropietarioNoEncontradoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(MascotaNoEncontradaException.class)
  @ResponseStatus(HttpStatus.NOT_FOUND)
  public Sobre<Void> mascotaNoEncontrada(MascotaNoEncontradaException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(CitasFuturasException.class)
  @ResponseStatus(HttpStatus.CONFLICT)
  public Sobre<Void> citasFuturas(CitasFuturasException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(PropietarioInactivoException.class)
  @ResponseStatus(HttpStatus.CONFLICT)
  public Sobre<Void> propietarioInactivo(PropietarioInactivoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(TelefonoDuplicadoException.class)
  @ResponseStatus(HttpStatus.CONFLICT)
  public Sobre<Void> duplicado(TelefonoDuplicadoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(FuncionNoDisponibleException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> funcionNoDisponible(FuncionNoDisponibleException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(InventarioException.class)
  public ResponseEntity<Sobre<Void>> inventario(InventarioException excepcion) {
    return ResponseEntity.status(excepcion.getEstado()).body(Sobre.error(excepcion.getMessage()));
  }

  @ExceptionHandler(LimiteDePlanException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> limiteDePlan(LimiteDePlanException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(ClinicaNoEncontradaException.class)
  @ResponseStatus(HttpStatus.NOT_FOUND)
  public Sobre<Void> clinicaNoEncontrada(ClinicaNoEncontradaException excepcion) {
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

  @ExceptionHandler(LogoInvalidoException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> logoInvalido(LogoInvalidoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(RangoDeReporteInvalidoException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> rangoDeReporteInvalido(RangoDeReporteInvalidoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(AutoasignacionDeRolesException.class)
  @ResponseStatus(HttpStatus.FORBIDDEN)
  public Sobre<Void> autoasignacion(AutoasignacionDeRolesException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(MiembroExistenteException.class)
  @ResponseStatus(HttpStatus.CONFLICT)
  public Sobre<Void> miembroExistente(MiembroExistenteException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(CodigoInvalidoException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> codigoInvalido(CodigoInvalidoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(PropietarioYaVinculadoException.class)
  @ResponseStatus(HttpStatus.CONFLICT)
  public Sobre<Void> propietarioYaVinculado(PropietarioYaVinculadoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(MiembroNoEncontradoException.class)
  @ResponseStatus(HttpStatus.NOT_FOUND)
  public Sobre<Void> miembroNoEncontrado(MiembroNoEncontradoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(PersonalInvalidoException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> personalInvalido(PersonalInvalidoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(UltimoAdministradorException.class)
  @ResponseStatus(HttpStatus.CONFLICT)
  public Sobre<Void> ultimoAdministrador(UltimoAdministradorException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  /** Entrada que no supera {@code @Valid}: se informa el primer campo, en orden alfabético. */
  @ExceptionHandler(MethodArgumentNotValidException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> entradaInvalida(MethodArgumentNotValidException excepcion) {
    String mensaje =
        excepcion.getBindingResult().getFieldErrors().stream()
            .sorted(Comparator.comparing(FieldError::getField))
            // Un fallo de conversión trae nombres de clases Java: no sale al cliente.
            .map(e -> e.isBindingFailure() ? "La entrada no es válida" : e.getDefaultMessage())
            .findFirst()
            .orElse("La entrada no es válida");
    return Sobre.error(mensaje);
  }

  /** Cuerpo que no se puede leer: el motivo técnico no sale al cliente. */
  @ExceptionHandler(HttpMessageNotReadableException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> cuerpoIlegible(HttpMessageNotReadableException excepcion) {
    return Sobre.error("La entrada no es válida");
  }

  @ExceptionHandler({
    ConstraintViolationException.class,
    MethodArgumentTypeMismatchException.class,
    MissingServletRequestParameterException.class
  })
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> parametroInvalido(Exception excepcion) {
    return Sobre.error("La entrada no es válida");
  }

  @ExceptionHandler(AgendaException.class)
  public ResponseEntity<Sobre<Void>> agenda(AgendaException excepcion) {
    return ResponseEntity.status(excepcion.getEstado()).body(Sobre.error(excepcion.getMessage()));
  }
}
