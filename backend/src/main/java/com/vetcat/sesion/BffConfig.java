package com.vetcat.sesion;

import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Configuration;

/** Habilita la configuración del BFF de login y su límite de intentos (ADR-0013). */
@Configuration(proxyBeanMethods = false)
@EnableConfigurationProperties({BffProperties.class, LimiteDeLoginProperties.class})
public class BffConfig {}
