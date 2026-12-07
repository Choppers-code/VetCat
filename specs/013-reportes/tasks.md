# Tareas: Reportes

**Entrada**: [plan.md](plan.md) y [spec.md](spec.md). **Pruebas**: obligatorias y antes que la lógica; JUnit 6 + Testcontainers contra PostgreSQL real, con dos clínicas.

**Formato**: `[ID] [P?] [Historia] Descripción`. `[P]` se puede hacer en paralelo.

## Fase 1: Base y reporte de citas (PR 1)

- [X] T001 Añadir al contrato OpenAPI el path del reporte de citas y el parámetro de rango
- [X] T002 [US1] Prueba de aislamiento: con dos clínicas, cada total contiene solo los datos de la suya
- [X] T003 [US1] Prueba de autorización y de plan: 401, 403 por rol y función no disponible sin `reportes`
- [X] T004 [US1] Prueba: una cita de las 23:30 de la clínica cae en su día aunque en UTC sea el siguiente
- [X] T005 [US1] Validar el rango: invertido, inválido o mayor al máximo da 422
- [X] T006 [US1] Agregar citas por estado y veterinario, con porcentajes y filtro
- [X] T007 [US1] Prueba: ninguna respuesta contiene campos de mascota, propietario ni expediente (SC-003)

## Fase 2: Reporte de ventas (PR 2)

- [X] T008 [US2] Prueba: el total coincide con la suma de tickets pagados de FAC-008 y excluye cancelados
- [X] T009 [US2] Prueba: sin `ventas` este reporte responde función no disponible y el de citas sigue funcionando
- [X] T010 [US2] Agregar ventas por día (depende de #205)

## Fase 3: Reporte de vacunas (PR 3)

- [X] T011 [US3] Prueba: solo conteos por vacuna, sin mascotas ni propietarios
- [X] T012 [US3] Agregar dosis aplicadas por vacuna (depende de #206)

## Fase 4: Reporte de productos (PR 4)

- [X] T013 [US4] Prueba: el stock bajo coincide con INV-007 y sin `inventario` responde función no disponible
- [X] T014 [US4] Agregar productos más vendidos y stock bajo (depende de #205 y #207)

## Fase 5: Rendimiento

- [X] T015 Prueba de un mes con 10 000 citas por debajo de 3 segundos (SC-005)
