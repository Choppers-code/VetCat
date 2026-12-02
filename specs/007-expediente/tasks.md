# Tareas: Expediente clínico

**Entrada**: [plan.md](plan.md) y [spec.md](spec.md). **Pruebas**: obligatorias y antes que la lógica; JUnit 6 + Testcontainers contra PostgreSQL real, con dos clínicas.

**Formato**: `[ID] [P?] [Historia] Descripción`. `[P]` se puede hacer en paralelo.

## Fase 1: Base (PR 1)

- [ ] T001 Añadir al contrato OpenAPI los paths de consultas, historial, versiones y receta, con sus `Request` y `Response`
- [ ] T002 Prueba de esquema: no se puede modificar ni borrar una versión, sus hijas ni la auditoría (SC-003)
- [ ] T003 Prueba de esquema: una cita admite una sola consulta; peso y temperatura positivos
- [ ] T004 Crear la migración de clínica con las tablas, los CHECK, los únicos y los triggers

## Fase 2: Historia de usuario 1 — Abrir y guardar (PR 2)

- [ ] T005 [US1] Prueba de aislamiento: no se abre ni se guarda sobre una mascota, cita o consulta de otra clínica
- [ ] T006 [US1] Prueba de autorización: 401 sin token; 403 para `clinica_admin`, `recepcionista`, `cliente` y `super_admin`
- [ ] T007 [US1] Prueba de integridad: dos altas simultáneas sobre la misma cita crean una sola consulta
- [ ] T008 [P] [US1] Entidades, repositorios y DTO del paquete `expediente`
- [ ] T009 [US1] Abrir sin cita sobre una mascota activa
- [ ] T010 [US1] Guardar como versión nueva con `versionBase`
- [ ] T011 [US1] Abrir desde una cita propia, confirmándola si está `PENDIENTE` (depende de #188)

## Fase 3: Historia de usuario 2 — Leer con auditoría (PR 3)

- [ ] T012 [US2] Prueba de aislamiento del historial y de la consulta
- [ ] T013 [US2] Prueba de autorización: leen `veterinario` y `clinica_admin`; 403 los demás
- [ ] T014 [US2] Prueba: cada lectura deja un registro; si la auditoría falla, no se entregan datos (SC-004)
- [ ] T015 [US2] Escribir la auditoría en la transacción de lectura
- [ ] T016 [US2] `GET /consultas/{id}` y el historial paginado en orden inverso

## Fase 4: Historia de usuario 4 — Versiones (PR 4)

- [ ] T017 [US4] Prueba de concurrencia: de dos correcciones sobre la misma versión, una gana y otra recibe 409 (SC-005)
- [ ] T018 [US4] Prueba: corregir conserva las versiones anteriores con su autor y fecha
- [ ] T019 [US4] Lista de versiones con los campos cambiados y lectura de una versión, auditadas
- [ ] T020 [US4] Permitir la corrección de una consulta cerrada

## Fase 5: Historia de usuario 3 — Cierre (PR 5, depende de #188)

- [ ] T021 [US3] Prueba: sin diagnóstico o tratamiento no se cierra
- [ ] T022 [US3] Prueba: cerrar marca la cita `ATENDIDA` en la misma transacción; si falla, nada cambia
- [ ] T023 [US3] Prueba: el peso de la ficha solo cambia desde la consulta más reciente con peso
- [ ] T024 [US3] `POST /consultas/{id}/cerrar` con las fachadas de mascotas y citas

## Fase 6: Historia de usuario 5 — Receta (PR 6, bloqueada)

**Depende de**: librería de PDF y datos de la clínica.

- [ ] T025 [US5] Prueba de aislamiento y autorización de la descarga
- [ ] T026 [US5] Prueba: consulta abierta 409; sin medicamentos 422; usa la última versión
- [ ] T027 [US5] Generar el PDF al momento con la leyenda de que no tiene validez legal

## Fase final

- [ ] T028 Comprobar que el contrato publicado coincide con la API
- [ ] T029 Ejecutar `/speckit-analyze` sobre los tres documentos antes de programar

## Dependencias y orden

- PR 1 antes que todo. PR 2 antes que PR 3; PR 4 y PR 5 dependen de PR 2 y PR 3.
- **Fuera de este issue**: lectura por el `cliente` (portal, #208), consulta de la auditoría, vacunas y las pantallas Flutter.
