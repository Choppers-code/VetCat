# Plan de implementación: Facturación y caja

**Rama**: `feature/205-spec-facturacion` | **Fecha**: 2026-12-02 | **Especificación**: [spec.md](spec.md)

**Entrada**: Issue #205 y fase 9.

## Resumen

Implementar el módulo `com.vetcat.facturacion` por clínica: conceptos, tickets internos, pagos en efectivo, cancelación auditada y turnos de caja. Los tickets siguen `BORRADOR` → `EMITIDO` → `PAGADO`; `CANCELADO` conserva folio. La función `ventas` (y `turno_caja` para caja) se comprueba en el servidor en cada petición. Los cambios se limitan a documentos Markdown en esta carpeta; no se modifica código ni `openapi.yaml`.

## Contexto técnico

- **Lenguaje/Versión**: Java 25; consola Flutter Web para `clinica_admin` y `recepcionista`.
- **Dependencias principales**: Spring Boot 4.1, Spring Security 7, JPA/Hibernate 7.1, Flyway; se reutilizan `@PreAuthorize`, `VerificadorDePlan` y el sobre API existente.
- **Almacenamiento**: PostgreSQL 17, unidad `tenant`, migraciones aplicadas al esquema de cada clínica. No hay tablas compartidas entre clínicas.
- **Pruebas**: JUnit 6 y Testcontainers 2 contra PostgreSQL real; pruebas de aislamiento, autorización, plan, estados, cálculo monetario y concurrencia.
- **Plataforma de destino**: API REST `/api/v1` y consola clínica WEB-CLI.
- **Tipo de proyecto**: Backend y consola web.
- **Metas de rendimiento**: No se fija una meta no definida por los requerimientos; las emisiones concurrentes deben serializarse correctamente sin perder folios.
- **Restricciones**: dinero `NUMERIC(12,2)` sin coma flotante; folio consecutivo transaccional por clínica; funciones verificadas en cada petición; efectivo únicamente; roles según `Matriz_roles.md`; documentos internos, no fiscales.
- **Escala/Alcance**: varias clínicas con datos y folios independientes. Inventario, stock y caducidades pertenecen a INV (#207); facturación fiscal queda fuera.

## Verificación de la constitución

| Principio | Cumple | Cómo |
|---|---|---|
| I. Los requerimientos mandan | Sí | FAC-001 a FAC-010, PLA-004 y RNF-DAT-003 citados |
| II. Aislamiento entre clínicas | Sí | Persistencia tenant y pruebas con dos clínicas |
| III. El backend autoriza | Sí | Roles y funciones se verifican en cada petición |
| IV. Pruebas primero | Sí | Aislamiento, permisos, plan, concurrencia y dinero antes de la lógica |
| V. Contrato antes que código | Sí | El futuro cambio de API se limita al contrato del módulo; este trabajo no edita OpenAPI |
| VI. Cambios pequeños | Sí | Este PR solo agrega Markdown dentro de la carpeta y se mantiene bajo 400 líneas |
| VII. Nada nuevo sin decidirlo | Sí | Se usan decisiones, stack y patrones existentes; sin dependencias nuevas |

## Diseño y límites del módulo

| Entidad | Reglas esenciales |
|---|---|
| `concepto` | Tipo servicio/producto; precio no negativo `NUMERIC(12,2)`; con ventas se desactiva, no se borra |
| `ticket` | Estado y folio únicos por clínica; folio nulo hasta emitir; emitido no editable; cancelado conserva folio |
| `linea_ticket` | Captura nombre/concepto, cantidad, precio unitario y subtotal de la venta en `NUMERIC(12,2)` |
| `pago` | Pago total en efectivo, recibido y cambio en `NUMERIC(12,2)`; vínculo a turno si está habilitado |
| `turno_caja` | Apertura, fondo, pagos, cierre, contado, esperado, diferencia y responsables |
| Auditoría | Cancelación con motivo obligatorio, autor y fecha |

La secuencia por clínica se asigna en la misma transacción que emite el ticket, mediante contador transaccional y unicidad de folio; no se usa una secuencia no transaccional. El cambio de estado, folio y efectos asociados se confirman juntos o se revierten juntos. Las reglas de catálogo, ticket y turno se mantienen en el módulo facturación; la integración de stock se hace mediante la frontera de inventario, sin acceder a su repositorio.

### Contrato previsto

Rutas de `/api/v1/facturacion` para conceptos, tickets, emisión, pago, consulta y comprobante; rutas de caja para apertura, cierre, arqueo y consulta. Respuesta con el sobre común. Antes de programar, el dueño del módulo documentará las rutas, roles, errores y estados en el contrato del API en un PR de implementación; este PR no toca `openapi.yaml`.

## Orden de implementación

1. Pruebas transversales de tenant, roles, verificación de `ventas`/`turno_caja` por petición y precisión monetaria.
2. Esquema tenant, restricciones y conceptos; creación y edición de borradores.
3. Emisión transaccional, folio concurrente y pago en efectivo.
4. Consulta y comprobante del ticket.
5. Cancelación con auditoría y frontera de integración con inventario.
6. Apertura, cierre, arqueo y consulta de turnos.

La especificación y el PR de este issue se mantienen en 400 líneas o menos y contienen únicamente Markdown bajo `specs/011-facturacion/`. Si una implementación posterior supera el tope de 400 líneas efectivas, se divide en issues/PRs; no se reduce cobertura de pruebas para caber.

## Seguimiento de complejidad

No hay violaciones de la constitución ni dependencias nuevas. La interfaz entre facturación e inventario queda como integración entre módulos, coordinada con #207; facturación no implementa stock.
