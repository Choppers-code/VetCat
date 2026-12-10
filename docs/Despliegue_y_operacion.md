# Despliegue y operación

## 1. Modelo de despliegue

- **Primer entorno: la máquina del desarrollador.** Todo el stack con `docker compose up -d` y una clínica de prueba. Es el entorno donde se construye y se demuestra cada fase.
- **Destino previsto: nube.** El mismo stack, con otro archivo de variables de entorno. Subir a nube no debe requerir cambios de código.
- **Fuera por ahora:** servidor instalado en la clínica, alta disponibilidad, multi-región y balanceo.

La regla que sostiene esto: nada del código asume `localhost`, rutas del host ni una sola clínica. Si algo se escribe en disco, se configura con variable de entorno; si algo se registra, va a `stdout`.

## 2. Entornos

| Entorno | Dónde | Propósito | Datos | Acceso |
|---|---|---|---|---|
| Local | Máquina del desarrollador | Construcción y demostración de cada fase | Sintéticos | HTTP en `localhost` |
| Staging | Nube, cuando exista | Validar antes de producción | Anonimizados | HTTPS, acceso restringido |
| Producción | Nube | Clínicas reales | Reales | HTTPS público |

Un cambio no se considera terminado si solo se probó en local. La Definition of Done incluye "probado en el entorno que corresponda".

## 3. Diferencias entre local y nube

| Aspecto | Local | Nube |
|---|---|---|
| Protocolo | HTTP | HTTPS con dominio real y renovación automática |
| `redirect_uri` de Keycloak | `vetcat://callback` (app). La consola ya no redirige: entra por el BFF de la API (ADR-0013) | `vetcat://callback` (app); los clientes `vetcat-admin`/`vetcat-app` se retiran al terminar la migración |
| Correo (recuperación de contraseña e invitaciones) | Mailpit en el compose (UI en `:8025`) | Servidor SMTP real, configurado en Keycloak |
| Migraciones | `docker compose up -d` aplica el catálogo como dependencia de la API; `docker compose run --rm migraciones` sigue disponible. `scripts/migrar-esquemas.ps1` para los esquemas de clínica | Catálogo: contenedor one-shot previo al despliegue. Esquemas de clínica: `migraciones.yml` con `esquema = todas` (§5) |
| Logs | Consola | Recolectados y con retención |
| Secretos | `.env` local, nunca en el repo | Gestor de secretos del proveedor |
| App Android | APK de debug, URL `10.0.2.2` en emulador o IP de la LAN | APK firmado, URL pública |
| Respaldos | `pg_dump` manual a carpeta local | Base backup + WAL + dump por esquema |

**Variables de entorno.** El contrato completo está en `infrastructure/docker/.env.example`, que es la fuente de la tabla: si una variable no está en los dos sitios, uno de los dos está mal. El compose arranca la API como servicio `api`. La consola es el servicio `consola`, en el perfil `consola` porque sirve el build de `entrega/consola-web` (no versionado): `up -d` levanta la API y `--profile consola` añade la consola. La API valida el token con `VETCAT_KEYCLOAK_EMISOR` (la URL pública del realm, la del `iss`) y trae las claves con `VETCAT_KEYCLOAK_JWKS` (`http://keycloak:8080/...`, red interna). `scripts/arrancar-api.ps1` y un servidor estático para `entrega/consola-web` quedan como modo desarrollo en el host. Si no tienes `entrega/consola-web`, compila la consola con Flutter y copia `build/web` a esa carpeta antes de usar el perfil.

