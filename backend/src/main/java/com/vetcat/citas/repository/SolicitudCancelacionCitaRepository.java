package com.vetcat.citas.repository;

import com.vetcat.citas.entity.SolicitudCancelacionCita;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SolicitudCancelacionCitaRepository
    extends JpaRepository<SolicitudCancelacionCita, Long> {

  Optional<SolicitudCancelacionCita> findByCitaIdAndEstado(Long citaId, String estado);

  Optional<SolicitudCancelacionCita> findByCitaId(Long citaId);
}
