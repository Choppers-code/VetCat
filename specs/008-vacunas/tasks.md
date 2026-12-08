# Tareas: Vacunas

**Entrada**: [plan.md](plan.md) y [spec.md](spec.md). **Pruebas**: JUnit 6 + Testcontainers, dos clínicas.

Primero aislamiento, autorización y cálculo (prioridad 5 del proyecto); después la lógica.

## Base y contrato (PR 1)

- [X] T001 Paths/esquemas OpenAPI; sobre uniforme.
- [X] T002 Prueba: dos clínicas sin lecturas ni escrituras cruzadas.
- [X] T003 Autorización: 401 sin JWT, 403 rol incorrecto; `super_admin` sin acceso clínico.
- [X] T004 Persistencia en unidad `tenant` y migración por clínica al implementar.
## Catálogo (PR 2)

- [X] T005 [US1/US4] Probar nombre, especie, intervalo positivo, compatibilidad, permisos y existencia condicional.
- [X] T006 [US1] Probar desactivación/no borrado e invariancia de dosis al editar intervalo.
## Aplicaciones (PR 3)

- [X] T007 [US2] Prueba de cálculo fecha + N días, año bisiesto y cambio de año.
- [X] T008 [US2] Prueba de ajuste, original conservado y límites de fecha.
- [X] T009 [US2] Probar mascota/vacuna activa, fecha futura y tenant.
- [X] T010 [US2] Aplicar/corregir con versión y autor/fecha; obsoleta da 409; más reciente determina dosis vigente.
## Cartilla, alertas e integraciones

- [X] T011 [US3] Prueba de roles/tenant y auditoría de cada lectura.
- [X] T012 [US3] Cartilla inversa/agrupada; alertas de dosis vigente y 30 días configurables.
- [ ] T013 Probar notificaciones sin datos clínicos.
- [X] T014 [P] [US2] Confirmar con FAC el cargo VAC-006 cuando no hay consulta.
- [X] T015 Integrar cargo FAC/INV y carnet POR con propiedad por petición; no cobra VAC.
- [X] T016 Verificar matriz, aceptación y compatibilidad de contratos publicados.
**Orden**: T001-T004 antes de historias; T005-T006 antes de aplicaciones; T007-T010 antes de cartilla. T014-T015 dependen de FAC/INV/POR, no del núcleo. UI y recordatorios quedan fuera.
