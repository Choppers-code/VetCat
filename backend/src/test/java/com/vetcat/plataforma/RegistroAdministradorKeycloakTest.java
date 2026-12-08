package com.vetcat.plataforma;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.vetcat.plataforma.service.AdministradorNoDisponibleException;
import com.vetcat.plataforma.service.RegistroAdministrador;
import com.vetcat.plataforma.service.RegistroAdministradorKeycloak;
import com.vetcat.plataforma.service.RegistroDePersonal;
import java.util.Set;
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
  private RegistroDePersonal personal;

  @BeforeEach
  void levanta() {
    keycloak = new AdminApiFalsa();
    RegistroAdministradorKeycloak adaptador = new RegistroAdministradorKeycloak(propiedades(null));
    registro = adaptador;
    personal = adaptador;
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
    assertThat(keycloak.usuarios()).containsEntry(id.toString(), CORREO);
    assertThat(keycloak.rolesDe(id.toString())).containsExactly("clinica_admin");
    assertThat(keycloak.destinatarios()).containsExactly(CORREO);
    assertThat(keycloak.acciones()).containsExactly("VERIFY_EMAIL", "UPDATE_PASSWORD");
    assertThat(keycloak.estaVerificado(id.toString())).isFalse();
    assertThat(keycloak.tokens())
        .containsExactly(new AdminApiFalsa.TokenPedido("password", "master"));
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
    assertThat(keycloak.tokens())
        .hasSize(2)
        .allMatch(token -> "password".equals(token.grantType()) && "master".equals(token.realm()));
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
  void con_dos_usuarios_para_el_mismo_correo_falla_cerrado() {
    keycloak.siembra(CORREO);
    keycloak.siembraDuplicado(CORREO);

    assertThatThrownBy(() -> registro.registrar(CLINICA, "Ana", CORREO))
        .isInstanceOf(AdministradorNoDisponibleException.class);

    assertThat(keycloak.asignaciones()).isZero();
    assertThat(keycloak.destinatarios()).isEmpty();
  }

  @Test
  void reenvia_el_correo_a_un_usuario_ya_verificado() {
    keycloak.siembraVerificado(CORREO);

    UUID id = registro.registrar(CLINICA, "Ana", CORREO);

    assertThat(id).isEqualTo(AdminApiFalsa.idDe(CORREO));
    assertThat(keycloak.verificadosAlEnviar()).containsExactly(true);
    assertThat(keycloak.acciones()).containsExactly("VERIFY_EMAIL", "UPDATE_PASSWORD");
  }

  @Test
  void con_secreto_usa_la_cuenta_de_servicio() {
    registro = new RegistroAdministradorKeycloak(propiedades(AdminApiFalsa.SECRETO));

    UUID id = registro.registrar(CLINICA, "Ana", CORREO);

    assertThat(id).isEqualTo(AdminApiFalsa.idDe(CORREO));
    assertThat(keycloak.rolesDe(id.toString())).containsExactly("clinica_admin");
    assertThat(keycloak.tokens())
        .containsExactly(new AdminApiFalsa.TokenPedido("client_credentials", "vetcat"));
  }

  @Test
  void si_keycloak_no_esta_escuchando_lanza_no_disponible() {
    keycloak.close();

    assertThatThrownBy(() -> registro.registrar(CLINICA, "Ana", CORREO))
        .isInstanceOf(AdministradorNoDisponibleException.class);
  }

  @Test
  void si_keycloak_falla_lanza_no_disponible_con_la_causa() {
    keycloak.falla();

    assertThatThrownBy(() -> registro.registrar(CLINICA, "Ana", CORREO))
        .isInstanceOf(AdministradorNoDisponibleException.class)
        .hasMessageContaining("Keycloak")
        .hasCauseInstanceOf(org.springframework.web.client.RestClientResponseException.class);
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

  @Test
  void el_personal_se_crea_con_todos_sus_roles_y_recibe_el_correo() {
    UUID id = personal.registrar(CLINICA, "Vera", CORREO, Set.of("veterinario", "recepcionista"));

    assertThat(keycloak.rolesDe(id.toString()))
        .containsExactlyInAnyOrder("veterinario", "recepcionista");
    assertThat(keycloak.asignaciones()).isEqualTo(2);
    assertThat(keycloak.destinatarios()).containsExactly(CORREO);
  }

  @Test
  void el_personal_reutiliza_la_cuenta_y_no_duplica_ni_quita_roles() {
    keycloak.siembra(CORREO);

    UUID id = personal.registrar(CLINICA, "Vera", CORREO, Set.of("veterinario"));
    personal.registrar(CLINICA + 1, "Vera", CORREO, Set.of("veterinario", "recepcionista"));

    assertThat(keycloak.creaciones()).isZero();
    assertThat(keycloak.usuarios()).hasSize(1);
    assertThat(keycloak.rolesDe(id.toString()))
        .containsExactlyInAnyOrder("veterinario", "recepcionista");
    assertThat(keycloak.asignaciones()).isEqualTo(2);
  }

  @Test
  void si_keycloak_no_esta_escuchando_el_alta_de_personal_falla_cerrada() {
    keycloak.close();

    assertThatThrownBy(() -> personal.registrar(CLINICA, "Vera", CORREO, Set.of("veterinario")))
        .isInstanceOf(AdministradorNoDisponibleException.class);
  }
}
