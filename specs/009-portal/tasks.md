# Tareas: Portal del cliente

**Entrada**: [plan.md](plan.md) y [spec.md](spec.md). **Pruebas**: obligatorias y antes que la lógica; JUnit 6 + Testcontainers contra PostgreSQL real, con dos clínicas.

**Formato**: `[ID] [P?] [Historia] Descripción`. `[P]` se puede hacer en paralelo.

## Fase 1: Base (PR 1)

- [ ] T001 Añadir al contrato OpenAPI los paths de vinculación, mascotas, citas, carnet y resumen
- [ ] T002 Prueba de esquema: un propietario admite una sola cuenta; el código es único y de un solo uso
- [ ] T003 Crear la migración con la tabla de códigos y la vinculación

## Fase 2: Historia de usuario 1 — Vincular (PR 2)

- [ ] T004 [US1] Prueba de plan: sin `portal_cliente`, generar y canjear responde función no disponible
- [ ] T005 [US1] Prueba: vencido, usado e inexistente dan el mismo mensaje
- [ ] T006 [US1] Prueba de concurrencia: dos canjes del mismo código vinculan una sola cuenta
- [ ] T007 [US1] Generar el código desde la ficha (`clinica_admin` y `recepcionista`)
- [ ] T008 [US1] Canjear el código desde la cuenta del cliente

## Fase 3: Historia de usuario 2 — Mascotas y citas (PR 3)

- [ ] T009 [US2] Prueba de aislamiento: dos propietarios por clínica, cada cuenta ve solo lo suyo
- [ ] T010 [US2] Prueba de autorización: 401 sin token y 403 para los otros cuatro roles
- [ ] T011 [US2] Listar mascotas y citas del cliente
- [ ] T012 [US2] Solicitar la cancelación llamando a la fachada de citas (depende de #188)

## Fase 4: Historia de usuario 3 — Carnet y consultas (PR 4)

- [ ] T013 [US3] Prueba: la respuesta del resumen no contiene anamnesis, exploración, notas ni versiones (SC-004)
- [ ] T014 [US3] Prueba: cada lectura deja su registro de auditoría
- [ ] T015 [US3] Resumen de consultas cerradas y descarga de la receta (depende de #204)
- [ ] T016 [US3] Carnet de vacunación (depende de #206)

## Fase 5: Historia de usuario 4 — Cambiar de clínica (PR 4 o 5)

- [ ] T017 [US4] Prueba: un token de la clínica A no ve ninguna mascota de la B
- [ ] T018 [US4] Prueba: quitar `portal_cliente` a una clínica no afecta a la otra

## Fase 6: Invitación por correo (PR 5)

- [ ] T019 Enviar la invitación con caducidad de 2 días y reenvío (depende de #210)
