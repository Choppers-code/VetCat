package com.vetcat.vacunas;

import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Configuration;

/** Enlaza la configuración de vacunas con su registro de propiedades. */
@Configuration(proxyBeanMethods = false)
@EnableConfigurationProperties(VacunasProperties.class)
public class VacunasConfig {}
