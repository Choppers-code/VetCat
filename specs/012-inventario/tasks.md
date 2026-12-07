# Tareas: Inventario

**Entrada**: [plan.md](plan.md) y [spec.md](spec.md). **Pruebas**: obligatorias y antes que la lógica; JUnit 6 + Testcontainers contra PostgreSQL real, con dos clínicas.

**Formato**: `[ID] [P?] [Historia] Descripción`. `[P]` se puede hacer en paralelo.

## Fase 1: Base (PR 1)

- [x] T001 Añadir al contrato OpenAPI los paths de productos, entradas, ajustes, historial y alertas
- [x] T002 Prueba de esquema: la cantidad restante no puede ser negativa y los movimientos no se modifican ni se borran
- [x] T003 Crear la migración de clínica con las tablas, los CHECK y los triggers

## Fase 2: Historia de usuario 1 — Productos y entradas (PR 2)

- [x] T004 [US1] Prueba de aislamiento: ningún producto ni entrada se lee o escribe desde otra clínica
- [x] T005 [US1] Prueba de autorización y de plan: 401, 403 por rol y función no disponible sin `inventario`
- [x] T006 [US1] Marcar un producto como controlado y rechazar servicios
- [x] T007 [US1] Registrar entradas con caducidad obligatoria o ausente según el producto

## Fase 3: Historia de usuario 3 — Ajustes e historial (PR 3)

- [x] T008 [US3] Prueba: el saldo del último movimiento coincide con el stock (SC-003)
- [x] T009 [US3] Ajustar con motivo obligatorio y auditar
- [x] T010 [US3] Historial de movimientos de un producto

## Fase 4: Historia de usuario 4 — Alertas (PR 4)

- [x] T011 [US4] Lista de stock bajo
- [x] T012 [US4] Lista de caducidades y retiro de una entrada caducada con ajuste

## Fase 5: Historia de usuario 2 — Ticket (PR 5)

- [ ] T013 [US2] Prueba de concurrencia: 50 emisiones sobre un stock de 10 dejan 0 y nunca negativo (SC-002)
- [ ] T014 [US2] Prueba: una emisión que falla no deja descuentos parciales (SC-005)
- [ ] T015 [US2] Interfaz de descuento y devolución con su implementación nula
- [ ] T016 [US2] Descontar por caducidad más próxima y devolver a las entradas de origen una sola vez (depende de #205)
- [ ] T017 [US5] Conservar stock y movimientos al apagar la función