**Cabeceras del proxy y límite de intentos (#690).** `server.forward-headers-strategy` sale de `VETCAT_FORWARD_HEADERS`, por defecto `none`: la API ignora `X-Forwarded-For`/`Proto` y el límite de login cuenta la IP de la conexión. En nube se pone `native` (Tomcat) **solo** si hay un ingress o balanceador propio que **sobrescribe** esas cabeceras; si el proxy las deja pasar tal cual, cualquiera puede falsear su IP y saltarse el límite. `framework` (ForwardedHeaderFilter) es la alternativa cuando el despliegue no usa Tomcat embebido.

`POST /api/v1/sesion` cuenta 10 intentos por minuto y por IP (`VETCAT_LIMITE_LOGIN_MAXIMO`/`VETCAT_LIMITE_LOGIN_VENTANA`), en memoria y por instancia, y responde `429` con `Retry-After`. Detrás de NAT varios usuarios comparten IP y pueden agotar la ventana entre todos: Keycloak además bloquea por cuenta y en nube conviene complementarlo en la puerta de entrada. `/renovar` y `/cerrar` no usan ese cubo: llevan un token de refresco de alta entropía y cerrar es idempotente; si aparece abuso, se les pone uno propio.

| Variable | Desarrollo | Para qué |
|---|---|---|
| `POSTGRES_SUPERUSER` | `postgres` | Superusuario de la instancia; solo administración |
| `POSTGRES_SUPERUSER_PASSWORD` | valor local | Contraseña del superusuario |
| `POSTGRES_PORT` | `5432` | Puerto publicado de PostgreSQL en la máquina |
| `VETCAT_DB` | `vetcat_db` | Base de la aplicación |
| `VETCAT_DB_USER` | `vetcat` | Rol dueño de `vetcat_db`; lo usan la API y Flyway |
| `VETCAT_DB_PASSWORD` | valor local | Contraseña de ese rol |
| `KEYCLOAK_DB` | `keycloak_db` | Base del realm |
| `KEYCLOAK_DB_USER` | `keycloak` | Rol dueño de `keycloak_db` |
| `KEYCLOAK_DB_PASSWORD` | valor local | Contraseña de ese rol |
| `KEYCLOAK_PORT` | `8080` | Puerto HTTP de Keycloak |
| `VETCAT_KEYCLOAK_PUBLICO` | `http://localhost:8080` | URL pública de Keycloak: la del `KC_HOSTNAME` y la base del `iss`. En nube, la URL HTTPS real; si cambia el puerto, cámbiala |
| `KEYCLOAK_MANAGEMENT_PORT` | `9002` | Salud y métricas de Keycloak |
| `KEYCLOAK_ADMIN` | `admin` | Administrador del realm, para la consola de Keycloak |
| `KEYCLOAK_ADMIN_PASSWORD` | valor local | Contraseña de ese administrador |
| `VETCAT_KEYCLOAK_URL` | `http://localhost:8080` | URL base de Keycloak para la Admin API del alta de clínicas |
| `VETCAT_KEYCLOAK_REALM` | `vetcat` | Realm donde se crean los administradores de clínica |
| `VETCAT_KEYCLOAK_ADMIN_CLIENTE` | `admin-cli` | Cliente con el que la API pide el token de la Admin API |
| `VETCAT_KEYCLOAK_ADMIN_SECRETO` | vacío | Secreto del cliente; si está, se usa la cuenta de servicio (`client_credentials`). Obligatorio en nube |
| `VETCAT_KEYCLOAK_ADMIN_USUARIO` | `admin` | Usuario administrador del realm maestro; solo local o emergencia. En nube, vacío |
| `VETCAT_KEYCLOAK_ADMIN_CLAVE` | valor local | Contraseña de ese administrador; en local, la misma de `KEYCLOAK_ADMIN_PASSWORD`. En nube, vacía |
| `VETCAT_BFF_CLIENTE` | `vetcat-bff` | Cliente confidencial con el que la API canjea las credenciales del login |
| `VETCAT_BFF_CLIENTE_SECRETO` | vacío | Secreto de ese cliente; lo crea `scripts\cliente-bff-keycloak.ps1`. Sin él, el login responde 503 |
| `MAILPIT_UI_PORT` | `8025` | UI web del buzón de correo de pruebas |
| `MAILPIT_SMTP_PORT` | `1025` | SMTP del buzón de pruebas, publicado en localhost para la API del host |
| `API_PORT` | `8090` | Puerto publicado por el servicio `api`; dentro del contenedor la API escucha en 8080 |
| `CONSOLA_PORT` | `8081` | Puerto publicado por el servicio `consola`; si cambia, actualiza `VETCAT_ADMIN_ORIGIN` |
| `KEYCLOAK_SMTP_FROM` | `no-reply@vetcat.dev` | Remitente de recuperaciones e invitaciones |
| `VETCAT_APP_REDIRECT_URI` | `vetcat://callback` | `redirect_uri` del cliente `vetcat-app` |
| `VETCAT_ADMIN_ORIGIN` | `http://localhost:8081` | Origen del cliente `vetcat-admin`: Web Origin y base de su `redirect_uri` |
| `VETCAT_VACUNAS_DIAS_ALERTA` | `30` | Días hacia delante que entran en la lista de alertas de vacunas (VAC-007) |
| `VETCAT_NOTIFICACIONES_RETENCION_DIAS` | `90` | Días que se conserva un aviso en la bandeja de notificaciones (NOT-006) |
| `VETCAT_APP_VERSION_MINIMA` | `0.0.1` | Versión mínima que publica `/api/v1/app/version`; la app aún no la consume |
| `VETCAT_LIMITE_BUSQUEDA_MAXIMO` | `120` | Peticiones de `/busqueda` por clínica+usuario y ventana |
| `VETCAT_LIMITE_BUSQUEDA_VENTANA` | `PT1M` | Ventana ISO-8601 del límite de búsquedas |
| `VETCAT_SMTP_HOST` | `localhost` | Servidor SMTP de la API para las invitaciones al portal; en local, Mailpit |
| `VETCAT_SMTP_PUERTO` | `1025` | Puerto SMTP; en local, el de Mailpit |
| `VETCAT_SMTP_USUARIO` | vacío | Usuario del SMTP; vacío con Mailpit |
| `VETCAT_SMTP_CLAVE` | vacío | Contraseña del SMTP; en nube va en el gestor de secretos |
| `VETCAT_SMTP_DESDE` | `no-reply@vetcat.dev` | Remitente de las invitaciones al portal |
| `VETCAT_SMTP_SEGURIDAD` | `NINGUNA` | `STARTTLS`, `SSL` o `NINGUNA` (solo local con Mailpit) |
| `VETCAT_TOKEN_CLAVE` | valor local de 32+ bytes | Clave HMAC del token de tenant; la API no arranca sin ella |
| `VETCAT_TOKEN_KID` | `dev-1` | Identificador de la clave actual; para rotar por entorno, en minúsculas y sin guiones (ver abajo) |
| `VETCAT_DB_URL` | `jdbc:postgresql://localhost:5432/vetcat_db` | URL JDBC de la API; su puerto es el de `POSTGRES_PORT` |
| `VETCAT_FORWARD_HEADERS` | `none` | Cómo lee la API `X-Forwarded-For`/`Proto`: `none`, `native` o `framework`. En nube, `native` solo detrás de un proxy propio |
| `VETCAT_DEMO_CONTRASENA` | `Demo-solo-local-2026` | Contraseña de los usuarios de `sembrar-demo.ps1`; solo local |
| `PGADMIN_PORT` | `5050` | pgAdmin, solo con el perfil `admin` |
| `PGADMIN_DEFAULT_EMAIL` | `admin@vetcat.dev` | Cuenta de pgAdmin; rechaza dominios reservados como `.local` |
| `PGADMIN_DEFAULT_PASSWORD` | valor local | Contraseña de pgAdmin |

**Admin API para el alta de clínicas (#465).** El backend crea al administrador de cada clínica llamando a la Admin API de Keycloak con `VETCAT_KEYCLOAK_URL` y `VETCAT_KEYCLOAK_REALM`. Con `VETCAT_KEYCLOAK_ADMIN_SECRETO` usa la cuenta de servicio de un cliente confidencial (`client_credentials` contra el realm `vetcat`); sin secreto usa `VETCAT_KEYCLOAK_ADMIN_USUARIO`/`VETCAT_KEYCLOAK_ADMIN_CLAVE` contra `admin-cli` del realm maestro, igual que los scripts locales. Es idempotente por correo: si la persona ya existe se reutiliza y solo se le asegura el rol `clinica_admin`. Al usuario se le envían las acciones `VERIFY_EMAIL` y `UPDATE_PASSWORD`; el enlace de administrador dura los 2 días de `actionTokenGeneratedByAdminLifespan` y el correo sale por el SMTP del realm (Mailpit en local). Si Keycloak no responde, el alta responde `503` y no deja clínica ni esquema. **En nube el modo obligatorio es la cuenta de servicio**: un cliente confidencial del realm `vetcat` con secreto (`VETCAT_KEYCLOAK_ADMIN_SECRETO`), y `VETCAT_KEYCLOAK_ADMIN_USUARIO`/`VETCAT_KEYCLOAK_ADMIN_CLAVE` vacíos. El usuario administrador del realm maestro (`admin-cli`) es solo para local o emergencia: son las credenciales de máxima autoridad del servidor y no deben ser el camino de un servicio en producción. **Cliente de la cuenta de servicio (#496).** No va en el export del realm (§12): lo crea o corrige `scripts\cliente-admin-keycloak.ps1`, que se puede repetir. Deja `vetcat-backend-admin` confidencial, con cuenta de servicio y sin flujos de navegador ni de contraseña; le pone el scope `kc-admin-api` por defecto, porque desde Keycloak 26.8 la Admin API responde `401` a un token sin esa audiencia; y deja a la cuenta de servicio exactamente `manage-users` y `view-realm` de `realm-management`, con *Full scope allowed* apagado y esos dos roles como *scope mappings*. `manage-users` cubre búsqueda, alta, asignación del rol y correo; `view-realm` hace falta para leer el rol `clinica_admin` (sin él, `403` en el paso ROL). El secreto lo genera Keycloak. En local, `.\scripts\cliente-admin-keycloak.ps1 -ActualizarEnv` lo escribe en el `.env` junto con `VETCAT_KEYCLOAK_ADMIN_CLIENTE=vetcat-backend-admin`; en nube, `-KeycloakUrl <url> -AdminUsuario <usuario>` lo imprime una vez para guardarlo en el gestor de secretos. `-RegenerarSecreto` lo rota. Con secreto, `VETCAT_KEYCLOAK_ADMIN_CLIENTE` tiene que ser ese cliente: con `admin-cli`, que es público, el token falla.

**BFF de login (#685, ADR-0013).** La consola y la app muestran el formulario de VetCat y la API canjea las credenciales en Keycloak (`POST /api/v1/sesion`, `/renovar` y `/cerrar`). El cliente confidencial `vetcat-bff` no va en el export del realm: lo crea o corrige `scripts\cliente-bff-keycloak.ps1`, con direct access grant, sin flujo de navegador, sin cuenta de servicio, con el scope `roles` y el mapper de audiencia `vetcat-api`. Con `-ActualizarEnv` escribe `VETCAT_BFF_CLIENTE_SECRETO` en el `.env`; en nube el secreto va al gestor y el script se corre contra la URL pública. Sin secreto la API arranca, pero el login responde 503.

Keycloak se configura con `KC_HOSTNAME` = `VETCAT_KEYCLOAK_PUBLICO`: la API lo alcanza por la red interna (`keycloak:8080`) para canjear, pero el `iss` del token tiene que ser el público que valida `VETCAT_KEYCLOAK_EMISOR` (que el compose arma como `VETCAT_KEYCLOAK_PUBLICO/realms/vetcat`). En nube, `VETCAT_KEYCLOAK_PUBLICO` es la URL HTTPS real.

Tras cambiar el secreto en el `.env`, `docker compose restart api` **no** relee el entorno: usa `docker compose -f infrastructure\docker\compose.yaml --env-file infrastructure\docker\.env up -d api` (o `scripts\arrancar-api.ps1` en modo host).

**Correo de la API para invitaciones al portal (#529).** La API envía la invitación al portal con su propio SMTP (`VETCAT_SMTP_*`), no con el de Keycloak: el correo de recuperación de contraseña y el de las acciones de administrador siguen saliendo del SMTP del realm. En local apunta a Mailpit (`localhost:1025`, sin TLS ni credenciales; el compose publica su UI y su SMTP en localhost). En nube se configura el servidor real con `STARTTLS` o `SSL` y las credenciales en el gestor de secretos. Si falta configuración o el SMTP falla, la invitación responde `503` y el código manual de vinculación (IDA-008) sigue funcionando: no se registran direcciones, cuerpos ni secretos.

**Realm de Keycloak.** `--import-realm` solo importa `realm-vetcat.json` si el realm `vetcat` todavía no existe. Quien ya levantó el stack antes de un cambio en ese archivo no lo recibe con `up -d`: hay que borrar el realm desde la consola de Keycloak (*Realm settings → Action → Delete*) y reiniciar el servicio con `docker compose -f infrastructure\docker\compose.yaml restart keycloak`. Se pierden los usuarios de prueba de ese realm, nada más.

**Recuperación de contraseña e invitaciones (#152).** Usan el flujo propio de Keycloak y su correo sale por Mailpit en local (`http://localhost:8025`). El realm fija cuánto dura cada enlace:

| Enlace | Lo pide | Dura | Ajuste del realm |
|---|---|---|---|
| Recuperar contraseña (IDA-005), verificar correo | La propia persona | 15 minutos | `actionTokenGeneratedByUserLifespan: 900` |
| Invitación o acciones que envía la clínica (IDA-007) | Un administrador | 2 días | `actionTokenGeneratedByAdminLifespan: 172800` |

Cada enlace sirve una sola vez, y la pantalla de "¿Olvidaste tu contraseña?" responde lo mismo exista o no el correo: los dos son el comportamiento de Keycloak. En un realm que ya existía, estos valores no llegan con `up -d`: se ponen en *Realm settings → Tokens → Action tokens* o se borra el realm como se explica arriba. Para probarlo: en la pantalla de inicio de sesión, "¿Olvidaste tu contraseña?", escribe el correo de un usuario y abre el mensaje en Mailpit; el enlace funciona una vez y la segunda responde que ya no es válido.

**Tema de inicio de sesión.** Vive en `infrastructure/keycloak/themes/vetcat` y el compose lo monta en Keycloak. En un realm que ya existe no hace falta borrarlo: tras `docker compose -f infrastructure\docker\compose.yaml up -d`, en la consola de Keycloak elige *Realm settings → Themes → Login theme → vetcat* y, en *Localization*, activa el español como idioma por defecto. En la nube hay que llevar la carpeta del tema junto al despliegue de Keycloak.

**Rotar la clave del token de tenant.** La API firma el token de tenant con HMAC ([ADR-0003](adr/0003-token-por-clinica.md)). Para cambiar la clave sin cerrar las sesiones abiertas, se declaran varias claves en `vetcat.token.claves`, una por `kid`: la API firma con la del `kid` actual y acepta las demás mientras se retiran (#279).

1. Genera la clave nueva, de al menos 32 bytes. En PowerShell: `$b = New-Object byte[] 48; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b); [Convert]::ToBase64String($b)`.
2. Declara la clave anterior y la nueva, y apunta `kid` a la nueva:

   ```
   VETCAT_TOKEN_KID=k2026b
   VETCAT_TOKEN_CLAVES_K2026A=<clave anterior>
   VETCAT_TOKEN_CLAVES_K2026B=<clave nueva>
   ```

   Reinicia la API. Los tokens nuevos salen con `kid` `k2026b`; los que ya estaban firmados con `k2026a` siguen valiendo hasta que expiran.
3. Espera al menos la vigencia del token (`VETCAT_TOKEN_VIGENCIA`, 15 minutos por defecto) y unos minutos de margen. Después quita `VETCAT_TOKEN_CLAVES_K2026A` y reinicia. Para entonces ya no queda ningún token vigente firmado con ella; si apareciera uno, recibe 401.

Cuidados:

- **El `kid` por variable de entorno va en minúsculas y sin guiones ni guiones bajos.** Spring convierte `VETCAT_TOKEN_CLAVES_K2026B` en la clave `k2026b` del mapa, y un guion bajo lo tomaría como separador. El `kid` por defecto, `dev-1`, no se puede escribir así: si hoy se firma con `dev-1`, la primera rotación por entorno corta las sesiones abiertas (como mucho, la vigencia del token). Para no cortarlas, esa primera vez usa `SPRING_APPLICATION_JSON`, o deja fijado desde el principio un `VETCAT_TOKEN_KID` como `k2026a`. Si se necesita otro formato, las claves se pasan juntas en `SPRING_APPLICATION_JSON`, por ejemplo `{"vetcat":{"token":{"kid":"2026-b","claves":{"2026-a":"…","2026-b":"…"}}}}`.
- **`VETCAT_TOKEN_CLAVE` tiene que seguir definida** aunque haya `claves`: `application.yml` la lee sin valor por defecto y la API no arranca si falta. Con `claves` declaradas se ignora; conviene dejar la anterior.
- **La API se niega a arrancar** si el `kid` actual no está entre las `claves` o si alguna mide menos de 32 bytes. Es intencional: un error de configuración no debe dejar tokens sin poder validar.
- **Con más de una instancia de la API**, haz el paso 2 en dos tiempos: primero agrega la clave nueva a todas las instancias sin cambiar `kid`, y solo cuando todas la conozcan cambia `kid`. Si no, una instancia rechazaría los tokens que acaba de firmar otra.
- **Si la clave se filtró**, no esperes la vigencia: haz el paso 3 de inmediato. Todas las peticiones con tokens firmados con ella reciben 401, y esos usuarios tienen que volver a entrar.

**Puertos.** Todos se publican en `127.0.0.1`, nunca fuera de la máquina.

| Servicio | Máquina | Contenedor | Nota |
|---|---|---|---|
| PostgreSQL | `POSTGRES_PORT` (5432) | 5432 | Si ya hay un PostgreSQL local escuchando, cambia la variable |
| Keycloak | `KEYCLOAK_PORT` (8080) | 8080 | |
| Keycloak, management | `KEYCLOAK_MANAGEMENT_PORT` (9002) | 9000 | Salud y métricas |
| Mailpit, UI | `MAILPIT_UI_PORT` (8025) | 8025 | Buzón de correo de pruebas, solo desarrollo |
| Mailpit, SMTP | `MAILPIT_SMTP_PORT` (1025) | 1025 | Envío de invitaciones de la API en local, solo desarrollo |
| pgAdmin | `PGADMIN_PORT` (5050) | 80 | Solo con `--profile admin` |
| API | `API_PORT` (8090) | 8080 | Servicio `api`; dentro del compose usa `postgres:5432`, `keycloak:8080` y `mailpit:1025` |
| Consola Flutter Web | `CONSOLA_PORT` (8081) | 8080 | Servicio `consola` (perfil `consola`; requiere `entrega/consola-web`); es el `redirect_uri` local de Keycloak |

## 4. Reglas de portabilidad

1. **Configuración por variables de entorno.** Ningún valor de conexión, dominio o credencial vive en el código.
2. **Sin estado en el contenedor.** Lo único persistente son los volúmenes de PostgreSQL.
3. **Logs a `stdout`.** Nada escribe archivos de log propios.
4. **Sin `localhost` en la configuración por defecto de producción.** Las URLs internas se resuelven por nombre de servicio del compose.
5. **Migraciones como job, no al arrancar la API.** Con varias réplicas, `spring.flyway` al inicio duplica trabajo y compite.
6. **Healthchecks reales.** `liveness` y `readiness` separados, y `depends_on: condition: service_healthy` en compose.
7. **Migraciones de tenant dentro de la imagen.** La API las lee de `VETCAT_MIGRACIONES_TENANT` (por defecto `filesystem:database/migrations/tenant`, relativo al directorio de trabajo): la imagen las copia a `/app/database/migrations/tenant`. Si un entorno las monta en otra ruta, cambia esa variable; una ruta que no exista no hace fallar a Flyway y deja el esquema de la clínica nueva vacío.

## 5. Migraciones

- Un contenedor one-shot aplica Flyway antes de levantar la API y migra los esquemas existentes. La API no migra el catálogo ni un esquema ya `aplicada`; solo aplica el historial de tenant al esquema **nuevo** de una clínica recién creada, bajo un advisory lock ([ADR-0010](adr/0010-aprovisionamiento-en-runtime.md)).
- **Un esquema nuevo no espera a la siguiente ventana.** El aprovisionamiento de la clínica crea el esquema y lo deja en la tabla de estado como pendiente; el runner, que se puede lanzar a demanda, aplica las migraciones a todo tenant pendiente o desactualizado. Que la API no migre no significa que el alta de una clínica se quede sin esquema hasta el próximo despliegue.
- Regla **expand/contract**: toda migración debe ser compatible con la versión anterior de la app, porque durante el despliegue conviven ambas.
- El esquema de catálogo se migra una vez; los esquemas de clínica se migran en bucle, con una tabla de estado por tenant para saber cuáles van y reintentar los que fallen.
- Política de **roll-forward**: si una migración falla a mitad, se corrige y se vuelve a aplicar. El rollback de la imagen anterior solo es seguro si la migración fue expand-only.
- Prohibido cambiar el tipo del enum de estado con `ALTER TYPE` por esquema; se usa `varchar` con `CHECK`.
- **En local**, `docker compose up -d` aplica el catálogo con el servicio `migraciones` antes de arrancar la API; `docker compose run --rm migraciones` sigue disponible para lanzarlo a mano. El servicio `migraciones-tenant` migra un esquema de clínica por ejecución y `scripts/migrar-esquemas.ps1` lo corre para todas las clínicas activas del catálogo y deja su estado en `catalogo.migracion_tenant`. Se puede repetir: Flyway no aplica dos veces la misma versión. `scripts/sembrar-demo.ps1` lo llama y además siembra los datos de la demo; migrar no requiere sembrar.
- **Horario de los veterinarios (CON-006).** Desde `tenant/V30` la disponibilidad exige `horario_veterinario`: una clínica sin franjas sembradas deja de ofrecer citas nuevas hasta que el `clinica_admin` las configure. Antes de desplegar hay que sembrar el horario del personal veterinario activo (o asumir que no habrá disponibilidad nueva hasta que lo hagan). En local, `scripts/sembrar-demo.ps1` deja al veterinario de la demo con 08:00-20:00 los 7 días (el mismo horario del «Consultorio 1») y al final comprueba que la agenda tenga franjas.

- **En GitHub Actions**, `.github/workflows/migraciones.yml` es el job one-off de un entorno: se lanza a mano (`workflow_dispatch`), nunca en un merge, y toma `VETCAT_DB_URL`, `VETCAT_DB_USER` y `VETCAT_DB_PASSWORD` de los secretos del entorno de GitHub elegido (`staging` o `produccion`). El input `esquema` acepta `catalogo`, `todas` (cada clínica `ACTIVA` del catálogo, como `migrar-esquemas.ps1`) o **un** esquema de clínica (`clinica_NNN`, con la misma validación que el compose, que además tiene que existir en `catalogo.clinica`), y exige escribir el nombre del entorno para confirmar. Orden de un despliegue con migraciones: primero `catalogo` y después `todas`. Igual que `migrar-esquemas.ps1`, registra cada esquema en `catalogo.migracion_tenant` y lo deja `aplicada` con la última versión de su `flyway_schema_history` o `fallida`, también si Flyway terminó sin ninguna versión (#572). Así la reconciliación de la API reintenta lo que quedó `fallida`. Una clínica que falla no detiene a las demás: el resumen del job lista cada esquema y el job termina en rojo si alguna falló. Para leer y escribir el catálogo usa `psql` (imagen `postgres:17.11-alpine`) con host, puerto, base y `sslmode` sacados de `VETCAT_DB_URL`, que por eso tiene que tener la forma `jdbc:postgresql://host[:puerto]/base[?sslmode=...]` (#598). Los entornos y sus reglas de protección (revisores obligatorios) se configuran en GitHub, no en el repositorio; si faltan secretos, el workflow falla diciendo cuál. Se lanza desde la ref que corresponde a la versión desplegada (`develop`, `main` o el tag), porque el checkout es el de esa ref.
- **Roll-forward también en el job**: si una migración falla a mitad, se corrige la migración y se vuelve a lanzar; Flyway no repite las versiones ya aplicadas. No se hace `repair` a ciegas ni se restaura la base salvo que la migración sea expand-only y el respaldo esté verificado (§7).
- **Proveedor de nube pendiente.** No hay ninguna decisión de proveedor: los workflows no asumen uno. El registro de imágenes es GHCR, el de GitHub, porque el CI ya vive ahí; las migraciones solo necesitan una URL JDBC alcanzable desde el runner. Elegir el proveedor, los entornos y sus secretos es trabajo aparte: el paquete de GHCR nace privado y su visibilidad se decide al desplegar.
- **La imagen del backend lleva las migraciones de tenant** (`database/migrations/tenant` en `/app/database/migrations/tenant`), porque `MigradorTenant` las lee del sistema de archivos al dar de alta una clínica. El job `imágenes válidas` de `infra.yml` construye las dos imágenes sin publicarlas cuando el PR toca un Dockerfile, y comprueba que esa ruta exista y no esté vacía: un build manual no lo detectaría.

## 6. App Android

- **Primer alcance: solo Android.** iOS queda para cuando exista Mac, Xcode y cuenta de Apple Developer.
- **Una sola app** para `veterinario` y `cliente`, con una vista por rol según la clínica activa. `clinica_admin` y `recepcionista` usan la consola web.
- Pruebas locales: APK de debug contra `10.0.2.2` (emulador) o la IP de la máquina en la LAN (dispositivo físico).
- **Forma recomendada en local (teléfono por USB o emulador): `adb reverse`.** La app usa `localhost` igual que los scripts, así que la API arranca sin cambiar `VETCAT_KEYCLOAK_EMISOR`:

  ```
  adb reverse tcp:8080 tcp:8080
  adb reverse tcp:8090 tcp:8090
  cd frontend/apps/vetcat_app
  flutter run --dart-define=KEYCLOAK_EMISOR=http://localhost:8080/realms/vetcat --dart-define=API_BASE_URL=http://localhost:8090/api/v1
  ```

  `API_BASE_URL` lleva `/api/v1`: sin él la app llama fuera de la API, recibe 401 y cierra la sesión sin avisar. Con `KC_HOSTNAME` fijo, el `iss` del token ya no depende de la dirección por la que se llame a Keycloak: es siempre `VETCAT_KEYCLOAK_PUBLICO`. La app debe usar `KEYCLOAK_EMISOR` igual a esa URL pública (`http://localhost:8080/realms/vetcat` en local) aunque el teléfono llegue por `10.0.2.2` o por la IP de la LAN; `adb reverse` sigue siendo lo más simple porque deja `localhost` en la app y en los scripts. Si PowerShell no reconoce `adb`: `Set-Alias adb "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"`.
- El tráfico sin cifrar se permite **solo** en la configuración de debug; en release, HTTPS obligatorio.
- La app consulta un endpoint de versión mínima y bloquea el uso si quedó obsoleta.

### Firma de release

El release se firma con un keystore de subida que **nunca** entra al repositorio; el debug conserva su firma propia y no necesita nada de esto. `frontend/apps/vetcat_app/android/app/build.gradle.kts` lee un `key.properties` con `storeFile`, `storePassword`, `keyAlias` y `keyPassword`, en la ruta de la variable `VETCAT_KEY_PROPERTIES` o, por defecto, en `frontend/apps/vetcat_app/key.properties` (un nivel arriba de `android/`). Las rutas relativas de `storeFile` se resuelven contra la carpeta de `key.properties`. Si falta el archivo o alguna propiedad, `flutter build appbundle --release` falla con un mensaje que dice qué falta; **no** se firma el release con la clave de debug.

Para crear el keystore de subida una sola vez (guárdalo fuera del repositorio y con respaldo: si se pierde, no se pueden publicar actualizaciones de la app):

```powershell
keytool -genkeypair -v -keystore "$env:USERPROFILE\vetcat-release.jks" `
  -alias vetcat -keyalg RSA -keysize 2048 -validity 10000
```

`keytool` pide la contraseña del keystore, la de la clave y los datos del certificado. Después crea, también fuera del repositorio, `$env:USERPROFILE\.vetcat\key.properties`:

```properties
storeFile=C:/Users/<usuario>/vetcat-release.jks
storePassword=<contraseña del keystore>
keyAlias=vetcat
keyPassword=<contraseña de la clave>
```

**Configuración de release.** La app no trae valores por defecto en release: `KEYCLOAK_EMISOR` (`https://<host>/realms/vetcat`) y `API_BASE_URL` (`https://<host>/api/v1`, con `/api/v1`) son obligatorios. Sin ellos `ApiCliente` lanza `StateError` y el autenticador rechaza el emisor vacío: la app no conecta ni inicia sesión, aunque el AAB esté firmado. Son configuración de build, no secretos.

Para compilar en local con esa firma:

```powershell
$env:VETCAT_KEY_PROPERTIES = "$env:USERPROFILE\.vetcat\key.properties"
flutter build appbundle --release `
  --dart-define=KEYCLOAK_EMISOR=https://<host>/realms/vetcat `
  --dart-define=API_BASE_URL=https://<host>/api/v1
```

El AAB queda en `build/app/outputs/bundle/release/app-release.aab`. `flutter build apk --release` en local también pide keystore ahora: para probar en el teléfono usa `flutter run` (debug) o `--profile`.

Usa contraseñas alfanuméricas con guiones: `key.properties` se lee con `java.util.Properties`, que interpreta `\` como escape (y `:`, `=` o `#` tienen reglas propias). Una contraseña con barra invertida llega mal y el build falla con «keystore password was incorrect».

### Publicar un AAB en Play Store

`.github/workflows/liberar-android.yml` es **manual** (`workflow_dispatch`). Necesita cuatro secretos del repositorio (*Settings → Secrets and variables → Actions*): `ANDROID_KEYSTORE_BASE64` (el `.jks` en base64), `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` y `ANDROID_KEY_PASSWORD`. Para obtener el base64 en PowerShell:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$env:USERPROFILE\vetcat-release.jks"))
```

El workflow decodifica el keystore en `$RUNNER_TEMP`, escribe un `key.properties` temporal, compila `flutter build appbundle --release` con los inputs `keycloak_emisor` y `api_base_url` como `--dart-define`, exige que ambas URL sean `https`, comprueba la firma con `jarsigner` (solo pasa si la salida dice `jar verified`) y sube el AAB como artefacto. No imprime secretos y borra la firma temporal al terminar. Un AAB se verifica con `jarsigner -verify` o `keytool -printcert -jarfile`; `apksigner` solo sirve para APK, porque espera un `AndroidManifest.xml`.

Subir el AAB a Play Store es **manual** y requiere una cuenta de desarrollador de Google Play con la app creada en Play Console. Al crear la app, activa **Play App Signing**: este keystore es la clave de subida y Google puede reemplazarla si se filtra o se pierde. Desde Play Console: la app → *Prueba interna* (primero) o *Producción* → *Crear nueva versión*, subir el `.aab` descargado del workflow y escribir las notas de la versión en español. El `versionCode` y `versionName` salen de `version:` en `frontend/apps/vetcat_app/pubspec.yaml` (`0.0.1+1`): hay que subir el número después de `+` en cada entrega, porque Play rechaza un `versionCode` repetido. La versión mínima que la app acepta se decide del lado del servidor (el endpoint de versión mínima de esta sección): antes de publicar, define si la versión anterior sigue permitida, y escribe las notas de release con lo que cambió y lo que se corrigió.

## 7. Respaldos y restauración

Restaurar una clínica requiere **tres** piezas, no una:

1. El esquema `clinica_xxx`.
2. La fila correspondiente en `catalogo.clinica` y `catalogo.usuario_clinica`.
3. Los usuarios del realm en Keycloak.

Ya no hay objetos de almacenamiento que respaldar: el logo vive en la base y los PDF se generan al vuelo ([ADR-0009](adr/0009-sin-almacenamiento-de-objetos.md)).

| Entorno | Mecanismo |
|---|---|
| Local | `scripts\respaldar.ps1`: `pg_dump` de `vetcat_db` y `keycloak_db` (o de una clínica), cifrado, a una carpeta fuera del repo |
| Nube | Base backup + archivado de WAL para desastre total; dump lógico por esquema para exportar o restaurar una clínica |

### Scripts (issue #514)

| Script | Qué hace |
|---|---|
| `scripts\respaldar.ps1` | Por defecto respalda todo el stack; con `-Clinica <id, esquema o nombre>` respalda una clínica |
| `scripts\restaurar-clinica.ps1` | Restaura una clínica desde su `.vetcatbk` y verifica esquema, catálogo y pertenencia, con tiempos |
| `scripts\probar-respaldo-clinica.ps1` | Prueba local de punta a punta: crea una clínica, respalda, borra, restaura y compara una huella de todo su contenido |

Con el stack levantado (`docker compose up -d`) y el catálogo migrado:

```powershell
$env:VETCAT_RESPALDO_CLAVE = '<frase larga>'   # o los scripts la piden sin mostrarla
.\scripts\respaldar.ps1                        # todo: vetcat_db y keycloak_db
.\scripts\respaldar.ps1 -Clinica clinica_003   # una clínica
.\scripts\restaurar-clinica.ps1 -Respaldo "$env:USERPROFILE\VetCat-respaldos\vetcat-clinica_003-<fecha>.vetcatbk"
.\scripts\probar-respaldo-clinica.ps1          # prueba completa contra el compose
```

Usan el `pg_dump` del contenedor `postgres`: no hace falta instalarlo en la máquina. `-EnvFile` y `-ComposeFile` permiten apuntar a otro entorno; por defecto usan `infrastructure\docker`.

### Cifrado

Cada respaldo es un archivo `.vetcatbk`: AES-256-CBC con HMAC-SHA256 (encrypt-then-MAC) y clave derivada de la contraseña con PBKDF2-SHA256 (200 000 iteraciones). Se hace con .NET desde PowerShell, sin dependencias nuevas. La contraseña no se guarda: llega por `VETCAT_RESPALDO_CLAVE`, `-Clave` o la pregunta interactiva. El destino por defecto es `%USERPROFILE%\VetCat-respaldos`, y el script se niega a escribir dentro del repositorio.

### Qué cubre la restauración y qué queda manual

- **Respaldo completo:** `vetcat_db` y `keycloak_db` en formato personalizado. Restaurar el stack entero es manual con `pg_restore`; `restaurar-clinica.ps1` solo automatiza una clínica.
- **Respaldo de una clínica:** esquema `clinica_xxx`, filas de `catalogo.clinica` y `catalogo.usuario_clinica`, y la lista de usuarios de Keycloak (id, correo y estado; nunca credenciales). La restauración cubre el esquema y las dos tablas de catálogo.
- **Manual:** crear o invitar en Keycloak los usuarios que falten y restablecer sus contraseñas, y registrar el esquema en `catalogo.migracion_tenant` con `scripts\migrar-esquemas.ps1`.
- La restauración filtra todo por el id de la clínica y lo comprueba: si otra clínica cambia durante el proceso, falla.

- Los respaldos se cifran y no se guardan en el mismo host que la base.
- La restauración se ensaya al menos una vez por trimestre, con tiempo medido. `probar-respaldo-clinica.ps1` imprime el tiempo de respaldo, el de restauración y el total; el criterio del issue es restaurar una clínica en menos de una hora.
- RPO y RTO se fijan cuando exista producción; mientras tanto, el criterio es "restaurar una clínica en menos de una hora".

## 8. Monitoreo y alertas

- Métricas con Micrometer expuestas para Prometheus; paneles en Grafana.
- Logs estructurados con redacción de datos personales.
- Alertas mínimas: tasa de 5xx, latencia p95, conexiones a base de datos, disco, antigüedad del último respaldo, expiración del certificado y migración fallida por tenant.
- Un chequeo de disponibilidad externo para la API y para Keycloak.

## 9. Incidentes y soporte

- Runbook mínimo en [`Runbook.md`](Runbook.md): base de datos caída, Keycloak caído, restauración de una clínica, migración fallida y certificado vencido.
- Un canal único de incidentes y un responsable de guardia, aunque sea informal.
- El soporte no accede a datos clínicos. `super_admin` trabaja sobre configuración, metadatos y disponibilidad, y esa prohibición no tiene excepción por incidente: ver `Decisiones_tecnicas.md` §4. Lo que sí queda en auditoría es cada acceso de soporte a la configuración de una clínica.

## 10. Checklist para subir a nube

- [ ] Dominio y certificado con renovación automática.
- [ ] Servidor SMTP real configurado en Keycloak (recuperación de contraseña e invitaciones).
- [ ] Proyecto de Firebase creado y credenciales como secreto.
- [x] Suspensión automática por vencimiento de plan activa y probada: `SuspensionProgramada` corre a diario (03:30, `VETCAT_PLANES_SUSPENSION_CRON`) y `SuspensionDeClinicasTest` cubre gracia, suspensión, baja y vigencia futura (PLA-007).
- [x] Secretos fuera del repositorio: `.env` en `.gitignore`, *secret scanning* con *push protection* (§12) y cada secreto con su forma de rotarlo en [`Secretos.md`](Secretos.md).
- [ ] Secretos de la nube en el gestor del proveedor y una rotación ensayada siguiendo [`Secretos.md`](Secretos.md).
- [x] Script de la cuenta de servicio de la Admin API: `scripts\cliente-admin-keycloak.ps1` (#496).
- [ ] En la nube: cuenta de servicio creada con ese script, su secreto en el gestor y `VETCAT_KEYCLOAK_ADMIN_USUARIO`/`VETCAT_KEYCLOAK_ADMIN_CLAVE` vacíos.
- [ ] En la nube: cliente `vetcat-bff` creado con su script, `VETCAT_BFF_CLIENTE_SECRETO` en el gestor y `KC_HOSTNAME` con la URL pública.
- [x] Registro de imágenes con tags inmutables por SHA (#520): `publicar-imagenes.yml` publica backend y consola en GHCR con el SHA completo; el alias de versión es opcional, nunca `latest`, y un guard falla si la etiqueta ya existe.
- [x] Imágenes base fijadas por digest: los tres `FROM` de `backend.Dockerfile` y `consola.Dockerfile` (#642).
- [x] Contenedores sin root: el backend corre como `USER vetcat` y la consola como `nginx` en el 8080; el CI arranca la imagen de la consola y falla si algún proceso corre como root (#651).
- [x] Healthchecks reales: el backend expone `/actuator/health` con `liveness` y `readiness` separados y sin detalles, y su `HEALTHCHECK` consulta `liveness` (#662); la consola tiene el suyo.
- [x] Migraciones como job y política de roll-forward documentada: `migraciones.yml` es manual, usa secretos de entorno, migra todas las clínicas con `todas` y deja su estado en `catalogo.migracion_tenant` (#520, #603).
- [ ] Entornos de GitHub con sus revisores para `migraciones.yml` y `publicar-imagenes.yml` (§5; necesita admin del repositorio).
- [x] Horarios de los veterinarios sembrados antes de desplegar (CON-006): `scripts\sembrar-demo.ps1` siembra el horario del consultorio y del veterinario de la demo (#567); en una clínica real se capturan desde la consola (#552).
- [x] Respaldos cifrados con `scripts\respaldar.ps1` y una restauración de clínica ensayada con `scripts\probar-respaldo-clinica.ps1`, con tiempo medido: 9 dic 2026, respaldo 6,7 s y restauración 6,3 s, huella idéntica ([ensayo en #12](https://github.com/Choppers-code/VetCat/issues/12#issuecomment-7556733634)). Se repite al menos una vez por trimestre (§7).
- [ ] Monitoreo y alertas activos.
- [x] Límite en el login: `realm-vetcat.json` exige `length(10) and notUsername and notEmail` y bloquea tras 5 fallos (60 s, creciendo hasta 15 min); el job «realm de Keycloak» del CI lo importa en Keycloak 26.8.2 y lo prueba (#663).
- [x] Límite de tasa en búsquedas: `/api/v1/busqueda` acepta 120 peticiones por minuto por clínica y usuario (`VETCAT_LIMITE_BUSQUEDA_*`) y responde `429` con `Retry-After` (#649). Cuenta en memoria por instancia: con varias réplicas de la API hace falta además un límite en el proxy de entrada.
- [x] Límite de tamaño y tipo del logo de la clínica (PNG o JPG, hasta 500 KB): `LogoClinicaService` (CON-010).
- [x] Endpoint de versión mínima: `GET /api/v1/app/version`, público, publica `VETCAT_APP_VERSION_MINIMA` (#649).
- [ ] La app consulta `/api/v1/app/version` al abrir y bloquea el uso si quedó obsoleta (§6); hoy no lo consume.
- [ ] Cuenta de desarrollador de Google Play y la app creada en Play Console, con Play App Signing activo.
- [ ] URLs públicas de release definidas para `liberar-android`: `KEYCLOAK_EMISOR` (`https://.../realms/vetcat`) y `API_BASE_URL` (`https://.../api/v1`).
- [ ] Keystore de subida con respaldo y los cuatro secretos de Android en el repositorio (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`) (#515).
- [ ] Workflow `liberar-android` ejecutado y AAB firmado revisado antes de subirlo a Play Store.
- [ ] Ventana de mantenimiento declarada, o dos stacks con proxy para cambiar sin corte.

## 11. Riesgos

- **Asumir una sola clínica.** El primer entorno tiene una, pero el código y las migraciones deben soportar N desde la fase 2.
- **Asumir la máquina del desarrollador.** Rutas absolutas, `localhost` y datos semilla se convierten en deuda al subir a nube.
- **Disco único.** En local no hay redundancia; los respaldos deben salir del equipo.
- **Sin staging, el primer despliegue se estrena con clientes dentro.**
- **La notificación push depende de un servicio externo y de internet.** Si falla, la notificación sigue en la bandeja de la app ([ADR-0008](adr/0008-notificaciones-bandeja-y-push.md)).

## 12. Repositorio público

El repositorio es público desde la fase 0. No es una preferencia estética: en el plan Free, la protección de ramas, la revisión obligatoria por CODEOWNERS y los checks de CI obligatorios solo existen en repositorios públicos. Las tres reglas que sostienen el control de responsabilidades dependen de esa decisión.

Lo que implica:

- **Todo lo que entra es visible y permanente.** Borrar un archivo no lo saca del historial ni de los clones que ya existen.
- **Secretos:** `.gitignore` aplicado antes del primer `add`, y *secret scanning* con *push protection* activos, que son gratuitos en repositorios públicos.
- **Export del realm:** solo clientes públicos, sin campo `secret` y sin usuarios. Un export completo incluye credenciales de las personas.
- **Datos:** `database/seeds` nunca lleva datos de una clínica real, ni capturas de pantalla con nombres de mascotas o propietarios.
- **Licencia:** el repositorio no lleva `LICENSE`. Sin licencia, el código queda con todos los derechos reservados; añadir una permisiva regala el producto.
- **PRs desde forks** no reciben secretos ni tokens del repositorio, lo cual es el comportamiento correcto y no hay que cambiarlo.

Si en el futuro el producto pasa a privado, hay que contratar GitHub Team el mismo día: cambiar la visibilidad desactiva las tres protecciones de golpe.
