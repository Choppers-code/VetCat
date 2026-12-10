# Secretos: inventario y rotación

Qué secretos tiene VetCat, dónde vive cada uno y cómo se cambia sin romper nada. Cubre el punto «Secretos fuera del repositorio y con rotación» de [`Despliegue_y_operacion.md`](Despliegue_y_operacion.md) §10.

## Reglas

- **Ningún secreto entra al repositorio.** En local viven en `infrastructure/docker/.env`, que está en `.gitignore`; en la nube, en el gestor de secretos del proveedor; los del CI, en *Settings → Secrets and variables → Actions*. El repositorio es público y tiene *secret scanning* con *push protection* (§12).
- **Cuándo se rota:** siempre que alguien deja el equipo o se sospecha una filtración (de inmediato), y si no, al menos una vez al año. Un secreto que se pegó en un chat, un issue o una captura de pantalla cuenta como filtrado.
- **Quién:** el área 5. Se anota en el issue de la rotación qué se cambió y cuándo, **nunca el valor**.
- **Orden general:** primero el servicio que *valida* el secreto, después quien lo *usa*. Si se invierte, el que lo usa se queda fuera mientras tanto.
- Para generar uno nuevo en PowerShell (48 bytes aleatorios en Base64):

  ```powershell
  $b = New-Object byte[] 48; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b); [Convert]::ToBase64String($b)
  ```

## Inventario

