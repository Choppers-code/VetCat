package com.vetcat.sesion;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.web.filter.ForwardedHeaderFilter;

/**
 * Con `VETCAT_FORWARD_HEADERS=none` la API ignora las cabeceras; con `framework` (y con `native` en
 * Tomcat) la IP remota pasa a ser la del cliente real, que es la que usa el límite del login.
 */
class CabecerasDelProxyTest {

  @Test
  void el_filtro_de_reenvio_cambia_la_ip_remota_por_la_del_cliente() throws Exception {
    MockHttpServletRequest peticion = new MockHttpServletRequest();
    peticion.setRemoteAddr("10.0.0.1");
    peticion.addHeader("X-Forwarded-For", "203.0.113.7");

    AtomicReference<String> vista = new AtomicReference<>();
    new ForwardedHeaderFilter()
        .doFilter(
            peticion,
            new MockHttpServletResponse(),
            (solicitud, respuesta) -> vista.set(solicitud.getRemoteAddr()));

    assertThat(vista.get()).isEqualTo("203.0.113.7");
  }

  @Test
  void sin_filtro_la_cabecera_no_cambia_la_ip_remota() {
    MockHttpServletRequest peticion = new MockHttpServletRequest();
    peticion.setRemoteAddr("10.0.0.1");
    peticion.addHeader("X-Forwarded-For", "203.0.113.7");

    assertThat(peticion.getRemoteAddr()).isEqualTo("10.0.0.1");
  }
}
