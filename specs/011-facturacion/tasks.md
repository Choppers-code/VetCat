# Tareas: Facturación y caja

**Entrada**: [plan.md](plan.md) y [spec.md](spec.md). **Pruebas**: JUnit 6 + Testcontainers contra PostgreSQL real.

Regla: probar primero aislamiento, autorización, función del plan, concurrencia y precisión monetaria. Cada tarea indica una ruta de implementación; los cambios de código y OpenAPI son trabajo posterior, no parte del PR de especificación.

## Fase 1: Historia de usuario 1 — Conceptos y borradores (Prioridad: P1)

**Objetivo**: preparar tickets con conceptos activos, preservar precios y mantener todo dinero con dos decimales.

**Prueba independiente**: con dos clínicas, la recepción crea un borrador de mostrador; las líneas toman el precio vigente del concepto.

- [ ] FAC-001 [US1] Crear pruebas de aislamiento, 401 sin JWT, 403 por rol y rechazo al faltar `ventas` para cada operación del módulo en `backend/src/test/java/com/vetcat/facturacion/FacturacionPermisosTest.java`.
- [ ] FAC-002 [US1] Crear prueba de esquema que compruebe estados permitidos, folio único por clínica y columnas monetarias `NUMERIC(12,2)` en `backend/src/test/java/com/vetcat/facturacion/FacturacionEsquemaTest.java`.
- [ ] FAC-003 [US1] Añadir `V5__facturacion.sql` con conceptos, tickets, líneas, contador de folio y turnos de caja en `database/migrations/tenant/V5__facturacion.sql`.
- [ ] FAC-004 [US1] Implementar catálogo de conceptos, edición, desactivación y precio histórico en tickets emitidos en `backend/src/main/java/com/vetcat/facturacion/`.
- [ ] FAC-005 [US1] Probar y crear borradores editables o descartables, sin folio, con líneas, subtotales y total en `backend/src/test/java/com/vetcat/facturacion/TicketBorradorTest.java` y `backend/src/main/java/com/vetcat/facturacion/`.
- [ ] FAC-006 [US1] Documentar en `docs/api/v1/openapi.yaml` la creación y consulta de conceptos y borradores.

## Fase 2: Historia de usuario 2 — Emisión, efectivo y comprobante (Prioridad: P1)

**Objetivo**: emitir tickets con folio consecutivo por clínica, aceptar efectivo y consultar/descargar el comprobante.

**Prueba independiente**: lanzar al menos 50 emisiones concurrentes y verificar que las exitosas no tengan duplicados ni huecos y las fallidas no consuman folio.

- [ ] FAC-007 [US2] Escribir prueba de concurrencia y rollback de emisión; comprobar secuencia continua y ausencia de duplicados en `backend/src/test/java/com/vetcat/facturacion/FolioTicketConcurrenciaTest.java`.
- [ ] FAC-008 [US2] Implementar contador transaccional por clínica, unicidad de folio y transición `BORRADOR` a `EMITIDO` sin editar tickets emitidos en `backend/src/main/java/com/vetcat/facturacion/`.
- [ ] FAC-009 [US2] Probar pago total, cambio, importe insuficiente, efectivo únicamente y asociación obligatoria a turno cuando `turno_caja` está habilitado en `backend/src/test/java/com/vetcat/facturacion/PagoEfectivoTest.java`.
- [ ] FAC-010 [US2] Implementar pago en efectivo y transiciones `EMITIDO` a `PAGADO` con importes `NUMERIC(12,2)` en `backend/src/main/java/com/vetcat/facturacion/`.
- [ ] FAC-011 [US2] Implementar filtros de consulta y total del periodo excluyendo cancelados en `backend/src/main/java/com/vetcat/facturacion/`.
- [ ] FAC-012 [US2] Implementar comprobante con datos de clínica, folio, líneas, pago y leyenda de uso interno en `backend/src/main/java/com/vetcat/facturacion/`.
- [ ] FAC-013 [US2] Definir en `docs/api/v1/openapi.yaml` rutas, permisos, transiciones y errores de emisión, pago, consulta y comprobante.
- [ ] FAC-014 [US2] Implementar las pantallas WEB-CLI para catálogo, borrador, cobro y consulta conforme al design system en `frontend/apps/vetcat_admin/lib/features/facturacion/`.

