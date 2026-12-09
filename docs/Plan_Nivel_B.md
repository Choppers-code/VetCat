# Plan del Nivel B — 100% funcional de clínica

**Actualizado:** 2026-12-09
**Objetivo:** que una clínica opere desde la consola y la app, sin SQL manual ni semillas. PostgreSQL sigue por debajo; lo que se elimina es tener que abrir psql, ejecutar INSERT/UPDATE o editar scripts para operar.

## Estado

### Cerrado y en develop

- **#587** consola de pacientes: propietarios y mascotas (#599, #613).
- **#588** consola de pacientes: baja y reactivación (#610).
- **#589** consola de pacientes: invitación al portal (#611) e historial clínico y carnet (#616).
- **#590** consola de vacunas: catálogo y alertas (#601).
- **#591** consola de agenda: día/semana (#606) y crear/reprogramar (#607).
- **#592** consola de agenda: cancelar y disponibilidad (#609).
- **#541** backend «sin notificar» (#604); **#549** abrir la cita exacta (#612); **#550** cargar más avisos (#605); **#598** CI de migraciones (#603).
- **#585/#586** consola de plataforma (#595/#597); **#593** receta PDF (#596); **#570** editar mascota (#594); **#584** paginación backend.
- **#548/#558/#560/#571/#569/#573/#567** ya estaban en develop.
- Entrega local: APK, Docker y demo documentados en `entrega/`.

### Excepción de tamaño registrada

- **#607** tiene 1.458 líneas de diff; ~742 son código de producción y el resto pruebas/helpers (≈104 líneas movidas). Se acepta la excepción para cerrar el Nivel B: código auditado sin bloqueantes, 199 pruebas y guía de revisión. Queda registrada aquí.

### Seguimiento (no bloquea el Nivel B)

- **#614** backend: el catálogo de vacunas solo lista activas y la alerta no lleva `propietarioId` para abrir la ficha.
- **#618** consola: acceso del veterinario al expediente, versiones anteriores de una consulta y nombre del veterinario en historial/carnet.
- **#619** agenda: pruebas de 403/404/422 en cancelar y disponibilidad.
- **#615** filtro por defecto del veterinario: cubierto por #617.

### Fuera del Nivel B

- **#503/#504/#446**: push, dispositivos y recordatorios. Firebase es externo; quedan pausados. La bandeja in-app sí funciona.
- **#12**: Play Store, monitoreo, límites de tasa, versión mínima y respaldos en nube.

## Reparto

- **Nacho (frontend):** consola y portal; seguimiento #614/#618/#619.
- **Anton / siguiente sesión:** backend y entrega; #614.
- **Carlos y Raúl:** revisión y merge gate.
- **Tony:** apoyo en notificaciones si se retoma el Nivel C.

## Archivos que no se tocan sin coordinar con Nacho

- frontend/apps/vetcat_admin/lib/features/plataforma/ y lib/datos/plataforma
- frontend/apps/vetcat_admin/lib/features/clinica/ (propietarios, mascotas, vacunas, agenda) y lib/datos/ con test/apoyo.dart
- frontend/apps/vetcat_app/lib/features/cliente/

## Validación al cerrar el Nivel B

1. `docker compose up -d` y `scripts/sembrar-demo.ps1`: 15 OK, 0 fallas, 168 franjas.
2. Backend: suite completa, aislamiento entre clínicas y roles (CI).
3. Consola: `flutter analyze`, `flutter test` y `flutter build web --release` con `KEYCLOAK_EMISOR`, `API_BASE_URL` y `CONSOLA_ORIGEN` (CI y local). Sin esos defines compila pero no inicia sesión (#631).
4. App: `flutter analyze`, `flutter test` y APK debug con `API_BASE_URL`/`KEYCLOAK_EMISOR` (build local).
5. Recorrido manual sin SQL: super_admin crea clínica; clinica_admin configura, da personal, registra propietario/mascota, catálogo de vacunas, agenda, caja e inventario; cliente entra al portal.
6. Ningún paso requiere SQL manual.

## Fuera del Nivel B

#503 push/dispositivos, #504 recordatorios, #446 integración de vacunas con avisos y #12 publicación. Requieren Firebase, cuentas e infraestructura externas.
