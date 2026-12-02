# Especificación de funcionalidad: Configuración y personal de la clínica

**Rama de la funcionalidad**: `feature/211-spec-configuracion`

**Creada**: 2026-12-01 · **Estado**: Borrador (spec retroactiva: parte del código ya existe)

**Entrada**: Issue #211 y fase 3.

**Requerimientos que cubre**: CON-001 a CON-010, y de PLA el límite de usuarios y veterinarios (PLA-003).

Esta spec se escribe **después** de parte del código. Sirve para dejar por escrito qué existe, qué falta y a quién le toca, para que lo que falte se abra como issue y no se invente. Lo ya construido se describe tal como está en `develop`; no se reabre.

## Estado actual en `develop` (2026-12-01)

| Requerimiento | Estado | Dónde está |
|---|---|---|
| CON-001 Datos de la clínica | **Falta** | Sin endpoint de edición; la zona horaria la fija la plataforma (CLI-003) |
| CON-002 Crear personal | **Parcial** | `PersonalClinicaService.agregar`, sin controlador ni correo para fijar contraseña |
| CON-003 Editar roles y datos | **Parcial** | `cambiarRoles` con último administrador y autoasignación; sin controlador ni edición de datos |
| CON-004 Desactivar y reactivar personal | **Parcial** | `desactivar` y `reactivar`, con límite del plan; falta listar las citas futuras del veterinario (AGE-006) |
| CON-005 Consultorios | **Hecho** | `ConfiguracionAgendaController`, `/consultorios`; falta la restricción de desactivar con citas futuras |
| CON-006 Horario de un veterinario | **Hecho** | `/horarios`; falta listar las citas que quedan fuera del nuevo horario |
| CON-007 a CON-009 Bloqueos | **En curso** | PR #291 de Tony |
| CON-010 Logo | **Falta** | Depende de la decisión de almacenamiento de archivos |

## Escenarios de usuario y pruebas *(obligatorio)*

Regla general: lo administra el `clinica_admin` de la clínica del token; la `recepcionista`, el `cliente` y el `super_admin` no acceden (el `veterinario` solo a sus propios bloqueos). Todo cambio de roles se valida contra la matriz de roles en el servidor.

### Historia de usuario 1 - Administrar el personal (Prioridad: P1)

Como `clinica_admin`, quiero dar de alta, cambiar y desactivar al personal de mi clínica.

**Prueba independiente**: con dos clínicas, se crea, se cambia el rol y se desactiva a un miembro y se comprueba que la otra clínica no lo ve.

**Escenarios de aceptación**:

1. **Dado** un correo nuevo, **Cuando** el `clinica_admin` registra a un miembro con uno o más roles de personal, **Entonces** se crea su usuario y se le envía el correo para fijar su contraseña (CON-002).
2. **Dado** un correo que ya es de un usuario de VetCat, **Cuando** se registra, **Entonces** se le agrega la clínica y el rol sin crear otra cuenta.
3. **Dado** un rol `super_admin` o `cliente`, **Cuando** se intenta asignar, **Entonces** se rechaza.
4. **Dado** que crear el usuario supera el límite del plan, **Cuando** se registra, **Entonces** 422 (PLA-003).
5. **Dado** que el `clinica_admin` es el último administrador, **Cuando** se quita ese rol a sí mismo, **Entonces** se rechaza (CON-003).
6. **Dado** un cambio de rol, **Cuando** el miembro obtiene su siguiente token de clínica, **Entonces** ya aplica; el token vigente no cambia.
7. **Dado** un miembro desactivado, **Cuando** intenta entrar a la clínica, **Entonces** se le niega el acceso, y sus consultas, citas y tickets conservan su nombre (CON-004).
8. **Dado** un veterinario desactivado con citas futuras, **Cuando** se desactiva, **Entonces** se listan para reasignarlas (AGE-006).
9. **Dado** un miembro desactivado, **Cuando** se reactiva con el plan en su límite, **Entonces** 422.

---

### Historia de usuario 2 - Datos y logo de la clínica (Prioridad: P2)

Como `clinica_admin`, quiero mantener los datos de mi clínica y su logo para que salgan en los documentos.

**Escenarios de aceptación**:

