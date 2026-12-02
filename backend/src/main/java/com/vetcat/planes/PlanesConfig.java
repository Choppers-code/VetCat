package com.vetcat.planes;

import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;

/** Habilita la configuración de vigencia y el proceso programado de suspensión (PLA-007). */
@Configuration
@EnableConfigurationProperties(PlanesProperties.class)
@EnableScheduling
public class PlanesConfig {}
