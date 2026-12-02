# Tareas: Configuración y personal de la clínica

**Entrada**: [plan.md](plan.md) y [spec.md](spec.md). **Pruebas**: obligatorias y antes que la lógica; JUnit 6 + Testcontainers contra PostgreSQL real, con dos clínicas.

**Formato**: `[ID] [P?] [Historia] Descripción`. `[P]` se puede hacer en paralelo.

## Fase 1: Personal por HTTP (PR 1)

- [ ] T001 [US1] Añadir al contrato OpenAPI los paths de personal
- [ ] T002 [US1] Prueba de aislamiento y autorización: 401, 403 por rol y 404 entre clínicas
- [ ] T003 [US1] Prueba de concurrencia: dos peticiones que quitan el último administrador dejan uno
- [ ] T004 [US1] Controlador de listar, agregar, cambiar roles, desactivar y reactivar sobre `PersonalClinicaService`

## Fase 2: Datos de la clínica (PR 2)

- [ ] T005 [US2] Prueba: la zona horaria no se puede cambiar desde la clínica
- [ ] T006 [US2] Editar nombre comercial, dirección, teléfono, correo y horario de atención

## Fase 3: Citas afectadas (PR 3)

- [ ] T007 [US3] Prueba: desactivar un consultorio con citas futuras las lista antes de permitirlo
- [ ] T008 [US3] Prueba: cambiar un horario lista las citas que quedan fuera sin cancelarlas
- [ ] T009 [US1] Listar las citas futuras de un veterinario al desactivarlo (AGE-006)
- [ ] T010 [US3] Implementar las tres listas con la fachada de citas (depende de Tony)

## Fase 4: Logo (PR 4, bloqueado)

- [ ] T011 [US2] Decidir el almacenamiento del logo (ADR del arquitecto)
- [ ] T012 [US2] Cargar, reemplazar y quitar el logo con límite de tipo y tamaño
