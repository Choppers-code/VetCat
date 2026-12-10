package com.vetcat;

import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.methods;
import static org.assertj.core.api.Assertions.assertThat;

import com.tngtech.archunit.base.DescribedPredicate;
import com.tngtech.archunit.core.domain.JavaClasses;
import com.tngtech.archunit.core.domain.JavaMethod;
import com.tngtech.archunit.core.importer.ClassFileImporter;
import com.tngtech.archunit.core.importer.ImportOption;
import com.tngtech.archunit.lang.ArchCondition;
import com.tngtech.archunit.lang.ConditionEvents;
import com.tngtech.archunit.lang.SimpleConditionEvent;
import java.util.Set;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * Prueba transversal de autorización: ningún endpoint queda abierto a cualquier usuario autenticado
 * por olvido.
 *
 * <p>{@code SeguridadConfig} solo exige un token válido ({@code anyRequest().authenticated()}); el
 * rol lo decide un {@code @PreAuthorize}. En el repo se pone en dos lugares, y los dos valen: en el
 * controlador (método o clase) o en el método del servicio o fachada que el endpoint llama (o en su
 * clase). Esta prueba falla si un endpoint no tiene ninguno de los dos.
 *
 * <p>Las matrices de roles de cada módulo ({@code MatrizDeRolesTest}, {@code
 * AgendaMatrizDeRolesTest}) comprueban que cada rol reciba lo que debe. Esta no mira qué roles se
 * permiten, solo que alguien lo haya decidido; cubre también los módulos que no tienen matriz.
 */
class EndpointsConPermisosTest {

  private static final JavaClasses CLASES =
      new ClassFileImporter()
          .withImportOption(new ImportOption.DoNotIncludeTests())
          .importPackages("com.vetcat");

  /**
   * Endpoints que a propósito no piden rol: los de sesión se autentican con el token de identidad
   * de Keycloak, antes de que el usuario abra una clínica, así que todavía no tiene un rol de
   * clínica; la versión mínima de la app es pública. Agregar uno aquí es una decisión de seguridad:
   * va en el PR con su motivo y lo revisa arquitectura.
   */
  private static final Set<String> SIN_ROL_A_PROPOSITO =
      Set.of(
          // Lista las clínicas del usuario (IDA-002).
          "com.vetcat.sesion.SesionController.clinicas",
          // Abre una clínica y devuelve el token de tenant (IDA-003); valida la membresía.
          "com.vetcat.sesion.SesionController.abrir",
          // Canjea el código de vinculación (IDA-008): quien canjea aún no pertenece a la clínica.
          "com.vetcat.portal.controller.CanjeController.canjear",
          // Versión mínima de la app: la consulta la app antes de iniciar sesión.
          "com.vetcat.app.controller.VersionAppController.version",
          // Login propio (ADR-0013): quien llama aún no tiene token; Keycloak decide
          // las credenciales y el endpoint responde 401 sin revelar el motivo.
          "com.vetcat.sesion.controller.SesionBffController.iniciar",
          // Renueva con el token de refresco, que viaja en el cuerpo.
          "com.vetcat.sesion.controller.SesionBffController.renovar",
          // Revoca la sesión; es idempotente.
          "com.vetcat.sesion.controller.SesionBffController.cerrar");

  private static final DescribedPredicate<JavaMethod> ENDPOINTS =
      DescribedPredicate.describe(
          "son endpoints de un @RestController",
          metodo ->
              metodo.getOwner().isAnnotatedWith(RestController.class)
                  && (metodo.isAnnotatedWith(RequestMapping.class)
                      || metodo.isMetaAnnotatedWith(RequestMapping.class)));

  private static final DescribedPredicate<JavaMethod> NO_EXCEPTUADOS =
      DescribedPredicate.describe(
          "no están en SIN_ROL_A_PROPOSITO",
          metodo -> !SIN_ROL_A_PROPOSITO.contains(nombre(metodo)));

  private static final ArchCondition<JavaMethod> DECIDIR_QUIEN_ENTRA =
      new ArchCondition<>(
          "tener @PreAuthorize en el endpoint, en su controlador o en el servicio que llama") {
        @Override
        public void check(JavaMethod metodo, ConditionEvents eventos) {
          if (!protegido(metodo)) {
            eventos.add(
                SimpleConditionEvent.violated(
                    metodo,
                    nombre(metodo)
                        + " no tiene @PreAuthorize ni llama a un método de servicio que lo tenga:"
                        + " cualquier usuario autenticado de la clínica podría usarlo."));
          }
        }
      };

  @Test
  void todo_endpoint_decide_que_roles_entran() {
    methods().that(ENDPOINTS).and(NO_EXCEPTUADOS).should(DECIDIR_QUIEN_ENTRA).check(CLASES);
  }

  /** Una excepción que ya no existe (endpoint renombrado o borrado) se quita de la lista. */
  @Test
  void cada_excepcion_es_un_endpoint_que_existe() {
    Set<String> endpoints =
        CLASES.stream()
            .flatMap(clase -> clase.getMethods().stream())
            .filter(ENDPOINTS)
            .map(EndpointsConPermisosTest::nombre)
            .collect(Collectors.toSet());

    assertThat(endpoints).containsAll(SIN_ROL_A_PROPOSITO);
  }

  private static boolean protegido(JavaMethod endpoint) {
    // Llamadas directas y referencias a método (servicio::metodo); las de dentro de una lambda
    // ArchUnit ya las atribuye al endpoint.
    Stream<JavaMethod> llamados =
        Stream.concat(
            endpoint.getMethodCallsFromSelf().stream()
                .flatMap(llamada -> llamada.getTarget().resolveMember().stream()),
            endpoint.getMethodReferencesFromSelf().stream()
                .flatMap(referencia -> referencia.getTarget().resolveMember().stream()));
    return tienePreAuthorize(endpoint)
        || llamados.anyMatch(EndpointsConPermisosTest::tienePreAuthorize);
  }

  private static boolean tienePreAuthorize(JavaMethod metodo) {
    return metodo.isAnnotatedWith(PreAuthorize.class)
        || metodo.getOwner().isAnnotatedWith(PreAuthorize.class);
  }

  private static String nombre(JavaMethod metodo) {
    return metodo.getOwner().getName() + "." + metodo.getName();
  }
}
