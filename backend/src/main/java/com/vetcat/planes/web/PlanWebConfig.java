package com.vetcat.planes.web;

import org.springframework.context.annotation.Configuration;
import org.springframework.web.servlet.config.annotation.InterceptorRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

/** Registra la verificación de funciones para toda la API de negocio. */
@Configuration(proxyBeanMethods = false)
public class PlanWebConfig implements WebMvcConfigurer {

  private final PlanInterceptor interceptor;

  public PlanWebConfig(PlanInterceptor interceptor) {
    this.interceptor = interceptor;
  }

  @Override
  public void addInterceptors(InterceptorRegistry registro) {
    registro.addInterceptor(interceptor).addPathPatterns("/api/v1/**");
  }
}
