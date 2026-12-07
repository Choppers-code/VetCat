package com.vetcat.catalogo.service;

import com.vetcat.catalogo.entity.UsuarioClinica;
import com.vetcat.catalogo.repository.ClinicaRepository;
import com.vetcat.catalogo.repository.UsuarioClinicaRepository;
import java.time.ZoneId;
import java.util.Collection;
import java.util.Comparator;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Datos globales que los módulos de clínica necesitan consultar sin acceder a sus repositorios. */
@Service
@Transactional("catalogoTransactionManager")
public class CatalogoFachada {

  public record VeterinarioActivo(Long id, UUID keycloakId) {}

  /** Datos de la clínica que encabezan sus documentos (CON-010). */
  public record Membrete(
      String nombre, String direccion, String telefono, byte[] logo, ZoneId zona) {}

  private final ClinicaRepository clinicas;
  private final UsuarioClinicaRepository membresias;

  public CatalogoFachada(ClinicaRepository clinicas, UsuarioClinicaRepository membresias) {
    this.clinicas = clinicas;
    this.membresias = membresias;
  }

  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public Optional<ZoneId> zonaHorariaActiva(long clinicaId) {
    return clinicas
        .findById(clinicaId)
        .filter(clinica -> "ACTIVA".equals(clinica.getEstado()))
        .map(clinica -> ZoneId.of(clinica.getZonaHoraria()));
  }

  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public Membrete membrete(long clinicaId) {
    var clinica = clinicas.findById(clinicaId).orElseThrow();
    return new Membrete(
        clinica.getNombre(),
        clinica.getDireccion(),
        clinica.getTelefonoContacto(),
        clinica.getLogo(),
        ZoneId.of(clinica.getZonaHoraria()));
  }

  /**
   * Personas de personal activas: el uso del límite \`usuarios\` (PLA-003). Los roles llegan del
   * módulo que los define, para que el uso y el límite cuenten lo mismo.
   */
  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public long contarPersonalActivo(long clinicaId, Collection<String> roles) {
    return membresias.contarPersonasActivas(clinicaId, roles);
  }

  /** Veterinarios activos: el uso del límite \`veterinarios\` (PLA-003). */
  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public long contarVeterinariosActivos(long clinicaId) {
    return membresias.countByClinicaIdAndRolAndEstado(clinicaId, "veterinario", "ACTIVO");
  }

  /** Nombre visible del veterinario activo, si se guardó al darlo de alta (EXP-009). */
  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public Optional<String> nombreDeVeterinario(long clinicaId, UUID keycloakId) {
    return membresias
        .findByKeycloakIdAndClinicaIdAndRolAndEstado(keycloakId, clinicaId, "veterinario", "ACTIVO")
        .map(UsuarioClinica::getNombre)
        .filter(nombre -> nombre != null && !nombre.isBlank());
  }

  /** Nombre por id de membresía, aunque ya esté de baja: sus citas pasadas lo conservan. */
  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public Optional<String> nombreDeVeterinarioPorId(long clinicaId, long veterinarioId) {
    return membresias
        .findById(veterinarioId)
        .filter(m -> m.getClinicaId() == clinicaId && "veterinario".equals(m.getRol()))
        .map(UsuarioClinica::getNombre)
        .filter(nombre -> nombre != null && !nombre.isBlank());
  }

  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public Optional<UUID> keycloakIdDeVeterinarioActivo(long clinicaId, long veterinarioId) {
    return membresias
        .findByIdAndClinicaIdAndRolAndEstado(veterinarioId, clinicaId, "veterinario", "ACTIVO")
        .map(UsuarioClinica::getKeycloakId);
  }

  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public Optional<Long> veterinarioIdActivo(long clinicaId, UUID keycloakId) {
    return membresias
        .findByKeycloakIdAndClinicaIdAndRolAndEstado(keycloakId, clinicaId, "veterinario", "ACTIVO")
        .map(UsuarioClinica::getId);
  }

  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public List<VeterinarioActivo> veterinariosActivos(long clinicaId) {
    return membresias.findByClinicaIdAndRolIn(clinicaId, List.of("veterinario")).stream()
        .filter(membresia -> "ACTIVO".equals(membresia.getEstado()))
        .sorted(Comparator.comparing(UsuarioClinica::getId))
        .map(membresia -> new VeterinarioActivo(membresia.getId(), membresia.getKeycloakId()))
        .toList();
  }

  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public Optional<Long> membresiaActiva(long clinicaId, UUID keycloakId) {
    return membresias
        .findByKeycloakIdAndClinicaIdAndEstado(keycloakId, clinicaId, "ACTIVO")
        .stream()
        .findFirst()
        .map(UsuarioClinica::getId);
  }

  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public Optional<Long> miembroActivoId(long clinicaId, UUID keycloakId, Collection<String> roles) {
    return membresias
        .findByKeycloakIdAndClinicaIdAndEstado(keycloakId, clinicaId, "ACTIVO")
        .stream()
        .filter(membresia -> roles.contains(membresia.getRol()))
        .map(UsuarioClinica::getId)
        .min(Long::compareTo);
  }
}
