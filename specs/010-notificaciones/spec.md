# Especificación de funcionalidad: Notificaciones

**Carpeta**: `specs/010-notificaciones/`  
**Creada**: 2026-12-02 · **Estado**: Borrador  
**Entrada**: Issue #210 y épica #9 (fase 8).  
**Requerimientos que cubre**: NOT-001 a NOT-009.

## Escenarios de usuario y pruebas *(obligatorio)*

### Historia de usuario 1 - Consultar mi bandeja (Prioridad: P1)

Como `cliente` o `veterinario`, quiero consultar las notificaciones de la clínica activa para no perder avisos de citas y solicitudes.

**Prueba independiente**: dos usuarios de dos clínicas consultan sus bandejas y solo ven los avisos propios de su usuario y clínica.

**Escenarios de aceptación**:

1. **Dado** un usuario autenticado en una clínica, **Cuando** abre la bandeja, **Entonces** ve sus avisos de esa clínica del más reciente al más antiguo y las no leídas destacadas (NOT-005).
2. **Dado** un aviso sin leer, **Cuando** lo abre o marca todos como leídos, **Entonces** cambia su estado de lectura.
3. **Dado** un aviso con más de 90 días, **Cuando** se consulta la bandeja, **Entonces** ya no se conserva ni aparece.
4. **Dado** un usuario de otra clínica o un rol sin permiso, **Cuando** intenta consultar o modificar la bandeja, **Entonces** no obtiene acceso a avisos ajenos.

### Historia de usuario 2 - Recibir avisos de forma segura (Prioridad: P1)

Como usuario de la app que autorizó las notificaciones, quiero recibir avisos push sin exponer información clínica.

**Prueba independiente**: el push usa texto general, abre el elemento dentro de la app autenticada y no contiene datos clínicos.

**Escenarios de aceptación**:

1. **Dado** un aviso para un usuario con dispositivo registrado, **Cuando** se envía, **Entonces** queda disponible en la bandeja y se intenta entregar por push (NOT-008).
2. **Dado** que falla el proveedor push, **Cuando** se crea el aviso, **Entonces** permanece en la bandeja y se puede consultar.
3. **Dado** el texto y los datos enviados al proveedor, **Cuando** se inspeccionan, **Entonces** no incluyen nombres de mascotas o personas, citas, vacunas, diagnósticos, tratamientos, consultas ni otros datos clínicos; solo texto general y la referencia opaca necesaria para abrir la app.
4. **Dado** un push abierto, **Cuando** la app tiene una sesión válida, **Entonces** navega al elemento y lo muestra tras aplicar la autorización habitual; sin sesión, solicita autenticación.

### Historia de usuario 3 - Registrar y retirar mi dispositivo (Prioridad: P1)

Como `cliente` o `veterinario`, quiero registrar el dispositivo al iniciar sesión y quitarlo al cerrar sesión para controlar dónde recibo push.

**Prueba independiente**: registrar dos dispositivos para una cuenta y cerrar sesión en uno deja el otro activo.

**Escenarios de aceptación**:

1. **Dado** que inicia sesión y autoriza push, **Cuando** abre la app, **Entonces** su dispositivo queda registrado para su cuenta (NOT-009).
2. **Dado** que el usuario niega el permiso, **Cuando** inicia sesión, **Entonces** la bandeja sigue disponible sin registrar el dispositivo.
3. **Dado** un dispositivo registrado, **Cuando** cierra sesión, **Entonces** se elimina el registro de ese dispositivo para la cuenta cerrada.
4. **Dado** que la cuenta tiene varios dispositivos, **Cuando** cierra sesión en uno, **Entonces** los demás siguen registrados.

### Historia de usuario 4 - Recibir recordatorios habilitados por mi plan (Prioridad: P2)

Como `cliente`, quiero recibir recordatorios de citas y vacunas solo cuando la clínica tenga habilitada la función `recordatorios`.

**Prueba independiente**: ejecutar cada job con dos clínicas, una con `recordatorios` y otra sin esa función; solo la primera genera y envía recordatorios.

**Escenarios de aceptación**:

1. **Dado** una cita confirmada con 24 horas de anticipación y la función habilitada, **Cuando** corresponde el recordatorio, **Entonces** se crea uno solo para el cliente vinculado (NOT-006).
2. **Dado** una próxima dosis a 7 días y la función habilitada, **Cuando** corresponde el recordatorio, **Entonces** se crea uno solo para el cliente vinculado (NOT-007).
3. **Dado** una clínica sin `recordatorios`, **Cuando** se ejecuta cualquiera de los jobs, **Entonces** no crea ni envía recordatorios.
4. **Dado** un job para una clínica, **Cuando** se procesa, **Entonces** recibe el tenant explícitamente y nunca lo obtiene del hilo, `ThreadLocal` ni un valor por defecto.
5. **Dado** una cita cancelada, creada o confirmada con menos de 24 horas, o una dosis ya aplicada, **Cuando** corre el job, **Entonces** no genera el recordatorio correspondiente.

