package com.vetcat.vacunas;

import com.vetcat.vacunas.repository.VacunaCatalogoRepository;
import org.springframework.context.annotation.Configuration;
import org.springframework.data.jpa.repository.config.EnableJpaRepositories;
import org.springframework.data.repository.config.BootstrapMode;

@Configuration(proxyBeanMethods = false)
@EnableJpaRepositories(
    basePackageClasses = VacunaCatalogoRepository.class,
    entityManagerFactoryRef = "tenantEntityManagerFactory",
    transactionManagerRef = "tenantTransactionManager",
    bootstrapMode = BootstrapMode.LAZY)
public class VacunasPersistenceConfig {}