| Secreto | Lo valida | Lo usa | En nube | Cómo se rota |
|---|---|---|---|---|
| `POSTGRES_SUPERUSER_PASSWORD` | PostgreSQL | `postgres-init` | Gestor | [A mano, con cuidado](#superusuario-de-postgresql) |
| `VETCAT_DB_PASSWORD` | PostgreSQL | API, `migraciones`, `migraciones.yml` | Gestor y secreto del entorno de GitHub | [Rol de la aplicación](#roles-vetcat-y-keycloak) |
| `KEYCLOAK_DB_PASSWORD` | PostgreSQL | Keycloak | Gestor | [Rol de Keycloak](#roles-vetcat-y-keycloak) |
| `KEYCLOAK_ADMIN_PASSWORD` | Keycloak (realm maestro) | Scripts locales | No se usa: ver abajo | [Administrador de Keycloak](#administrador-de-keycloak) |
| `VETCAT_KEYCLOAK_ADMIN_SECRETO` | Keycloak (cliente `vetcat-backend-admin`) | API | Gestor | [Cuenta de servicio](#cuenta-de-servicio-de-la-admin-api) |
| `VETCAT_BFF_CLIENTE_SECRETO` | Keycloak (cliente `vetcat-bff`) | API | Gestor | [Cliente BFF del login](#cliente-bff-del-login) |
| `VETCAT_KEYCLOAK_ADMIN_CLAVE` | Keycloak (realm maestro) | API sin cuenta de servicio | **Vacía** | Solo local; en nube no existe |
| `VETCAT_TOKEN_CLAVE` y `VETCAT_TOKEN_CLAVES_*` | API | API | Gestor | [Clave del token de tenant](#clave-del-token-de-tenant) |
| `VETCAT_SMTP_CLAVE` y el SMTP del realm | Proveedor de correo | API y Keycloak | Gestor y consola de Keycloak | [Correo](#correo) |
| `VETCAT_RESPALDO_CLAVE` | — | `respaldar.ps1`, `restaurar-clinica.ps1` | Gestor | [Respaldos](#contraseña-de-los-respaldos) |
| `ANDROID_KEYSTORE_*`, `ANDROID_KEY_*` | Google Play | `liberar-android` | Secretos de GitHub | [Keystore de subida](#keystore-de-subida-de-android) |
| `PGADMIN_DEFAULT_PASSWORD` | — | Solo local | No hay pgAdmin en nube | No hace falta: pgAdmin corre en modo escritorio (`PGADMIN_CONFIG_SERVER_MODE: "False"`), sin inicio de sesión, y solo en `127.0.0.1` |

`GITHUB_TOKEN` lo crea y lo vence GitHub en cada ejecución: no se rota.

## Procedimientos

Los comandos son de PowerShell, desde la raíz del repo y con el compose local. En la nube cambia dónde se guarda el valor (gestor en lugar de `.env`) y cómo se reinicia el servicio, no el orden.

```powershell
$c = "infrastructure\docker\compose.yaml"; $e = "infrastructure\docker\.env"
```

### Roles `vetcat` y `keycloak`

`postgres-init` aplica `ALTER ROLE … PASSWORD` con el valor del `.env` en cada `up` (`infrastructure/docker/postgres/init.sql`), así que basta con cambiar el valor y volver a levantar:

1. Cambia `VETCAT_DB_PASSWORD` (o `KEYCLOAK_DB_PASSWORD`) en el `.env`.
2. `docker compose -f $c --env-file $e up -d`. Compose recrea `postgres-init` y los servicios cuya configuración cambió; Keycloak se reinicia con la nueva.
3. Reinicia la API (`.\scripts\arrancar-api.ps1`).
4. **Para `VETCAT_DB_PASSWORD`, en la nube:** actualiza también el secreto `VETCAT_DB_PASSWORD` del entorno de GitHub que usa `migraciones.yml`. Si no, la siguiente migración falla al conectar.

**Comprobar:** `readiness` de la API en `UP` y el inicio de sesión funciona.

### Superusuario de PostgreSQL

`POSTGRES_SUPERUSER_PASSWORD` **no** se rota cambiando el `.env`: la imagen de PostgreSQL solo la usa al crear el volumen. Si se cambia el `.env` primero, `postgres-init` falla al autenticarse y el stack no termina de levantar.

1. Con el valor viejo todavía en el `.env`, cambia la contraseña dentro de la base:

   ```powershell
   $nueva = Read-Host 'Nueva contraseña del superusuario'
   "ALTER ROLE postgres PASSWORD '$($nueva.Replace("'", "''"))';" |
     docker compose -f $c --env-file $e exec -T postgres psql -U postgres -d postgres
   ```

2. Pon la misma en `POSTGRES_SUPERUSER_PASSWORD` del `.env` y corre `up -d`. `postgres-init` termina en *Exited (0)*.

### Administrador de Keycloak

`KEYCLOAK_ADMIN_PASSWORD` también se lee una sola vez: crea el administrador temporal del realm maestro la primera vez que arranca Keycloak. Cambiarla en el `.env` después no cambia nada.

- **En local:** cambia la contraseña del usuario `admin` en la consola de Keycloak (*realm master → Users → admin → Credentials*) y después pon la misma en el `.env`, porque los scripts la leen de ahí.
- **En nube:** crea un administrador permanente con MFA, con nombre propio, y **borra** el temporal. Ningún servicio debe usar el realm maestro: la API va con la cuenta de servicio y `VETCAT_KEYCLOAK_ADMIN_USUARIO`/`VETCAT_KEYCLOAK_ADMIN_CLAVE` van vacíos (§3).

### Cuenta de servicio de la Admin API

1. `.\scripts\cliente-admin-keycloak.ps1 -RegenerarSecreto -ActualizarEnv` en local. En la nube, `-KeycloakUrl <url> -AdminUsuario <usuario> -RegenerarSecreto`, que imprime el secreto una vez para guardarlo en el gestor.
2. Reinicia la API. Entre el paso 1 y el reinicio, el alta de clínica responde `503`: hazlo cuando nadie esté dando de alta clínicas.

**Comprobar:** `arrancar-api.ps1` dice «Cuenta de servicio al día». Si el secreto no sirve, se detiene y dice qué correr (#656).

### Cliente BFF del login

La API canjea las credenciales de la persona en Keycloak con el cliente confidencial `vetcat-bff` (ADR-0013). Su secreto lo genera Keycloak y lo administra `scripts\cliente-bff-keycloak.ps1`, que se puede repetir sin duplicar nada.

1. `.\scripts\cliente-bff-keycloak.ps1 -RegenerarSecreto -ActualizarEnv` en local. En la nube, `-KeycloakUrl <url> -AdminUsuario <usuario> -RegenerarSecreto`, que lo imprime una vez para guardarlo en el gestor.
2. Reinicia la API con `docker compose -f infrastructure\docker\compose.yaml --env-file infrastructure\docker\.env up -d api` (o `scripts\arrancar-api.ps1` en modo host): `restart api` no relee el `.env`. Entre el paso 1 y el reinicio, el login falla: hazlo cuando nadie esté entrando.
3. **Comprobar:** inicia sesión en la consola o llama a `POST /api/v1/sesion`; el script también prueba canje, refresco, cierre y revocación.

El script deja además el scope `roles` y el mapper de audiencia `vetcat-api` en el cliente.

### Clave del token de tenant

Tiene su procedimiento sin cortar sesiones en [`Despliegue_y_operacion.md`](Despliegue_y_operacion.md) §3, «Rotar la clave del token de tenant»: se declaran la clave vieja y la nueva con su `kid`, y la vieja se quita cuando vence el último token firmado con ella.

### Correo

Hay dos credenciales SMTP: la de la API (`VETCAT_SMTP_*`, invitaciones al portal) y la del realm (recuperación de contraseña e invitaciones de personal), que se guarda en la consola de Keycloak (*Realm settings → Email*).

1. Crea la credencial nueva en el proveedor de correo **sin borrar la vieja**.
2. Cambia las dos: `VETCAT_SMTP_CLAVE` (y reinicia la API) y la de *Realm settings → Email* (usa *Test connection*).
3. Borra la credencial vieja en el proveedor.

### Contraseña de los respaldos

Los respaldos `.vetcatbk` ya hechos **solo se abren con la contraseña con la que se cifraron**. Rotarla no los vuelve a cifrar.

1. Usa la contraseña nueva en `VETCAT_RESPALDO_CLAVE` desde el siguiente respaldo.
2. **Conserva la vieja** en el gestor, con su fecha, hasta que venza el último respaldo cifrado con ella. Si se borra antes, esos respaldos ya no sirven.
3. Ensaya una restauración con un respaldo nuevo (`probar-respaldo-clinica.ps1`).

### Keystore de subida de Android

Con Play App Signing, Google firma la app que se instala y el keystore del repositorio solo firma la **subida**.

- **Cambiar sus contraseñas:** `keytool -storepasswd` y `keytool -keypasswd` sobre el `.jks`, y actualizar `ANDROID_KEYSTORE_PASSWORD` y `ANDROID_KEY_PASSWORD` en GitHub.
- **Si se filtró o se perdió:** se genera uno nuevo y se pide en Play Console el restablecimiento de la clave de subida (*Request upload key reset*, en la sección de firma de apps). Mientras Google no lo apruebe, no se pueden publicar versiones.
- `ANDROID_KEYSTORE_BASE64` cambia cada vez que cambia el archivo.

## Después de rotar

- En local, `.\scripts\verificar-h1b.ps1` con la API corriendo (inicio de sesión de punta a punta). En la nube, iniciar sesión y dar de alta una clínica de prueba.
- Cierra el issue de la rotación con la lista de secretos cambiados y la fecha. Nunca los valores.
