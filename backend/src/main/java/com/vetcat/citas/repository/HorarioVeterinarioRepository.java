package com.vetcat.citas.repository;

import com.vetcat.citas.entity.HorarioVeterinario;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HorarioVeterinarioRepository extends JpaRepository<HorarioVeterinario, Long> {
  List<HorarioVeterinario> findAllByOrderById();

  List<HorarioVeterinario> findByVeterinarioIdOrderById(Long veterinarioId);
}
