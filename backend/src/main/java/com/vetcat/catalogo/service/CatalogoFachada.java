package com.vetcat.catalogo.service;

import com.vetcat.catalogo.entity.Clinica;
import com.vetcat.catalogo.entity.UsuarioClinica;
import com.vetcat.catalogo.repository.ClinicaRepository;
import com.vetcat.catalogo.repository.UsuarioClinicaRepository;
import java.time.ZoneId;
import java.util.Collection;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Datos globales que los módulos de clínica necesitan consultar sin acceder a sus repositorios. */
@Service
@Transactional("catalogoTransactionManager")
public class CatalogoFachada {

  public record VeterinarioActivo(Long id, UUID keycloakId, String nombre) {}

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

  /** Clínicas activas: las que recorre la limpieza de retención de notificaciones (NOT-006). */
  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public List<Long> clinicasActivas() {
    return clinicas.findAll().stream()
        .filter(clinica -> "ACTIVA".equals(clinica.getEstado()))
        .map(Clinica::getId)
        .toList();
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

  /** Nombres visibles de miembros de la clínica por id de membresía; nunca llama a Keycloak. */
  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public Map<Long, String> nombresDeMiembros(long clinicaId, Collection<Long> ids) {
    if (ids == null || ids.isEmpty()) {
      return Map.of();
    }
    return membresias.findAllById(ids).stream()
        .filter(membresia -> membresia.getClinicaId() == clinicaId)
        .collect(
            Collectors.toMap(
                UsuarioClinica::getId,
                membresia -> membresia.getNombre() == null ? "" : membresia.getNombre(),
                (primero, segundo) -> primero));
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
        .map(
            membresia ->
                new VeterinarioActivo(
                    membresia.getId(), membresia.getKeycloakId(), membresia.getNombre()))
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

  /** Identidad y estado de una clínica global, con la fila bloqueada para cambiarla (CLI). */
  public record ClinicaAdministrativa(Long id, String nombre, String estado) {}

  /** Bloquea la fila de la clínica hasta el fin de la transacción y devuelve sus datos. */
  @Transactional("catalogoTransactionManager")
  public Optional<ClinicaAdministrativa> bloquearClinica(long clinicaId) {
    return clinicas.bloquearPorId(clinicaId).map(CatalogoFachada::aAdministrativa);
  }

  /** Edita solo los datos administrativos de la clínica (CLI-003) y los deja escritos. */
  @Transactional("catalogoTransactionManager")
  public void editarDatosAdministrativos(
      long clinicaId,
      String nombre,
      String correoContacto,
      String telefonoContacto,
      String zonaHoraria) {
    // La fila se bloquea antes de escribir: el flush guarda la entidad completa, estado incluido
    // (Clinica no es @DynamicUpdate), y no debe pisar una baja concurrente.
    Clinica clinica = clinicas.bloquearPorId(clinicaId).orElseThrow();
    clinica.editarDatosAdministrativos(nombre, correoContacto, telefonoContacto, zonaHoraria);
    clinicas.saveAndFlush(clinica);
  }

  /** Cambia el estado de la clínica y lo deja escrito; la transición la decide plataforma. */
  @Transactional("catalogoTransactionManager")
  public void cambiarEstado(long clinicaId, String estado) {
    Clinica clinica = clinicas.bloquearPorId(clinicaId).orElseThrow();
    clinica.setEstado(estado);
    clinicas.saveAndFlush(clinica);
  }

  private static ClinicaAdministrativa aAdministrativa(Clinica clinica) {
    return new ClinicaAdministrativa(clinica.getId(), clinica.getNombre(), clinica.getEstado());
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
