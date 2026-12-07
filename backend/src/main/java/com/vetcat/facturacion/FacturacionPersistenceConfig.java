package com.vetcat.facturacion;

import com.vetcat.facturacion.repository.ConceptoRepository;
import com.vetcat.facturacion.repository.LineaTicketRepository;
import com.vetcat.facturacion.repository.PagoRepository;
import com.vetcat.facturacion.repository.TicketRepository;
import org.springframework.context.annotation.Configuration;
import org.springframework.data.jpa.repository.config.EnableJpaRepositories;
import org.springframework.data.repository.config.BootstrapMode;

/** Repositorios de caja en la unidad de persistencia del tenant. */
@Configuration(proxyBeanMethods = false)
@EnableJpaRepositories(
    basePackageClasses = {
      ConceptoRepository.class,
      TicketRepository.class,
      LineaTicketRepository.class,
      PagoRepository.class
    },
    entityManagerFactoryRef = "tenantEntityManagerFactory",
    transactionManagerRef = "tenantTransactionManager",
    bootstrapMode = BootstrapMode.LAZY)
public class FacturacionPersistenceConfig {}
