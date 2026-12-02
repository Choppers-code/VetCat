# Plan de implementación: Configuración y personal de la clínica

**Rama**: `feature/211-spec-configuracion` | **Fecha**: 2026-12-01 | **Especificación**: [spec.md](spec.md)

## Resumen

Spec retroactiva. El módulo `com.vetcat.configuracion` ya tiene `PersonalClinicaService` (personal en el catálogo, con bloqueo de la fila de la clínica); los consultorios y horarios viven en `com.vetcat.citas`. Lo que falta es exponer el personal por HTTP, editar los datos de la clínica, cargar el logo y completar las listas de citas afectadas.

## Contexto técnico

- Java 25, Spring Boot 4.1, unidad de persistencia `catalogo` para personal y clínica, unidad `tenant` para consultorios y horarios.
- `@PreAuthorize("hasRole('clinica_admin')")` en todo el módulo; roles validados contra la matriz en el servicio.
- Pruebas: JUnit 6 + Testcontainers contra PostgreSQL real, con dos clínicas.

## Verificación de la constitución

| Principio | Cumple | Cómo |
|---|---|---|
| I. Los requerimientos mandan | Sí | CON-001 a CON-010 citados con su estado |
| II. Aislamiento entre clínicas | Sí | Clínica del token; prueba de dos clínicas por endpoint |
| III. El backend autoriza | Sí | Rol y matriz en el servidor |
| IV. Pruebas primero | Sí | Aislamiento y autorización antes de cada controlador |
| V. Contrato antes que código | Sí | OpenAPI en el primer PR de cada rebanada |
| VI. Cambios pequeños | Sí | Un PR por fila pendiente |
| VII. Nada nuevo sin decidirlo | Pendiente | El logo necesita decisión de almacenamiento del arquitecto |

## Orden de PR

1. Controlador de personal sobre el servicio existente (CON-002 a CON-004).
2. Datos generales de la clínica (CON-001).
3. Listas de citas afectadas al desactivar personal o consultorio y al cambiar un horario (CON-004 a CON-006), con la fachada de citas.
4. Logo (CON-010), cuando haya decisión de almacenamiento.

## Riesgos

- Dos administradores que se quitan el rol a la vez: el bloqueo de la fila de la clínica ya los serializa; se añade prueba de concurrencia.
- Citas afectadas sin fachada de citas: se pide a Tony la interfaz antes del PR 3.
