package com.vetcat.expediente;

import com.vetcat.expediente.repository.ConsultaRepository;
import org.springframework.context.annotation.Configuration;
import org.springframework.data.jpa.repository.config.EnableJpaRepositories;
import org.springframework.data.repository.config.BootstrapMode;

/** Repositorios del expediente en el esquema de la clínica activa. */
@Configuration(proxyBeanMethods = false)
@EnableJpaRepositories(
    basePackageClasses = ConsultaRepository.class,
    entityManagerFactoryRef = "tenantEntityManagerFactory",
    transactionManagerRef = "tenantTransactionManager",
    bootstrapMode = BootstrapMode.LAZY)
public class ExpedientePersistenceConfig {}
