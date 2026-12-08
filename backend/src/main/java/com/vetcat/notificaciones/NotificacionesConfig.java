package com.vetcat.notificaciones;

import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Configuration;

/** Habilita la configuración del módulo de notificaciones. */
@Configuration(proxyBeanMethods = false)
@EnableConfigurationProperties(NotificacionesProperties.class)
public class NotificacionesConfig {}
