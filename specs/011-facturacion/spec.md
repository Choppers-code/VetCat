# Especificación de funcionalidad: Facturación y caja

**Rama de la funcionalidad**: `feature/205-spec-facturacion`

**Creada**: 2026-12-02 · **Estado**: Borrador

**Entrada**: Issue #205 y fase 9.

**Requerimientos que cubre**: FAC-001 a FAC-010, PLA-004 y RNF-DAT-003.

## Escenarios de usuario y pruebas *(obligatorio)*

Regla general: `ventas` es opcional por clínica y se verifica en el servidor en cada petición. `turno_caja` requiere `ventas` y también se verifica en cada petición de caja. La clínica activa se obtiene del token. El ticket es un comprobante interno, no una factura fiscal; solo se cobra en efectivo.

### Historia de usuario 1 - Mantener conceptos y preparar un ticket (Prioridad: P1)

Como `clinica_admin`, quiero mantener conceptos con precio y como `recepcionista` quiero preparar un ticket para cobrar los productos o servicios de la clínica.

**Prueba independiente**: se crea un concepto y se prepara un ticket de mostrador; se comprueba que sus importes usan el precio vigente.

**Escenarios de aceptación**:

1. **Dado** un plan con `ventas`, **Cuando** `clinica_admin` crea, edita o desactiva un concepto de servicio o producto, **Entonces** se conserva nombre, tipo y precio no negativo de dos decimales (FAC-001).
2. **Dado** un concepto con tickets emitidos, **Cuando** se cambia su precio, **Entonces** esos tickets conservan el precio unitario vendido; el concepto no se borra, se desactiva.
3. **Dado** uno o más conceptos activos, **Cuando** `recepcionista` o `clinica_admin` crea un ticket, **Entonces** queda `BORRADOR` con líneas, subtotales y total; puede ligarse opcionalmente a propietario y consulta (FAC-002).
4. **Dado** un ticket ligado a consulta, **Cuando** recepción lo prepara, **Entonces** solo ve los conceptos anotados para cobro, no datos clínicos adicionales.
5. **Dado** un `BORRADOR`, **Cuando** se modifica o descarta, **Entonces** no tiene folio y no cambia ningún ticket emitido.
6. **Dado** cualquier importe del catálogo, línea, ticket, pago o caja, **Cuando** se persiste o calcula, **Entonces** usa `NUMERIC(12,2)` y nunca coma flotante (RNF-DAT-003).

### Historia de usuario 2 - Emitir, cobrar y consultar tickets (Prioridad: P1)

Como `recepcionista`, quiero emitir un ticket con folio y cobrarlo en efectivo para entregar un comprobante interno y cuadrar las ventas.

**Prueba independiente**: se emiten tickets concurrentemente, se paga uno, se descarga y se consulta el comprobante.

**Escenarios de aceptación**:

1. **Dado** un `BORRADOR` con al menos una línea, **Cuando** `recepcionista` o `clinica_admin` lo emite, **Entonces** pasa a `EMITIDO` y recibe el siguiente folio consecutivo de su clínica (FAC-003).
2. **Dado** emisiones concurrentes, **Cuando** se completan, **Entonces** no hay folios duplicados ni huecos; si una emisión falla, no consume folio.
3. **Dado** un ticket emitido, **Cuando** se intenta editarlo o emitirlo sin líneas, **Entonces** se rechaza y conserva su estado.
4. **Dado** un ticket `EMITIDO`, **Cuando** la recepción registra efectivo igual o mayor al total, **Entonces** se guarda el pago total, calcula el cambio y el ticket pasa a `PAGADO`; no admite pago parcial ni otro medio (FAC-004).
5. **Dado** una clínica con `turno_caja`, **Cuando** se registra un pago, **Entonces** queda asociado al turno abierto; sin turno abierto el pago se rechaza.
6. **Dado** un ticket `EMITIDO` o `PAGADO`, **Cuando** personal autorizado lo descarga, **Entonces** el comprobante incluye clínica, folio, fecha, líneas, total y pago si existe, además de “Comprobante interno, no es factura”; un cancelado se marca como tal (FAC-005).
7. **Dado** tickets de una clínica, **Cuando** recepción o `clinica_admin` filtra por fecha, folio, estado o propietario, **Entonces** obtiene los resultados y el total del periodo sin contar cancelados (FAC-008).

