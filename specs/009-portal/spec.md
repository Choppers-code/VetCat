# Especificación de funcionalidad: Portal del cliente

**Rama de la funcionalidad**: `feature/208-spec-portal`

**Creada**: 2026-12-01 · **Estado**: Borrador

**Entrada**: Issue #208 y épica #9 (fase 8).

**Requerimientos que cubre**: POR-001 a POR-005, y de IDA, AGE y EXP lo que el cliente consume: IDA-006 a IDA-008, AGE-014, AGE-015, AGE-008, EXP-009, RNF-SEG-003, RNF-AUD-002 y PLA-004.

## Escenarios de usuario y pruebas *(obligatorio)*

Regla general: el `cliente` solo lee, salvo la solicitud de cancelación. Todo el módulo exige que el plan de la clínica incluya `portal_cliente` y que la propiedad de la mascota, la cita o la consulta se verifique **en cada petición**, no solo en la primera. La clínica sale del token; el propietario, de la vinculación de la cuenta.

### Historia de usuario 1 - Vincular mi cuenta con mi propietario (Prioridad: P1)

Como `cliente`, quiero vincular mi cuenta con la ficha que mi clínica tiene de mí para ver a mis mascotas.

**Prueba independiente**: se genera un código desde la ficha, se canjea con otra cuenta y se comprueba que lo usado ya no sirve.

**Escenarios de aceptación**:

1. **Dado** una cuenta recién registrada, **Cuando** abre la app, **Entonces** no ve ninguna mascota y lee "Pídele a tu clínica un código de vinculación" (IDA-006, POR-001).
2. **Dado** un código vigente de una ficha, **Cuando** el cliente lo introduce, **Entonces** su cuenta queda vinculada a esa ficha (IDA-008).
3. **Dado** un código vencido, usado o inexistente, **Cuando** lo introduce, **Entonces** recibe el mismo mensaje en los tres casos.
4. **Dado** un propietario ya vinculado a otra cuenta, **Cuando** otra cuenta canjea un código suyo, **Entonces** se rechaza.
5. **Dado** una clínica sin `portal_cliente`, **Cuando** se genera o canjea un código, **Entonces** la API responde función no disponible en el plan.
6. **Dado** una invitación por correo, **Cuando** el propietario la acepta, **Entonces** queda vinculado sin pasos extra; caduca a los 2 días y se puede reenviar (IDA-007).

---

### Historia de usuario 2 - Ver mis mascotas y citas (Prioridad: P1)

Como `cliente`, quiero ver mis mascotas y mis próximas citas para saber qué tengo pendiente.

**Prueba independiente**: con dos propietarios en la misma clínica, cada cuenta ve solo lo suyo.

**Escenarios de aceptación**:

1. **Dado** un cliente vinculado, **Cuando** elige una clínica, **Entonces** ve las mascotas activas de sus propietarios vinculados con nombre, especie, raza, fecha de nacimiento y peso (POR-001).
2. **Dado** el identificador de una mascota ajena, **Cuando** el cliente la pide, **Entonces** recibe "no encontrado", igual que si no existiera (RNF-SEG-003).
3. **Dado** citas futuras activas, **Cuando** abre el inicio, **Entonces** las ve ordenadas por fecha, con las mismas reglas de AGE-014 (POR-002).
4. **Dado** una cita creada por la clínica, **Cuando** el cliente abre la app, **Entonces** ya aparece, sin acción suya.
5. **Dado** una cita `PENDIENTE` o `CONFIRMADA` que empieza en 5 horas o más, **Cuando** solicita cancelarla con un motivo, **Entonces** queda la solicitud, la cita conserva su estado y se avisa al veterinario (AGE-008).
6. **Dado** una cita que empieza en menos de 5 horas, **Cuando** solicita cancelar, **Entonces** 422.
7. **Dado** una cita, **Cuando** pide el comprobante, **Entonces** recibe un PDF sin datos clínicos, con la marca de cancelada si lo está (AGE-015).

---

### Historia de usuario 3 - Ver el carnet y las consultas de mi mascota (Prioridad: P1)

Como `cliente`, quiero ver el carnet de vacunación y el resumen de las consultas de mi mascota.

**Escenarios de aceptación**:

1. **Dado** una mascota propia, **Cuando** abre su carnet, **Entonces** ve vacuna, fecha de aplicación y próxima dosis, sin lote ni aplicador, y destacada la dosis vencida (POR-003).
2. **Dado** una mascota con consultas cerradas, **Cuando** abre su historial, **Entonces** ve de la última versión de cada una fecha, motivo, diagnóstico, tratamiento y receta (POR-004).
3. **Dado** cualquier consulta, **Cuando** el cliente la lee, **Entonces** no recibe anamnesis, exploración, notas internas ni versiones anteriores.
4. **Dado** una consulta abierta, **Cuando** el cliente lista el historial, **Entonces** no aparece.
5. **Dado** cualquier lectura de una consulta por el cliente, **Cuando** responde con datos, **Entonces** queda en la auditoría de la clínica (RNF-AUD-002).
6. **Dado** una consulta cerrada de una mascota propia, **Cuando** el cliente descarga la receta, **Entonces** recibe el PDF de EXP-009; de una mascota ajena, "no encontrado".

