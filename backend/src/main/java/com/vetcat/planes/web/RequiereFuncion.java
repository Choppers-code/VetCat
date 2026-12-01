package com.vetcat.planes.web;

import java.lang.annotation.Documented;
import java.lang.annotation.ElementType;
import java.lang.annotation.Retention;
import java.lang.annotation.RetentionPolicy;
import java.lang.annotation.Target;

/**
 * Marca una operación que exige una función del plan de la clínica (PLA-004).
 *
 * <p>El rol puede permitirla; sin la función en el plan, la petición se rechaza con 422.
 */
@Target({ElementType.METHOD, ElementType.TYPE})
@Retention(RetentionPolicy.RUNTIME)
@Documented
public @interface RequiereFuncion {

  /** Clave de la función del plan: {@code ventas}, {@code inventario}, etc. */
  String value();
}