### Historia de usuario 3 - Cancelar con control y auditoría (Prioridad: P1)

Como `clinica_admin`, quiero cancelar un ticket con motivo para corregir una operación sin perder su folio ni su trazabilidad.

**Prueba independiente**: se cancelan tickets emitidos y pagados, se comprueba la auditoría y se intenta cancelar con otro rol y desde un turno cerrado.

**Escenarios de aceptación**:

1. **Dado** un ticket `EMITIDO` o `PAGADO` que no pertenece a un turno cerrado, **Cuando** `clinica_admin` lo cancela con motivo, **Entonces** pasa a `CANCELADO`, conserva su folio y la acción queda auditada (FAC-006).
2. **Dado** una solicitud de cancelación sin motivo o de una `recepcionista`, **Cuando** se intenta cancelar, **Entonces** se rechaza; la recepción no puede cancelar.
3. **Dado** un ticket ligado a un turno cerrado, **Cuando** se intenta cancelar, **Entonces** se rechaza indicando que el turno está cerrado (FAC-007).
4. **Dado** que el ticket descontó existencias, **Cuando** se cancela, **Entonces** la integración de inventario devuelve las cantidades una sola vez (INV-005).

### Historia de usuario 4 - Abrir, cerrar y arquear caja (Prioridad: P2)

Como `recepcionista`, quiero abrir y cerrar mi turno de caja con arqueo para comparar el efectivo contado con los pagos registrados.

**Prueba independiente**: se abre un turno con fondo, se asocian pagos, se cierra con efectivo contado y se verifica el esperado, la diferencia y el autor.

**Escenarios de aceptación**:

1. **Dado** una clínica con `ventas` y `turno_caja`, **Cuando** la recepción abre un turno con fondo inicial, **Entonces** se registran fecha, hora y responsable; no puede tener dos turnos abiertos a la vez (FAC-009).
2. **Dado** que `turno_caja` está activo, **Cuando** se intenta registrar un pago sin turno abierto, **Entonces** se rechaza.
3. **Dado** un turno abierto, **Cuando** la recepción lo cierra indicando el efectivo contado, **Entonces** se registra el esperado (fondo más pagos del turno), la diferencia y quién cerró (FAC-010).
4. **Dado** un turno cerrado, **Cuando** se intenta reabrirlo o cambiar su arqueo, **Entonces** se rechaza.
5. **Dado** los turnos de una clínica, **Cuando** `clinica_admin` consulta, **Entonces** ve turnos y diferencias, pero no puede abrirlos ni cerrarlos.

### Casos límite

- Dos clínicas con distinto catálogo y secuencia no comparten datos ni folios; un identificador ajeno a la clínica activa no revela datos.
- Sin `ventas`, toda petición del módulo se rechaza aunque la interfaz o el token pidan la operación. Sin `turno_caja`, los tickets pueden cobrarse sin turno.
- Una emisión concurrente que falla por validación o transacción no consume número; un ticket cancelado conserva su folio.
- Un importe menor que cero, de más de dos decimales o que excede `NUMERIC(12,2)` se rechaza.
- Efectivo recibido menor que el total, ticket vacío, transición inválida y turno cerrado producen error y no dejan cambios parciales.
- La política de devolución de efectivo por cancelar un ticket pagado no está definida en FAC; esta funcionalidad no agrega un flujo de reembolso.

## Requisitos *(obligatorio)*

### Requisitos funcionales

