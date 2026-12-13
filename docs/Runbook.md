# Runbook

Qué hacer cuando algo se cae. Cubre los cinco incidentes mínimos de [`Despliegue_y_operacion.md`](Despliegue_y_operacion.md) §9: base de datos caída, Keycloak caído, restaurar una clínica, migración fallida y certificado vencido.

Cada caso sigue el mismo orden: **síntoma → confirmar → arreglar → comprobar → después**. Los comandos son de PowerShell, desde la raíz del repo y con el compose local. En la nube cambia *dónde* se corre, no *qué* se revisa: todavía no hay proveedor decidido (§5).

```powershell
$c = "infrastructure\docker\compose.yaml"; $e = "infrastructure\docker\.env"
```

## Reglas de siempre

- **Primero confirmar, después tocar.** Un 500 en la app puede ser la base, Keycloak, la red o un bug; cada uno se arregla distinto.
- **Nada de SQL de escritura a mano en producción** fuera de lo que dice este runbook. Leer está bien; escribir pasa por un script o una migración.
- **Soporte no ve datos clínicos**, ni durante un incidente (`Decisiones_tecnicas.md` §4). Para diagnosticar basta con estados, conteos y logs.
- **Un responsable por incidente**, que avisa en el canal del equipo al empezar y al cerrar. Al cerrar deja tres líneas en el issue del incidente: qué pasó, qué se hizo y qué falta.

## Dónde mirar primero

