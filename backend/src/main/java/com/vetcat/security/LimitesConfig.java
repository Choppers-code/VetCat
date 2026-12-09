package com.vetcat.security;

import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Configuration;

/** Habilita la configuración del límite de peticiones. */
@Configuration(proxyBeanMethods = false)
@EnableConfigurationProperties(LimiteDeTasaProperties.class)
public class LimitesConfig {}