- **FR-001**: El servidor DEBE verificar `ventas` en cada petición del módulo; las operaciones de caja DEBEN verificar también `turno_caja` en cada petición (PLA-004).
- **FR-002**: El sistema DEBE mantener conceptos de servicio o producto con precio no negativo, conservar precios históricos en tickets emitidos y desactivar conceptos con ventas en vez de borrarlos (FAC-001).
- **FR-003**: El sistema DEBE crear tickets editables y descartables en `BORRADOR`, sin folio y con al menos una línea para emitir; el ticket puede asociarse opcionalmente a propietario y consulta (FAC-002, FAC-003).
- **FR-004**: El dinero DEBE persistirse y calcularse con `NUMERIC(12,2)`; se prohíbe coma flotante (RNF-DAT-003).
- **FR-005**: Emitir DEBE cambiar `BORRADOR` a `EMITIDO`, asignar folio consecutivo sin huecos por clínica, impedir la edición posterior y revertir folio y estado si la operación falla (FAC-003).
- **FR-006**: Solo se DEBE aceptar pago total en efectivo para un ticket `EMITIDO`; se calcula cambio y se cambia a `PAGADO`; el pago se asocia a turno abierto cuando `turno_caja` está habilitado (FAC-004, FAC-009).
- **FR-007**: El comprobante DEBE incluir los datos definidos en FAC-005, indicar que no es factura y mostrar cancelación si aplica (FAC-005).
- **FR-008**: La consulta DEBE permitir filtros de FAC-008 y excluir cancelados del total del periodo.
- **FR-009**: Solo `clinica_admin` DEBE cancelar con motivo y auditoría; se conserva el folio, se rechaza la cancelación de turnos cerrados y se devuelve inventario cuando aplique (FAC-006, FAC-007, INV-005).
- **FR-010**: `recepcionista` DEBE poder abrir y cerrar su turno con fondo y arqueo; el sistema guarda efectivo esperado, contado, diferencia y responsables, y `clinica_admin` solo consulta (FAC-009, FAC-010).
- **FR-011**: Los datos y folios DEBEN quedar aislados en el esquema de la clínica activa; el tenant procede solo del token firmado.

### Entidades clave

- **Concepto**: servicio o producto activo de una clínica, con tipo y precio vigente.
- **Ticket**: comprobante interno con estado, folio opcional hasta emitir, líneas, totales y asociaciones opcionales.
- **Línea de ticket**: concepto vendido, cantidad y precio capturado para esa venta.
- **Pago**: efectivo recibido, cambio y turno asociado cuando aplica.
- **Turno de caja**: apertura, fondo, pagos asociados, cierre, efectivo contado, esperado, diferencia y responsables.
- **Auditoría de cancelación**: ticket, motivo, autor y fecha; el folio y el historial se conservan.

## Criterios de éxito *(obligatorio)*

### Resultados medibles

- **SC-001**: El 100 % de importes de conceptos, tickets, pagos y caja usa `NUMERIC(12,2)`; ninguna operación monetaria emplea coma flotante.
- **SC-002**: En una prueba de al menos 50 emisiones concurrentes exitosas, cada ticket recibe un folio único y la secuencia queda continua; las fallidas no consumen folio.
- **SC-003**: En el 100 % de pruebas de cancelación, solo `clinica_admin` con motivo cancela, queda auditoría y el folio se conserva.
- **SC-004**: El 100 % de peticiones con función ausente se rechaza en el servidor; cada petición de caja comprueba `ventas` y `turno_caja`.
- **SC-005**: El arqueo coincide en el 100 % de los casos de prueba con fondo más pagos, efectivo contado y diferencia calculada.

## Supuestos

- El punto de venta y caja solo aparecen para la clínica con la función correspondiente; la app/consola no es fuente de autorización.
- El ticket es comprobante interno, no fiscal; no se incluyen CFDI, pagos en línea ni medios distintos de efectivo.
- El folio se conserva incluso tras cancelar. Conceptos vendidos y tickets emitidos no se borran.
- No se introduce un reembolso de efectivo no descrito por FAC; el alcance de cancelación es estado, motivo, auditoría y devolución de inventario cuando aplique.
- No se declara dependencia formal de otro issue. Se reutilizan el tenant, roles y verificador de planes existentes; la integración de existencias se coordina con INV (#207).
