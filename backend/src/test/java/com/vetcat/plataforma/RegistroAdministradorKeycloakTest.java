package com.vetcat.plataforma;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.vetcat.plataforma.service.AdministradorNoDisponibleException;
import com.vetcat.plataforma.service.RegistroAdministrador;
import com.vetcat.plataforma.service.RegistroAdministradorKeycloak;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/** Contrato del adaptador contra la Admin API de Keycloak (CLI-002), con un doble. */
class RegistroAdministradorKeycloakTest {

  private static final String CORREO = "ana@vetcat.dev";
  private static final Long CLINICA = 7L;

  private AdminApiFalsa keycloak;
  private RegistroAdministrador registro;

  @BeforeEach
  void levanta() {
    keycloak = new AdminApiFalsa();
    registro = new RegistroAdministradorKeycloak(propiedades(null));
  }

  @AfterEach
  void apaga() {
    keycloak.close();
  }

  private KeycloakAdminProperties propiedades(String secreto) {
    return new KeycloakAdminProperties(
        keycloak.url(),
        "vetcat",
        new KeycloakAdminProperties.Admin(
            "admin-cli", secreto, AdminApiFalsa.USUARIO, AdminApiFalsa.CLAVE));
  }

  @Test
  void crea_el_usuario_con_el_rol_y_le_envia_el_correo() {
    UUID id = registro.registrar(CLINICA, "Ana", CORREO);

    assertThat(id).isEqualTo(AdminApiFalsa.idDe(CORREO));
    assertThat(keycloak.creaciones()).isEqualTo(1);
    assertThat(keycloak.usuarios()).containsEntry(CORREO, id.toString());
    assertThat(keycloak.rolesDe(id.toString())).containsExactly("clinica_admin");
    assertThat(keycloak.destinatarios()).containsExactly(CORREO);
    assertThat(keycloak.acciones()).containsExactly("VERIFY_EMAIL", "UPDATE_PASSWORD");
  }

  @Test
  void reutiliza_el_usuario_existente_sin_duplicarlo_ni_repetir_el_rol() {
    keycloak.siembra(CORREO);

    UUID primera = registro.registrar(CLINICA, "Ana", CORREO);
    UUID segunda = registro.registrar(CLINICA, "Ana", CORREO);

    assertThat(primera).isEqualTo(segunda).isEqualTo(AdminApiFalsa.idDe(CORREO));
    assertThat(keycloak.creaciones()).isZero();
    assertThat(keycloak.asignaciones()).isEqualTo(1);
    assertThat(keycloak.usuarios()).hasSize(1);
    assertThat(keycloak.acciones()).hasSize(4);
  }

  @Test
  void si_otra_peticion_creo_el_usuario_antes_reutiliza_el_409() {
    keycloak.conflictoAlCrear();

    UUID id = registro.registrar(CLINICA, "Ana", CORREO);

    assertThat(id).isEqualTo(AdminApiFalsa.idDe(CORREO));
    assertThat(keycloak.creaciones()).isZero();
    assertThat(keycloak.rolesDe(id.toString())).containsExactly("clinica_admin");
  }

  @Test
  void con_secreto_usa_la_cuenta_de_servicio() {
    registro = new RegistroAdministradorKeycloak(propiedades(AdminApiFalsa.SECRETO));

    UUID id = registro.registrar(CLINICA, "Ana", CORREO);

    assertThat(id).isEqualTo(AdminApiFalsa.idDe(CORREO));
    assertThat(keycloak.rolesDe(id.toString())).containsExactly("clinica_admin");
  }

  @Test
  void si_keycloak_no_esta_escuchando_lanza_no_disponible() {
    keycloak.close();

    assertThatThrownBy(() -> registro.registrar(CLINICA, "Ana", CORREO))
        .isInstanceOf(AdministradorNoDisponibleException.class);
  }

  @Test
  void si_keycloak_falla_lanza_no_disponible() {
    keycloak.falla();

    assertThatThrownBy(() -> registro.registrar(CLINICA, "Ana", CORREO))
        .isInstanceOf(AdministradorNoDisponibleException.class)
        .hasMessageContaining("Keycloak");
  }

  @Test
  void sin_credenciales_la_api_falla_cerrada() {
    registro =
        new RegistroAdministradorKeycloak(
            new KeycloakAdminProperties(
                keycloak.url(),
                "vetcat",
                new KeycloakAdminProperties.Admin("admin-cli", null, null, null)));

    assertThatThrownBy(() -> registro.registrar(CLINICA, "Ana", CORREO))
        .isInstanceOf(AdministradorNoDisponibleException.class);
  }
}
