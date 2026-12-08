# Plan del Nivel B — 100% funcional de clínica

**Actualizado:** 2026-12-08 16:40
**Objetivo:** que una clínica opere desde la consola y la app, sin SQL manual ni semillas. PostgreSQL sigue por debajo; lo que se elimina es tener que abrir psql, ejecutar INSERT/UPDATE o editar scripts para operar.

## Estado

### Cerrado y en develop

- **#585** alta de clínica y administrador en la consola de plataforma (#595).
- **#586** detalle, edición, suspender/reactivar/baja de clínica (#597).
- **#593** receta PDF del cliente (#596).
- **#570** editar mascota desde la ficha (#594).
- **#584** paginación backend de la bandeja (#550 backend).
- **#548** veterinarios y disponibilidad del portal; **#558** pedir cita; **#560** hora del portal; **#571** comprobante PDF; **#569** fecha ISO; **#573** migraciones; **#567** semilla de horarios.
- Consola: configuración, personal, caja/tickets, inventario, reportes y cargos pendientes.
- App: agenda, expediente, vacunas, portal, alertas y bandeja.
- Entrega local: APK, Docker y demo documentados en C:/VetCat/entrega.

### En revisión

- **#541** backend: marcar «sin notificar» las citas afectadas sin cuenta vinculada. PR #604.
- **#550** app: «Cargar más» en la bandeja con hayMas/antesDe. PR #605.

### Pendiente

- **#587** consola de pacientes: búsqueda, alta y edición.
- **#588** consola de pacientes: baja y reactivación.
- **#589** consola de pacientes: invitación, historial y carnet.
- **#590** consola de vacunas: catálogo y alertas.
- **#591** consola de agenda: día/semana, crear y reprogramar.
- **#592** consola de agenda: cancelar y disponibilidad.
- **#549** app: abrir la cita exacta desde un aviso (backend ya en #582).
- **#503/#504/#446**: Nivel C, push y recordatorios; requieren Firebase.
- **#12**: Play Store, monitoreo, límites de tasa, versión mínima, respaldos en nube y runbook.

## Reparto

- **Nacho (frontend):** #587 → #588 → #589 → #590 → #591 → #592, en ese orden. No tocar backend ni notificaciones.
- **Raúl:** #549 app y #550 app (PR #605); revisar #541.
- **Anton / siguiente sesión:** #541 (PR #604); después #503/#504/#446 y #12.
- **Carlos:** apoyo en #12 (infraestructura, Play Store, monitoreo).
- **Tony:** apoyo en #503/#504 si se retoma notificaciones.

## Archivos que no se tocan sin coordinar con Nacho

- frontend/apps/vetcat_admin/lib/features/plataforma/ y lib/datos/plataforma
- frontend/apps/vetcat_admin/lib/features/clinica/ (propietarios, mascotas, vacunas, agenda) y lib/datos/ con test/apoyo.dart
- frontend/apps/vetcat_app/lib/features/cliente/

## Paquetes

### 1. Consola de plataforma (cerrado)

Alta de clínica con plan, zona horaria y administrador; detalle, edición, suspender, reactivar y baja. Backend: /plataforma/clinicas. Ya fusionado.

### 2. Consola de pacientes (#587–#589)

- #587: búsqueda, alta y edición de propietarios y mascotas; roles clinica_admin y recepcionista.
- #588: baja/reactivación con aviso de citas futuras; solo clinica_admin.
- #589: invitar al portal (202/409/422/503), historial y carnet según rol.

### 3. Consola de vacunas (#590)

Catálogo por especie, activar/desactivar y alertas de vencidas/próximas; tocar una alerta abre la ficha.

### 4. Consola de agenda (#591–#592)

Vista día/semana, crear/reprogramar con disponibilidad y reglas de solape; cancelar con motivo y consultar disponibilidad. Roles admin, recepción y veterinario según matriz.

### 5. App y avisos (#541, #549, #550)

- #541: backend «sin notificar» (PR #604).
- #550: app «cargar más» (PR #605).
- #549: app, abrir la cita exacta desde un aviso.

## Validación al cerrar el Nivel B

1. docker compose up -d; migraciones y sembrar-demo.ps1 en verde.
2. Backend: suite completa, aislamiento y roles.
3. Consola: flutter analyze/test y build web --release.
4. App: flutter analyze/test y APK debug con API_BASE_URL/KEYCLOAK_EMISOR.
5. Recorrido manual: super_admin crea clínica; clinica_admin configura, da personal, registra propietario/mascota, catálogo de vacunas, agenda, caja e inventario; cliente entra al portal.
6. Ningún paso requiere SQL manual.

## Fuera del Nivel B

#503 push/dispositivos, #504 recordatorios, #446 integración de vacunas con avisos y #12 publicación. Requieren Firebase, cuentas e infraestructura.