## Fase 3: Historia de usuario 3 — Cancelación auditada (Prioridad: P1)

**Objetivo**: cancelar solo como `clinica_admin`, guardar motivo/auditoría, conservar folio y respetar los turnos cerrados.

**Prueba independiente**: cancelar tickets emitidos y pagados con motivo; verificar 403 para otros roles y rechazo para ticket de turno cerrado.

- [ ] FAC-015 [US3] Probar permisos, motivo obligatorio, auditoría, folio conservado y rechazo de turno cerrado en `backend/src/test/java/com/vetcat/facturacion/CancelacionTicketTest.java`.
- [ ] FAC-016 [US3] Implementar cancelación auditada de ticket y rechazo de cancelación de turno cerrado en `backend/src/main/java/com/vetcat/facturacion/`.
- [ ] FAC-017 [US3] Integrar devolución de existencias dentro de la transacción mediante la frontera de inventario, coordinada con #207, en `backend/src/main/java/com/vetcat/facturacion/`.
- [ ] FAC-018 [US3] Mostrar la acción de cancelar solo a `clinica_admin` y pedir motivo obligatorio en `frontend/apps/vetcat_admin/lib/features/facturacion/`.

## Fase 4: Historia de usuario 4 — Turno y arqueo (Prioridad: P2)

**Objetivo**: registrar apertura, cierre y arqueo; impedir pagos sin turno cuando la función está activa.

**Prueba independiente**: abrir turno, registrar pagos, cerrar con efectivo contado y comprobar esperado, diferencia, autores y que no puede reabrirse.

- [ ] FAC-019 [US4] Probar que solo hay un turno abierto por recepcionista y que toda petición de caja rechaza si falta `ventas` o `turno_caja` en `backend/src/test/java/com/vetcat/facturacion/TurnoCajaPermisosTest.java`.
- [ ] FAC-020 [US4] Probar en `backend/src/test/java/com/vetcat/facturacion/TurnoCajaEsquemaTest.java` restricciones de apertura, cierre, arqueo e importes `NUMERIC(12,2)` de `database/migrations/tenant/V5__facturacion.sql`.
- [ ] FAC-021 [US4] Implementar apertura, asociación de pagos, cierre irreversible y cálculo fondo más pagos, contado y diferencia en `backend/src/main/java/com/vetcat/facturacion/`.
- [ ] FAC-022 [US4] Implementar consulta de turnos para `clinica_admin` sin permiso para abrir/cerrar y pantallas de caja WEB-CLI en `backend/src/main/java/com/vetcat/facturacion/` y `frontend/apps/vetcat_admin/lib/features/facturacion/`.
- [ ] FAC-023 [US4] Añadir a `docs/api/v1/openapi.yaml` el contrato de apertura, cierre, arqueo y consulta de turnos.

## Dependencias y orden de ejecución

- **US1**: base funcional independiente, después de que tenant, roles y verificador de plan estén disponibles.
- **US2**: depende de US1 para emitir y cobrar borradores; la prueba concurrente se escribe antes de implementar el contador.
- **US3**: depende de la emisión; la devolución de stock usa la frontera de INV (#207).
- **US4**: depende de pagos de US2; cuando se habilita `turno_caja`, bloquea pagos sin turno abierto.
- Todas las peticiones de cada historia deben verificar la función de plan en el servidor y los permisos de la matriz de roles.

## Paralelismo y entrega

- En US1 se pueden escribir en paralelo la prueba de permisos y la prueba de esquema.
- En US2, la prueba concurrente precede a la implementación; contrato y pantallas comienzan una vez estables los estados y rutas.
- En US3, las pruebas de permisos pueden avanzar en paralelo con la integración de inventario, sin editar el repositorio de INV.
- MVP sugerido: US1 y US2; US3 y US4 son necesarias para completar el alcance FAC.
- Todos los PR de implementación respetan el tope de 400 líneas efectivas; dividir el trabajo antes de excederlo.
