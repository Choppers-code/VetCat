# ADR-0013 — login propio con BFF

| | |
|---|---|
| **Estado** | Aceptada |
| **Fecha** | 2026-12-10 |
| **Área** | 4 · Frontend, con el área 1 |
| **Issue** | #684 |
| **Decide** | La consola y la app muestran un formulario propio de correo y contraseña; la API hace de BFF contra Keycloak con el cliente confidencial `vetcat-bff` y devuelve los tokens |

## Contexto

El [ADR-0004](0004-autenticacion-consola-web.md) dejó la consola con `openid_client`: el navegador redirigía a la página de Keycloak, la persona escribía ahí su contraseña y volvía con un código. La app móvil hace lo mismo con `flutter_appauth`.

Eso cumple `IDA-001` tal como estaba escrita («las contraseñas solo se capturan en la página de Keycloak»), pero la experiencia no es la de VetCat: la persona sale del producto, ve una pantalla de Keycloak y vuelve. Se aprobó que los dos clientes muestren su propio formulario de correo y contraseña, y que la API haga el canje con Keycloak.

Keycloak sigue siendo el IdP y la única fuente de usuarios, contraseñas hasheadas, roles, políticas y JWT. Lo que cambia es **quién habla con él**: la API en nombre del cliente, no el cliente.

Restricciones que siguen vigentes:

- Nada de WebView embebido en ningún cliente.
- Los tokens del navegador viven en memoria; en móvil, en el almacenamiento seguro.
- El tenant sale solo del JWT validado ([ADR-0003](0003-token-por-clinica.md)); este ADR no toca la sesión de clínica.
- Ningún secreto en el repositorio ni en el export del realm.

## Opciones consideradas

| Opción | Ventaja | Coste |
|---|---|---|
| **BFF en la API con cliente confidencial (elegida)** | El cliente nunca ve Keycloak ni guarda su secreto; un solo lugar donde limitar intentos, registrar y revocar; la app y la web comparten contrato | La API pasa a recibir contraseñas: hay que endurecerla (HTTPS, límite, sin logs) y administrar un secreto más |
| Mantener `openid_client` / `flutter_appauth` (ADR-0004) | Cero código nuevo de credenciales en la API; Keycloak ya limita intentos | La persona sale del producto y escribe su contraseña en una página de Keycloak: es justo lo que se decidió cambiar |
| El cliente llama directo al `/token` de Keycloak con `grant_type=password` | Sin BFF | El cliente tendría que ser público (sin secreto) y con direct access grant; CORS contra Keycloak; el límite y el manejo de errores quedan repartidos; expone el flujo de credenciales a cualquier XSS |
| BFF con sesión por cookie en el servidor | El navegador nunca ve un token | Una sesión que mantener y un salto más por petición; la app móvil no encaja con cookies; fuera del alcance aprobado |

## Decisión

1. **Formulario propio en los dos clientes.** La consola y la app capturan correo y contraseña en una pantalla de VetCat. La contraseña viaja solo a la API por HTTPS y la API nunca la guarda ni la registra.
2. **La API es el BFF de login.** Expone `POST /api/v1/sesion` (login), `POST /api/v1/sesion/renovar` (refresh) y `POST /api/v1/sesion/cerrar` (logout). Los tres son públicos en el sentido de que no exigen un JWT previo: el cuerpo lleva lo que hace falta.
3. **Cliente confidencial `vetcat-bff` en el realm `vetcat`**, con `directAccessGrantsEnabled`, sin flujo estándar y sin cuenta de servicio. Lleva el scope `roles` y el mapper de audiencia `vetcat-api`. Su secreto se crea con `scripts/cliente-bff-keycloak.ps1` y llega a la API por `VETCAT_BFF_CLIENTE_SECRETO`; no se versiona ni se pone en el export del realm.
4. **Keycloak sigue siendo el IdP.** Guarda el usuario y el hash de la contraseña, aplica sus políticas y emite los JWT. La API solo canjea credenciales y devuelve la respuesta de Keycloak.
5. **Los tokens vuelven al cliente** (`acceso`, `refresco`, `idToken`). En la consola viven en memoria; en la app, en el almacén seguro. No hay cookie de sesión del BFF.
6. **Un solo mensaje para credenciales malas.** Un correo inexistente y una contraseña incorrecta responden lo mismo (401), sin detalle en la respuesta ni en el log.
7. **Límite de intentos en el login de la API**, además del que Keycloak aplica a la cuenta. La API responde 429 con `Retry-After`.
8. **El emisor del token no depende de quién llame.** Keycloak se configura con su URL pública (`KC_HOSTNAME`): la API lo alcanza por la red interna para canjear, pero el `iss` sigue siendo el público que valida `VETCAT_KEYCLOAK_EMISOR`.
9. **La sesión de clínica no cambia.** Con el token de identidad, `/api/v1/sesion/clinicas` sigue listando clínicas y emitiendo el token de tenant (ADR-0003).

