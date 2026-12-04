package com.vetcat.inventario.service;

import java.util.Optional;
import org.springframework.stereotype.Component;

/** Puerto interno hacia el catálogo de conceptos, aislado de su esquema y persistencia. */
public interface ConceptoInventario {

  enum Tipo {
    PRODUCTO,
    SERVICIO
  }

  Optional<Tipo> tipoEnClinica(long clinicaId, long conceptoId);
}

/** Adaptador provisional hasta que #205 proporcione la validación real del catálogo. */
@Component
class AceptadorTemporalDeConceptos implements ConceptoInventario {

  @Override
  public Optional<Tipo> tipoEnClinica(long clinicaId, long conceptoId) {
    return clinicaId > 0 && conceptoId > 0 ? Optional.of(Tipo.PRODUCTO) : Optional.empty();
  }
}
