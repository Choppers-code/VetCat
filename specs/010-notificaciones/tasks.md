# Tareas: Notificaciones

**Entrada**: [plan.md](plan.md) y [spec.md](spec.md).  
**Pruebas**: primero aislamiento, autorización, privacidad y fallo de push; JUnit 6 + Testcontainers 2.  
**Formato**: `[ID] [P?] [Historia] Descripción`. `[P]` indica trabajo independiente.

## Fase 1: Base y bandeja (NOT-001 a NOT-006)

- [ ] NOT-001 Definir el contrato de notificaciones del módulo en su PR de implementación, sin romper clientes existentes.
- [ ] NOT-002 [US1] Prueba de aislamiento: dos clínicas y dos usuarios solo leen y modifican su propia bandeja.
- [ ] NOT-003 [US1] Prueba de autorización: 401 sin JWT, 403 por rol y clínica activa tomada del token.
- [ ] NOT-004 [US1] Crear persistencia tenant de avisos, estado de lectura, referencia interna e índices necesarios.
- [ ] NOT-005 [US1] Implementar listado reciente, contador, marcar leído y marcar todos como leídos.
- [ ] NOT-006 [US1] Aplicar retención de 90 días al listado y limpieza por tenant.

## Fase 2: Avisos de dominio (NOT-007 a NOT-009)

- [ ] NOT-007 [US1] Prueba de unicidad para avisos de cambios, solicitudes y cancelaciones por bloqueo (NOT-001 a NOT-004).
- [ ] NOT-008 [US1] Crear avisos de dominio con texto general y referencia interna; verificar autorización al abrir destino.
- [ ] NOT-009 [US1] Integrar contador y bandeja para `cliente` y `veterinario` en la app Android.

## Fase 3: Push y dispositivos (NOT-010 a NOT-014)

- [ ] NOT-010 [US2] Prueba del adaptador: texto y payload push no incluyen datos clínicos ni identificadores legibles.
- [ ] NOT-011 [US2] Prueba con proveedor fallido: el aviso ya persistido permanece consultable en la bandeja.
- [ ] NOT-012 [US2] Implementar adaptador Firebase sin dependencia directa desde módulos de negocio.
- [ ] NOT-013 [US3] Registrar/actualizar token del dispositivo con permiso al iniciar sesión y retirarlo al cerrar sesión.
- [ ] NOT-014 [US3] Probar varios dispositivos, cierre de sesión de uno y operación de bandeja sin permiso push.

## Fase 4: Recordatorios y cierre (NOT-015 a NOT-018)

- [ ] NOT-015 [US4] Prueba de job con dos tenants: entrada explícita y ninguna lectura de tenant desde hilo o `ThreadLocal`.
- [ ] NOT-016 [US4] Implementar recordatorio de cita a 24 horas, una vez, solo con función `recordatorios`.
- [ ] NOT-017 [US4] Implementar recordatorio de vacuna a 7 días, una vez, solo con función `recordatorios`.
- [ ] NOT-018 [US4] Probar exclusiones por estado/ventana, deduplicación, función deshabilitada y ejecutar las verificaciones del módulo.

## Dependencias

- NOT-001 a NOT-006 establecen el almacenamiento y contrato de la bandeja; bloquean avisos de dominio y push.
- NOT-007 y NOT-008 dependen de NOT-004; NOT-009 consume las operaciones de NOT-005.
- NOT-010 y NOT-011 fijan pruebas antes de NOT-012; NOT-013 y NOT-014 dependen de la integración de sesión de la app.
- NOT-015 es requisito previo de NOT-016 y NOT-017; NOT-018 cierra ambos jobs.
- Cada PR de implementación respeta el máximo de 400 líneas efectivas. Si un incremento lo supera, se divide en issues/PR separados.