### Casos límite

- Token ausente o rol incorrecto: 401 sin JWT y 403 con rol no autorizado; el aislamiento de clínica se deriva del token validado.
- La cuenta no tiene propietario vinculado o dispositivo autorizado: no se envía push a una cuenta/dispositivo distinto.
- Un aviso vence durante una consulta: nunca se devuelve si tiene más de 90 días.
- El permiso push está denegado o Firebase no está disponible: la bandeja continúa siendo utilizable.
- La clínica pierde `recordatorios` entre ejecuciones: el siguiente job no crea recordatorios para ella.
- Eventos duplicados o reintentos de job no duplican avisos de una misma cita, solicitud o dosis.

## Requisitos *(obligatorio)*

### Requisitos funcionales

- **FR-001**: El sistema DEBE guardar cada aviso en una bandeja ligada a un usuario y una clínica, y mostrar solo la clínica activa del token (NOT-005).
- **FR-002**: El sistema DEBE conservar avisos por un máximo de 90 días y permitir listar, marcar uno como leído y marcar todos como leídos (NOT-005).
- **FR-003**: El sistema DEBE emitir avisos para cancelaciones por bloqueo, cambios de cita y solicitudes/resultados descritos en NOT-001 a NOT-004, sin duplicar avisos por una misma solicitud.
- **FR-004**: El sistema DEBE usar Firebase Cloud Messaging únicamente detrás de un adaptador; un fallo de envío no puede deshacer ni ocultar el aviso ya guardado (NOT-008).
- **FR-005**: El texto visible del push DEBE ser general y no incluir datos clínicos ni identificadores legibles de personas, mascotas o citas. El push solo puede llevar la referencia opaca de navegación (NOT-008).
- **FR-006**: La bandeja DEBE mostrar texto general sin datos clínicos; el contexto operativo se consulta después de abrir la app y autorizar el recurso.
- **FR-007**: La app DEBE registrar o actualizar el token del dispositivo al iniciar sesión con permiso concedido y eliminar el de esa sesión al cerrar sesión; un usuario puede registrar varios dispositivos (NOT-009).
- **FR-008**: La falta de permiso o token de dispositivo DEBE dejar funcional la bandeja (NOT-009).
- **FR-009**: Los recordatorios de cita y vacuna DEBEN comprobar en el servidor que la clínica tiene la función `recordatorios`; los demás avisos del módulo no dependen de esa función (NOT-006 a NOT-008).
- **FR-010**: Cada job DEBE recibir una clínica/tenant explícito y validado; no puede resolverlo por `ThreadLocal`, contexto heredado del hilo ni fallback.
- **FR-011**: Los recordatorios DEBEN respetar las ventanas, estados, vinculación y unicidad de NOT-006 y NOT-007.
- **FR-012**: Firebase y sus credenciales DEBEN quedar fuera del dominio y del repositorio, respectivamente; el adaptador informa fallos sin interrumpir la persistencia de la bandeja.

### Entidades clave

- **Notificación**: aviso general ligado a usuario, clínica, fecha, estado de lectura y referencia interna al elemento.
- **Token de dispositivo**: token push ligado al usuario y dispositivo, revocable al cerrar sesión.
- **Entrega push**: intento de entrega de una notificación mediante el adaptador.
- **Recordatorio**: aviso único asociado a una cita confirmada o próxima dosis y a la clínica que lo genera.

## Criterios de éxito *(obligatorio)*

- **SC-001**: En pruebas con dos clínicas y dos usuarios, 0 avisos se leen o modifican desde una cuenta o clínica ajena.
- **SC-002**: Ningún aviso con antigüedad superior a 90 días aparece o se conserva en la bandeja.
- **SC-003**: Las pruebas de contrato verifican que el texto y los datos del push no contienen información clínica ni identificadores legibles.
- **SC-004**: Al simular fallo de Firebase, el aviso sigue disponible en la bandeja en el 100 % de los casos probados.
- **SC-005**: En cada caso de job probado, el tenant explícito determina la clínica y nunca se toma del hilo.
- **SC-006**: Sin `recordatorios` no se genera ningún recordatorio; con la función activa cada cita/dosis elegible genera como máximo uno.
- **SC-007**: Cerrar sesión retira el dispositivo correspondiente y no los otros dispositivos del usuario.

## Supuestos y dependencias

1. La bandeja está disponible para `cliente` y `veterinario`; la autorización del elemento de destino se vuelve a verificar al abrirlo.
2. Los push requieren permiso del usuario y conectividad; no se promete entrega por el proveedor externo.
3. Se reutilizan identidad, pertenencia usuario-clínica, resolución de tenant y verificación de funciones existentes. Firebase requiere un proyecto y credenciales suministrados por infraestructura.
4. Los avisos operativos indicados por NOT-001 a NOT-004 no exponen sus detalles en el texto de bandeja o push; se consultan dentro de la app autorizada.
5. Esta especificación no amplía canales a correo, WhatsApp o SMS, ni añade otros recordatorios a los de NOT-006 y NOT-007.
