# Plan de implementación: Reportes

**Rama**: `feature/209-spec-reportes` | **Fecha**: 2026-12-01 | **Especificación**: [spec.md](spec.md)

## Resumen

Módulo `com.vetcat.reportes` de solo lectura sobre el esquema de la clínica activa. Cada reporte es una consulta agregada que se calcula al pedirla; no hay tablas propias ni migraciones. Los datos se leen por consultas de agregación del módulo dueño, expuestas como interfaces de solo lectura.

## Contexto técnico

- Java 25, Spring Boot 4.1, `@PreAuthorize("hasRole('clinica_admin')")` y verificación de plan por petición con `VerificadorDePlan`.
- Agregaciones en JPQL o SQL nativo con `GROUP BY` sobre columnas con índice (`inicio`, `estado`, `veterinario_id`); el rango se convierte a la zona de la clínica antes de consultar.
- Pruebas: JUnit 6 + Testcontainers contra PostgreSQL real, con dos clínicas.

## Verificación de la constitución

| Principio | Cumple | Cómo |
|---|---|---|
| I. Los requerimientos mandan | Sí | REP-001 a REP-004 citados; lo no escrito va como supuesto |
| II. Aislamiento entre clínicas | Sí | Esquema de la clínica del token; prueba de dos clínicas |
| III. El backend autoriza | Sí | Rol y plan en el servidor en cada petición |
| IV. Pruebas primero | Sí | Aislamiento, autorización y exactitud de totales antes de la lógica |
| V. Contrato antes que código | Sí | OpenAPI en el primer PR |
| VI. Cambios pequeños | Sí | Un PR por reporte |
| VII. Nada nuevo sin decidirlo | Sí | Sin librerías ni tablas nuevas |

## Orden de PR

1. Contrato, rango de fechas y reporte de citas (no depende de nadie).
2. Reporte de ventas, cuando FAC (#205) esté en `develop`.
3. Reporte de vacunas, cuando VAC (#206) esté en `develop`.
4. Reporte de productos, cuando existan FAC e INV.

## Riesgos

- Totales que no cuadran con la caja: la prueba compara contra la consulta de tickets de FAC-008.
- Consultas lentas con muchos datos: índices en las columnas del filtro y prueba con 10 000 citas.
