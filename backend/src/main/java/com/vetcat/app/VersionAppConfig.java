package com.vetcat.app;

import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Configuration;

/** Habilita la configuración de la versión mínima de la app. */
@Configuration(proxyBeanMethods = false)
@EnableConfigurationProperties(VersionAppProperties.class)
public class VersionAppConfig {}