## Riesgos aceptados y casos límite

- **`grant_type=password` (direct access grant).** El RFC 9700 §2.4 desaconseja este flujo: el cliente maneja la contraseña y no puede ofrecer MFA ni SSO. Se acepta porque el único cliente es la API de VetCat, de primera parte y por HTTPS, que aplica límite de intentos y responde igual exista o no el correo; no hay terceros ni clientes públicos con direct grant. MFA, WebAuthn y SSO siguen fuera de alcance y, cuando lleguen, el flujo tendrá que cambiar.
- **Cuenta con acciones pendientes.** Si la contraseña es correcta pero Keycloak pide `VERIFY_EMAIL` o `UPDATE_PASSWORD`, responde `invalid_grant` con «Account is not fully set up». La API responde **403** con «Tu cuenta aún no está activada. Revisa tu correo o pide que te reenvíen la invitación», no 401 de contraseña mala: no revela si el correo existe porque Keycloak solo llega ahí con la contraseña correcta.
- **Recuperación de contraseña (IDA-005).** Sigue siendo el flujo de Keycloak: la consola enlaza a su página de recuperación con el cliente público `vetcat-admin` y `KEYCLOAK_EMISOR`; no pasa por el BFF y el requisito no cambia.

## Consecuencias

### Se gana

- Una sola experiencia de acceso, con la marca de VetCat y sin sacar a la persona del producto.
- El secreto de cliente vive solo en el servidor; la consola y la app no lo ven.
- El límite de intentos, el manejo de errores y la revocación quedan en un solo lugar, probado en el backend.

### Se paga

- La API es ahora un endpoint de credenciales: exige HTTPS, límite de intentos, mensajes uniformes y jamás registrar contraseñas ni tokens.
- Un secreto confidencial más que administrar y rotar (`Secretos.md`).
- Keycloak necesita un hostname público estable, también cuando la API lo llama por dentro.
- El formulario propio tiene que cuidar lo que muestra: el error no puede revelar si el correo existe.

### Queda prohibido a partir de ahora

- Abrir la página de Keycloak para iniciar sesión desde la consola o la app.
- Abrir un WebView para el login en cualquiera de los dos clientes.
- Guardar tokens en `localStorage`, `sessionStorage` o `shared_preferences`.
- Registrar contraseñas, tokens o cuerpos de las peticiones de sesión.
- Poner el secreto de `vetcat-bff` en el repositorio, en el export del realm o en el cliente.
- Habilitar direct access grant en los clientes públicos `vetcat-admin` o `vetcat-app`.

## Cómo se hace cumplir

| Mecanismo | Qué garantiza | Estado |
|---|---|---|
| Pruebas del backend (`SesionBffHttpTest`) | Que el login, la renovación, el cierre, el 401 uniforme, el 403 de cuenta pendiente y el 429 funcionan | #686 |
| Enlace de recuperación en el formulario | Que IDA-005 sigue siendo el flujo de Keycloak y no se pierde | #687 |
| `scripts/cliente-bff-keycloak.ps1` y el job `semilla` | Que el cliente se crea bien y el token trae `vetcat-api` y los roles | #685 |
| Búsqueda de `openid_client` en `vetcat_admin` | Que la consola no volvió a hablar con Keycloak | #687 |
| Revisión de PR | Que no aparece un log con credenciales ni un almacén persistente de tokens | Activo |

## Referencias

- [ADR-0004](0004-autenticacion-consola-web.md) — autenticación de la consola web, ajustada por este ADR.
- [ADR-0003](0003-token-por-clinica.md) — identidad y token de clínica.
- `docs/requerimientos/03_IDA_identidad_acceso.md` — IDA-001, IDA-004 e IDA-005.
- `docs/Despliegue_y_operacion.md` §3 y [`docs/Secretos.md`](../Secretos.md) — variables y rotación del secreto.
