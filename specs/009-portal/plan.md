# Plan de implementación: Portal del cliente

**Rama**: `feature/208-spec-portal` | **Fecha**: 2026-12-01 | **Especificación**: [spec.md](spec.md)

## Resumen

Módulo `com.vetcat.portal` con endpoints propios para el `cliente`, bajo `/api/v1/portal/...`. No reimplementa reglas de otros módulos: llama a las fachadas de propietarios, mascotas, citas, vacunas y expediente. La vinculación vive en el catálogo (`catalogo.usuario_clinica` y una tabla de códigos); el resto lee del esquema de la clínica activa.

## Contexto técnico

- Java 25, Spring Boot 4.1, `@PreAuthorize("hasRole('cliente')")` más la verificación de la función `portal_cliente` por petición (`VerificadorDePlan`).
- La propiedad se resuelve con una consulta que une la mascota con el propietario vinculado a la cuenta del token, no con una comprobación aparte tras leer.
- Pruebas: JUnit 6 + Testcontainers contra PostgreSQL real, con dos clínicas y dos propietarios por clínica.

## Verificación de la constitución

| Principio | Cumple | Cómo |
|---|---|---|
| I. Los requerimientos mandan | Sí | POR-001 a POR-005 y las filas de IDA, AGE y EXP citadas |
| II. Aislamiento entre clínicas | Sí | Clínica del token; prueba de dos clínicas por endpoint |
| III. El backend autoriza | Sí | Rol y plan en el servidor; propiedad en cada consulta |
| IV. Pruebas primero | Sí | Aislamiento, autorización y propiedad antes de la lógica |
| V. Contrato antes que código | Sí | OpenAPI en el primer PR |
| VI. Cambios pequeños | Sí | Cinco PR de 400 líneas o menos |
| VII. Nada nuevo sin decidirlo | Sí | Sin librerías nuevas; el correo espera a NOT |

## Orden de PR

1. Contrato y tablas de vinculación y códigos.
2. Generar y canjear el código (#155 e IDA-008).
3. Mascotas y citas del cliente.
4. Carnet y resumen de consultas, cuando existan VAC y EXP.
5. Invitación por correo, cuando exista NOT.

## Riesgos

- Mezclar datos al cambiar de clínica: el token por clínica lo impide y hay una prueba.
- Filtrar campos clínicos: la proyección es un tipo propio y la prueba revisa los campos de la respuesta.
