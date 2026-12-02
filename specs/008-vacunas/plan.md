# Plan de implementación: Vacunas

**Rama**: `feature/206-spec-vacunas` | **Fecha**: 2026-12-01 | **Especificación**: [spec.md](spec.md)

## Resumen y contexto

Catálogo y aplicaciones en esquema `tenant`, ligados a mascota y vacuna compatible. No se modifica ni duplica EXP. OpenAPI define `Especie`/`MascotaResponse`, sin rutas EXP/VAC; este PR agrega VAC.

- Persistencia `tenant`, Java 25/Spring Boot 4.1, `@PreAuthorize`, Flyway por clínica; JUnit 6/Testcontainers con dos clínicas. Aislamiento, roles y cálculo (prioridad 5) antes de la lógica.
- Aplicación no requiere consulta; FAC-002 maneja cargo y FAC/INV el stock condicional.

## Verificación de la constitución

| Principio | Cumple | Cómo |
|---|---|---|
| I. Requerimientos | Sí | VAC-001 a VAC-008; VAC-006 acotado |
| II. Aislamiento | Sí | `tenant`; tenant solo del JWT |
| III. Autorización | Sí | Matriz; cliente solo por portal |
| IV. Pruebas | Sí | Aislamiento, roles y cálculo primero |
| V. Contrato | Sí | OpenAPI precede al código |
| VI. Cambios pequeños | Sí | PRs separados, ≤400 líneas |
| VII. Decisiones | Sí | Reutiliza `Especie`, EXP-006, FAC-002 y matriz |

## Modelo y contrato

En `tenant`: catálogo (nombre, especie, intervalo, activo, concepto opcional), aplicaciones versionadas ligadas a mascota/vacuna y cartilla/alertas derivadas. La fecha calculada suma días; intervalo editado no altera dosis guardadas. Sin catálogo global ni semillas.

OpenAPI `/api/v1`: catálogo `GET/POST`, actualización `PUT`; aplicaciones `POST /vacunas/aplicaciones` y corrección `PUT /vacunas/aplicaciones/{id}`; cartilla y alertas `GET`. Roles según la matriz; cliente solo POR-003. Sobre uniforme; 401/403/404/422.
## Dependencias

PRO (#115): mascota/especie; EXP (#204/#292): versionado; FAC (#205)/INV (#207): cargo/stock condicional; POR (#208/#293): proyección del cliente. No bloquean el núcleo VAC. NOT/notificaciones quedan fuera y sin datos clínicos.
## Plan de PR

| PR | Alcance |
|---|---|
| 1 | OpenAPI, modelo tenant y pruebas de aislamiento/autorización |
| 2 | Catálogo y compatibilidad |
| 3 | Aplicación, cálculo, ajuste y versiones |
| 4 | Cartilla, auditoría y alertas |
| 5 | FAC/INV condicionales; POR por su dueño |

## Seguimiento de complejidad

| Decisión | Motivo / alternativa descartada |
|---|---|
| Catálogo por clínica | Evita mezclar datos; no global |
| Aplicación separada de `consulta` | Permite dosis fuera de consulta; evita duplicar EXP |
| Cargo por FAC-002 | VAC no cobra ni descuenta stock |