---

### Historia de usuario 4 - Cambiar de clínica (Prioridad: P2)

Como `cliente` vinculado a más de una clínica, quiero cambiar de clínica sin ver datos mezclados.

**Escenarios de aceptación**:

1. **Dado** un cliente con propietarios en dos clínicas, **Cuando** cambia de clínica, **Entonces** obtiene un token de esa clínica y solo ve sus datos (IDA-003, POR-005).
2. **Dado** un token de la clínica A, **Cuando** pide el identificador de una mascota de la B, **Entonces** "no encontrado".
3. **Dado** que una de las clínicas quita el plan `portal_cliente`, **Cuando** el cliente entra en ella, **Entonces** la API lo rechaza y en la otra sigue funcionando.

### Casos límite

- Cuenta sin correo confirmado: no entra (IDA-006).
- Mascota dada de baja: no sale en la lista, pero sus consultas y carnet siguen disponibles si la ficha del propietario está activa; se confirma en «Supuestos».
- Propietario dado de baja: la vinculación se conserva, pero el cliente no ve mascotas hasta que se reactive.
- Si el plan recupera `portal_cliente`, los datos y vinculaciones previos reaparecen (PLA-004).
- Tres solicitudes de cita pendientes: la cuarta se rechaza (matriz de roles, AGE).
- Dos canjes simultáneos del mismo código: solo uno se vincula.

## Requisitos *(obligatorio)*

- **FR-001**: Toda operación del módulo DEBE rechazarse con función no disponible si el plan de la clínica no incluye `portal_cliente`, verificado en el servidor en cada petición (PLA-004).
- **FR-002**: El sistema DEBE verificar la propiedad de cada mascota, cita y consulta que pide un `cliente` en cada petición, y responder "no encontrado" si no es suya (RNF-SEG-003).
- **FR-003**: El sistema DEBE vincular una cuenta con un propietario mediante un código de un solo uso que caduca a los 2 días, y rechazar uno vencido, usado o inexistente con el mismo mensaje (IDA-008).
- **FR-004**: Un propietario DEBE vincularse como máximo a una cuenta, y una cuenta a propietarios de varias clínicas.
- **FR-005**: El sistema DEBE ofrecer al `clinica_admin` y a la `recepcionista` generar el código desde la ficha y enviar la invitación por correo (IDA-007).
- **FR-006**: El portal DEBE mostrar solo la clínica activa del token, sin vistas que mezclen clínicas (POR-005).
- **FR-007**: El resumen de consultas DEBE salir de una proyección propia con los cinco campos permitidos de la última versión de las consultas cerradas, nunca de la consulta completa (POR-004, matriz de roles).
- **FR-008**: Cada lectura de datos clínicos por el cliente DEBE registrarse en la auditoría de la clínica (RNF-AUD-002).
- **FR-009**: El carnet DEBE omitir lote y aplicador (POR-003); su contenido lo define la spec de vacunas (#206).
- **FR-010**: La solicitud de cancelación DEBE seguir las reglas de AGE-008 sin duplicarlas: este módulo solo expone la operación al cliente.
- **FR-011**: 401 sin token, 403 con un rol distinto de `cliente`, 404 para lo que no es suyo.

### Entidades clave

- **Vinculación**: relación entre una cuenta de cliente y una ficha de propietario de una clínica; una sola cuenta por ficha.
- **Código de vinculación**: secreto de un solo uso con caducidad, generado desde la ficha; solo se guarda su resumen.
- **Invitación**: envío del código o enlace por correo al propietario.
- **Resumen de consulta**: proyección de solo lectura de la última versión de una consulta cerrada.

## Criterios de éxito *(obligatorio)*

- **SC-001**: Con dos clínicas y dos propietarios por clínica, 0 lecturas cruzadas en todos los endpoints.
- **SC-002**: Una clínica sin `portal_cliente` recibe el rechazo en el 100 % de los endpoints del módulo.
- **SC-003**: Los cinco roles responden como dice `Matriz_roles.md`; solo `cliente` entra a las operaciones del portal.
- **SC-004**: El resumen nunca contiene anamnesis, exploración, notas ni versiones anteriores (prueba que revisa los campos de la respuesta).
- **SC-005**: De dos canjes simultáneos de un código, exactamente uno se vincula.

## Supuestos y decisiones por confirmar

1. El módulo depende de EXP (#204) para las consultas y la receta, de VAC (#206) para el carnet y de AGE (#203, ya fusionada) para las citas; su primer PR de código solo cubre vinculación y mascotas, que no dependen de nadie.
2. Las mascotas dadas de baja no se listan, pero su historial se conserva y es visible si se llega a ellas por consulta (PRO-004: la baja no borra nada).
3. La invitación por correo depende de la política de correo de NOT (#210), que aún no existe; el código manual de IDA-008 no depende de ella.
4. Se guarda solo el resumen del código (hash), nunca el código, para que un volcado de la base no lo exponga.
5. El máximo de 3 solicitudes de cita pendientes viene de la matriz de roles y se aplica en la spec de agenda, no aquí.
6. Pendiente: #155 (invitar y código) se ejecuta dentro de este módulo; se confirma con Anton que su issue pase a esta spec.
