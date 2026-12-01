# Plan de implementación: Inventario

**Rama**: `feature/207-spec-inventario` | **Fecha**: 2026-12-01 | **Especificación**: [spec.md](spec.md)

## Resumen

Módulo `com.vetcat.inventario` en el esquema de cada clínica. Las existencias salen de las entradas y los movimientos solo se añaden. FAC llama a una interfaz del módulo para descontar y devolver dentro de su transacción; el módulo no conoce los tickets.

## Contexto técnico

- Java 25, Spring Boot 4.1, Spring Data JPA (unidad `tenant`), `@PreAuthorize`, Flyway.
- Concurrencia: cantidad restante con `CHECK (restante >= 0)` y descuento con `UPDATE ... WHERE restante >= :cantidad` o bloqueo `FOR UPDATE` de las entradas en orden de caducidad.
- Pruebas: JUnit 6 + Testcontainers contra PostgreSQL real, con dos clínicas.

## Verificación de la constitución

| Principio | Cumple | Cómo |
|---|---|---|
| I. Los requerimientos mandan | Sí | INV-001 a INV-010 citados |
| II. Aislamiento entre clínicas | Sí | Tablas en el esquema de la clínica; prueba de dos clínicas |
| III. El backend autoriza | Sí | Rol y plan en el servidor, en cada petición |
| IV. Pruebas primero | Sí | Concurrencia, aislamiento y autorización antes de la lógica |
| V. Contrato antes que código | Sí | OpenAPI en el primer PR |
| VI. Cambios pequeños | Sí | Cinco PR de 400 líneas o menos |
| VII. Nada nuevo sin decidirlo | Sí | Sin librerías nuevas |

## Orden de PR

1. Contrato, tablas y restricciones.
2. Productos controlados y entradas.
3. Ajustes e historial.
4. Alertas de stock bajo y caducidades.
5. Descuento y devolución con el ticket, cuando FAC (#205) esté en `develop`.

## Riesgos

- Dos emisiones simultáneas que superan el stock: la restricción de la base y la prueba de concurrencia lo cubren.
- Acoplarse a FAC: la interfaz y su implementación nula permiten fusionar sin esperar.
