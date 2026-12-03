package com.vetcat.portal;

import com.vetcat.portal.repository.VinculacionPortalRepository;
import org.springframework.context.annotation.Configuration;
import org.springframework.data.jpa.repository.config.EnableJpaRepositories;
import org.springframework.data.repository.config.BootstrapMode;

/** Repositorios del portal en el esquema de la clínica activa. */
@Configuration(proxyBeanMethods = false)
@EnableJpaRepositories(
    basePackageClasses = VinculacionPortalRepository.class,
    entityManagerFactoryRef = "tenantEntityManagerFactory",
    transactionManagerRef = "tenantTransactionManager",
    bootstrapMode = BootstrapMode.LAZY)
public class PortalPersistenceConfig {}