| Pieza | Cómo saber si está bien |
|---|---|
| Todo el stack | `docker compose -f $c --env-file $e ps -a`: `postgres`, `keycloak` y `mailpit` en *healthy* |
| API | `curl.exe http://localhost:8090/actuator/health/readiness` → `{"status":"UP"}`. `liveness` solo dice si el proceso responde; `readiness` además comprueba la base (#661) |
| Keycloak | `curl.exe http://localhost:9002/health/ready` (puerto de administración; en el contenedor es el 9000) |
| Migraciones | `catalogo.migracion_tenant`: cada esquema de clínica con `estado` `aplicada`, `pendiente` o `fallida` |
| Logs | `docker compose -f $c --env-file $e logs --tail 100 <servicio>`; la API escribe en su propia terminal o en los logs del contenedor |

## 1. Base de datos caída

**Síntoma.** La API responde 500 o 503 en todo, el login también falla (Keycloak guarda sus datos en la misma instancia de PostgreSQL) y `readiness` dice `DOWN`.

**Confirmar.**
```powershell
docker compose -f $c --env-file $e ps postgres
docker compose -f $c --env-file $e logs --tail 50 postgres
docker compose -f $c --env-file $e exec postgres pg_isready -U postgres
```
Busca en el log `No space left on device`, `too many connections` o que el contenedor se reinicia en bucle.

**Arreglar.**
- **Contenedor detenido:** `docker compose -f $c --env-file $e up -d postgres`, y luego `up -d` para que arranque lo que depende de él.
- **Disco lleno:** libera espacio (`docker system df`, respaldos viejos fuera del equipo) y reinicia. **Nunca** borres el volumen `pgdata`: es la base.
- **Demasiadas conexiones:** reinicia la API, que es quien abre el pool.
- **Datos dañados:** es desastre total. Restaura el último respaldo completo con `pg_restore` (§7) y avisa al equipo antes de empezar.

**Comprobar.** `pg_isready` responde, `readiness` de la API vuelve a `UP` y un usuario de prueba inicia sesión.

**Después.** Si fue por disco, abre un issue para la alerta de disco (§8).

## 2. Keycloak caído

**Síntoma.** Nadie puede **iniciar** sesión: la app o la consola se quedan en la pantalla de Keycloak o dicen «No pudimos iniciar sesión». Quien ya estaba dentro sigue trabajando hasta que vence su token de clínica (15 min, `VETCAT_TOKEN_VIGENCIA`), porque ese token lo firma la API y no Keycloak. El alta de clínicas y de personal responde 503.

**Confirmar.**
```powershell
docker compose -f $c --env-file $e ps keycloak
curl.exe http://localhost:9002/health/ready
docker compose -f $c --env-file $e logs --tail 80 keycloak
```

**Arreglar.**
- **Contenedor detenido o enfermo:** `docker compose -f $c --env-file $e restart keycloak` y espera a que salga *healthy*: tarda de 20 a 60 s.
- **No arranca por la base:** es el caso 1.
- **Arranca pero el alta de clínicas sigue en 503:** la API no consigue token de la Admin API. El log de la API dice `La Admin API de Keycloak falló en TOKEN: status 401`. Pasa cuando se borró el realm (por ejemplo con `down -v`) y el `.env` conserva un secreto viejo. Corre `.\scripts\cliente-admin-keycloak.ps1 -ActualizarEnv` y vuelve a crear la API para que lea el `.env` nuevo: `docker compose -f $c --env-file $e up -d api` (#656, #678). `restart api` no sirve, porque no vuelve a leer el `.env`. En modo host, detén `arrancar-api.ps1` y córrelo de nuevo.

**Comprobar.** `/health/ready` da `UP`, un usuario inicia sesión en la consola y el alta de una clínica de prueba responde 201.

**Después.** Nunca borres el realm en producción para «arreglarlo»: se pierden todos los usuarios. Los cambios del realm se aplican con la Admin API, no reimportando.

## 3. Restaurar una clínica

**Cuándo.** Se borraron o dañaron los datos de **una** clínica y las demás están bien. Si todo está dañado, es el caso 1 (desastre total).

**Antes de empezar.**
- Identifica el respaldo: `%USERPROFILE%\VetCat-respaldos\vetcat-clinica_NNN-<fecha>.vetcatbk`, o su copia fuera del equipo.
- Ten a mano la frase del respaldo (`VETCAT_RESPALDO_CLAVE`). No está en el repositorio.
- Avisa a la clínica: lo que se haya capturado después del respaldo se pierde.

**Restaurar.**
```powershell
$env:VETCAT_RESPALDO_CLAVE = '<frase del respaldo>'
.\scripts\restaurar-clinica.ps1 -Respaldo "<ruta del .vetcatbk>"           # si la clínica ya no existe
.\scripts\restaurar-clinica.ps1 -Respaldo "<ruta del .vetcatbk>" -Forzar   # si existe y hay que sobrescribirla
```
El script restaura el esquema y las filas de `catalogo.clinica` y `catalogo.usuario_clinica` de **esa** clínica, comprueba que las demás no cambiaron y mide cada paso.

**Lo que queda a mano.**
1. Usuarios de Keycloak: el script lista los que estaban en el respaldo. Crea o invita a los que falten.
2. Registra el esquema: `.\scripts\migrar-esquemas.ps1` (o `migraciones.yml` con `todas` en la nube) para que quede `aplicada` en `catalogo.migracion_tenant`.

**Comprobar.** El administrador de la clínica entra y ve a sus propietarios y su agenda.

**Referencia.** El ensayo del 9 dic 2026 restauró una clínica en 6,3 s (#12). El criterio es menos de una hora, y se ensaya una vez por trimestre con `probar-respaldo-clinica.ps1` (§7).

## 4. Migración fallida

**Síntoma.** `migraciones.yml` termina en rojo, `migrar-esquemas.ps1` muestra una clínica en `fallida`, o una pantalla de esa clínica responde 500 por una columna o tabla que no existe.

**Confirmar.**
```powershell
docker compose -f $c --env-file $e exec postgres psql -U postgres -d vetcat_db -c "select esquema, version_aplicada, estado, ultimo_intento from catalogo.migracion_tenant where estado <> 'aplicada' order by esquema;"
```
El resumen del job o la salida del script dicen la versión y el error de Flyway.

**Arreglar (roll-forward, §5).**
1. **No** hagas `flyway repair` a ciegas ni restaures la base: casi nunca es la salida.
2. Corrige la migración con un PR. Si ya se aplicó en algún lado, va en una versión **nueva**; nunca se edita una versión ya aplicada.
3. Vuelve a lanzar: primero `catalogo` y después `todas` (`migraciones.yml`), o `.\scripts\migrar-esquemas.ps1` en local. Flyway no repite las versiones aplicadas y la reconciliación reintenta las `fallida`.
4. Si la versión nueva de la app ya está desplegada y depende de esa migración, regresa a la imagen anterior **solo** si la migración era expand-only (§5).

**Comprobar.** Ninguna fila fuera de `aplicada` y la pantalla que fallaba responde.

## 5. Certificado vencido

**Síntoma.** El navegador marca «la conexión no es privada», la app no inicia sesión y los logs dicen `PKIX`, `certificate expired` o `SSL handshake`. En local no aplica: todo es HTTP.

**Confirmar.**
```powershell
curl.exe -vI https://<dominio>/ 2>&1 | Select-String "expire date|SSL certificate problem"
```

**Arreglar.**
- La renovación debe ser automática (§10). Si venció, falló la renovación: revisa el registro del renovador (Let's Encrypt o el del proveedor) y lánzala a mano.
- Comprueba que el registro DNS siga apuntando al servidor: es la causa más común de que falle la renovación.
- Después de renovar, reinicia el proxy o balanceador para que cargue el certificado nuevo.

**Comprobar.** El `curl` muestra la nueva fecha de vencimiento y la app inicia sesión.

**Después.** Si no había alerta de vencimiento (§8), abre un issue para ponerla. Los pasos exactos se completan cuando haya proveedor de nube.