1. **Dado** la clínica del token, **Cuando** el `clinica_admin` cambia nombre comercial, dirección, teléfono, correo u horario de atención, **Entonces** se guardan (CON-001).
2. **Dado** la zona horaria, **Cuando** el `clinica_admin` intenta cambiarla, **Entonces** se rechaza: solo la fija el `super_admin`.
3. **Dado** un logo PNG o JPG de hasta 500 KB, **Cuando** se carga, **Entonces** se guarda y se usa en los PDF de citas y recetas y en los tickets (CON-010).
4. **Dado** un archivo de otro tipo o más grande, **Cuando** se carga, **Entonces** 422.
5. **Dado** una clínica sin logo, **Cuando** se genera un documento, **Entonces** lleva solo nombre, dirección y teléfono.

---

### Historia de usuario 3 - Consultorios y horarios (Prioridad: P1, ya construida)

Como `clinica_admin`, quiero definir consultorios y el horario de cada veterinario.

**Escenarios de aceptación pendientes** (lo demás ya está):

1. **Dado** un consultorio con citas futuras, **Cuando** se desactiva, **Entonces** se listan esas citas antes de permitirlo (CON-005).
2. **Dado** un cambio de horario, **Cuando** deja citas fuera del nuevo horario, **Entonces** se listan para revisión sin cancelarlas (CON-006).

### Casos límite

- Un miembro con varios roles: se desactiva en la clínica completa, no por rol.
- Un correo que pertenece a una clínica distinta: el miembro puede estar en varias clínicas con roles distintos.
- Un `veterinario` desactivado no aparece como disponible, pero sus citas pasadas siguen mostrando su nombre.

## Requisitos *(obligatorio)*

- **FR-001**: Solo el `clinica_admin` DEBE administrar personal, datos de la clínica, consultorios, horarios y logo (matriz de roles).
- **FR-002**: Las altas y los cambios de roles DEBEN validarse contra la matriz de roles en el servidor y nunca contra lo que envía el cliente (CON-003).
- **FR-003**: Un `clinica_admin` NO DEBE poder quitarse el último rol `clinica_admin` ni asignar `super_admin` o `cliente` (CON-002, CON-003).
- **FR-004**: El alta y la reactivación DEBEN comprobar el límite de usuarios y de veterinarios del plan (PLA-003).
- **FR-005**: Un usuario NUNCA DEBE borrarse; se desactiva y se reactiva (CON-004).
- **FR-006**: Cambiar un rol DEBE aplicar desde el siguiente token de clínica, sin invalidar los vigentes.
- **FR-007**: El sistema DEBE guardar nombre, dirección, teléfono, correo y horario de la clínica y mostrar la zona horaria sin permitir cambiarla (CON-001).
- **FR-008**: El logo DEBE aceptar solo PNG o JPG de hasta 500 KB y poder reemplazarse o quitarse (CON-010).
- **FR-009**: La clínica sale solo del token; un identificador de otra clínica responde 404.

### Entidades clave

- **Miembro**: relación de un usuario con una clínica, con uno o más roles y un estado activo o inactivo.
- **Clínica**: datos generales, zona horaria, plan y logo.
- **Consultorio y horario**: recursos de la agenda que se mantienen aquí.

## Criterios de éxito *(obligatorio)*

- **SC-001**: Con dos clínicas, 0 lecturas y 0 escrituras cruzadas en todos los endpoints.
- **SC-002**: Los cinco roles responden como dice `Matriz_roles.md`.
- **SC-003**: Ninguna clínica se queda sin `clinica_admin` por una petición, ni con dos peticiones simultáneas.
- **SC-004**: El 100 % de los miembros desactivados reciben 403 al elegir la clínica.

## Supuestos y decisiones por confirmar

1. **Hace falta un issue de código por cada fila «Falta» o «Parcial» de la tabla**, abierto al fusionar esta spec; hoy el servicio de personal no tiene controlador.
2. El correo para fijar la contraseña depende del servicio de correo de NOT (#210); el alta puede salir antes sin él si Keycloak envía el correo de «establecer contraseña».
3. **El logo necesita una decisión de almacenamiento** (columna, volumen o servicio externo) que no está en los documentos de arquitectura; es del arquitecto, no de esta spec. Hasta entonces CON-010 queda bloqueado.
4. La lista de citas afectadas al desactivar a un veterinario, un consultorio o cambiar un horario reutiliza la fachada de citas de AGE; no se duplica la consulta.
5. Los bloqueos (CON-007 a CON-009) se especifican en la spec de agenda y los construye Tony en #291; aquí solo se registran.
6. Dos peticiones simultáneas que quitan el último rol de administrador se serializan con un bloqueo de filas, como ya hace el servicio actual; se confirma en el primer PR.
