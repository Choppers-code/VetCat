# Especificación de funcionalidad: Inventario

**Rama de la funcionalidad**: `feature/207-spec-inventario`

**Creada**: 2026-12-01 · **Estado**: Borrador

**Entrada**: Issue #207 y fase 9.

**Requerimientos que cubre**: INV-001 a INV-010, VAC-006 (el descuento de la vacuna), FAC-001, FAC-003 y FAC-006 en lo que tocan al stock, y PLA-004.

## Escenarios de usuario y pruebas *(obligatorio)*

Regla general: el inventario es **opcional por clínica** y exige que el plan incluya `inventario` y, por requisito, `ventas`. Con la función apagada, los productos del catálogo son solo conceptos con precio, sin stock. El stock sube al registrar entradas y baja solo al emitir un ticket; nadie lo descuenta a mano. Lo administra el `clinica_admin`; la `recepcionista` solo registra entradas.

### Historia de usuario 1 - Controlar un producto y registrar entradas (Prioridad: P1)

Como `clinica_admin`, quiero marcar un producto como controlado y registrar sus entradas para saber cuánto tengo.

**Prueba independiente**: se marca un producto, se registran dos entradas con caducidades distintas y se comprueba el stock.

**Escenarios de aceptación**:

1. **Dado** un producto del catálogo, **Cuando** el `clinica_admin` lo marca como controlado con unidad, mínimo y si caduca, **Entonces** queda con stock cero (INV-001).
2. **Dado** un servicio, **Cuando** se intenta controlarlo, **Entonces** 422.
3. **Dado** un producto controlado con caducidad, **Cuando** se registra una entrada sin fecha o con fecha pasada, **Entonces** 422 (INV-002).
4. **Dado** un producto sin caducidad, **Cuando** se registra una entrada, **Entonces** no pide fecha.
5. **Dado** una entrada válida, **Cuando** la registra el `clinica_admin` o la `recepcionista`, **Entonces** suma al stock, conserva su fecha de caducidad y su cantidad restante, y queda el movimiento con fecha, autor y cantidad.
6. **Dado** una cantidad cero, negativa o fraccionaria, **Cuando** se registra, **Entonces** 422.
7. **Dado** una clínica sin `inventario`, **Cuando** se llama a cualquier operación del módulo, **Entonces** la API responde función no disponible en el plan.

---

### Historia de usuario 2 - Descontar y devolver con el ticket (Prioridad: P1)

Como recepción, quiero que el stock baje al emitir un ticket y vuelva al cancelarlo, sin capturar nada más.

**Prueba independiente**: se emite un ticket con dos entradas de distinta caducidad, se cancela y se comprueba que el stock vuelve.

**Escenarios de aceptación**:

1. **Dado** un ticket con productos controlados, **Cuando** se emite, **Entonces** se resta de cada producto, empezando por las entradas que caducan antes, y quedan los movimientos (INV-003).
2. **Dado** una vacuna ligada a un producto, **Cuando** se emite el ticket que la incluye, **Entonces** se descuenta una unidad (VAC-006).
3. **Dado** un ticket en `BORRADOR`, **Cuando** se guarda, **Entonces** no descuenta.
4. **Dado** un ticket que pide más que el stock vigente, **Cuando** se intenta emitir, **Entonces** se rechaza e informa la existencia disponible, y no se descuenta nada (INV-004).
5. **Dado** que solo quedan existencias caducadas, **Cuando** se emite, **Entonces** se trata como sin existencias.
6. **Dado** dos emisiones simultáneas que juntas superan el stock, **Cuando** llegan a la vez, **Entonces** una se emite y la otra se rechaza; el stock nunca queda negativo.
7. **Dado** un ticket que descontó, **Cuando** se cancela, **Entonces** cada cantidad vuelve a las entradas de las que salió; cancelar dos veces no devuelve dos veces (INV-005).
8. **Dado** que la emisión falla a medias, **Cuando** se revisa, **Entonces** no hay descuentos parciales: ocurre todo o nada.

---

### Historia de usuario 3 - Ajustar y consultar (Prioridad: P2)

Como `clinica_admin`, quiero ajustar el stock con un motivo y ver el historial de cada producto.

**Escenarios de aceptación**:

1. **Dado** un producto, **Cuando** el `clinica_admin` ajusta la cantidad con un motivo (merma, caducidad, conteo físico u otro), **Entonces** se guarda como movimiento y queda en la auditoría (INV-006).
2. **Dado** un ajuste sin motivo, **Cuando** se envía, **Entonces** 422.
3. **Dado** un producto, **Cuando** el `clinica_admin` consulta su historial, **Entonces** ve entradas, ventas, devoluciones y ajustes con fecha, cantidad, autor y saldo, y el último saldo coincide con el stock actual (INV-009).

---

### Historia de usuario 4 - Alertas (Prioridad: P2)

Como `clinica_admin`, quiero ver qué se acaba y qué caduca.

**Escenarios de aceptación**:

1. **Dado** un producto con stock igual o menor que su mínimo, **Cuando** el `clinica_admin` abre las alertas, **Entonces** aparece con existencia y mínimo, y sale cuando una entrada supera el mínimo (INV-007).
2. **Dado** entradas con existencias que caducan en 30 días o menos, o ya caducadas, **Cuando** abre las caducidades, **Entonces** las ve ordenadas por la fecha más próxima, con las caducadas separadas y los días restantes o de retraso (INV-008).
3. **Dado** una entrada caducada, **Cuando** el `clinica_admin` la retira, **Entonces** sale del stock vigente y se registra como merma con un ajuste.

---

### Historia de usuario 5 - Apagar y volver a encender (Prioridad: P3)

**Escenarios de aceptación**:

1. **Dado** que la clínica deja de tener `inventario` o `ventas`, **Cuando** se emite un ticket, **Entonces** no descuenta ni exige existencias, y el stock y los movimientos se conservan (INV-010).
2. **Dado** que se vuelve a encender, **Cuando** el `clinica_admin` entra, **Entonces** puede revisar y ajustar el stock, que pudo cambiar mientras estuvo apagado.

### Casos límite

- Producto desactivado en el catálogo con existencias: se conservan y se ven en el historial.
- Mismo producto con varias entradas de la misma caducidad: se descuentan por antigüedad de la entrada.
- Un ajuste no puede dejar el stock negativo.
- Cambio de unidad de un producto con movimientos: no se permite.
- Un `cliente` o un `veterinario` que llama a cualquier endpoint del módulo: 403.

## Requisitos *(obligatorio)*

- **FR-001**: Toda operación DEBE rechazarse con función no disponible si el plan de la clínica no incluye `inventario`, verificado en el servidor en cada petición (PLA-004).
- **FR-002**: El sistema DEBE guardar por producto controlado la unidad, el mínimo y si caduca; los servicios no llevan stock (INV-001).
- **FR-003**: Cada entrada DEBE guardar cantidad entera mayor que cero, su fecha de caducidad si el producto la tiene (no pasada), autor, fecha y cantidad restante (INV-002).
- **FR-004**: El descuento DEBE ocurrir en la misma transacción que la emisión del ticket y salir de las entradas que caducan antes (INV-003).
- **FR-005**: El stock NUNCA DEBE quedar negativo, ni con emisiones simultáneas; la base lo impide con una restricción, no solo la aplicación (INV-004).
- **FR-006**: Cancelar un ticket DEBE devolver las cantidades a las entradas de origen, una sola vez (INV-005).
- **FR-007**: Todo cambio de existencias DEBE ser un movimiento que solo se añade, con saldo; los ajustes exigen motivo y quedan en la auditoría (INV-006, INV-009).
- **FR-008**: El sistema DEBE ofrecer las listas de stock bajo y de caducidades al `clinica_admin` (INV-007, INV-008).
- **FR-009**: Apagar la función DEBE conservar el stock y los movimientos y dejar de descontar (INV-010).
- **FR-010**: Solo el `clinica_admin` administra productos, ajustes, alertas e historial; la `recepcionista` solo registra entradas; los demás roles, 403 (`Matriz_roles.md`).
- **FR-011**: La clínica sale solo del token; un identificador de otra clínica responde 404.

### Entidades clave

- **Producto controlado**: producto del catálogo (FAC-001) con unidad, mínimo y marca de caducidad.
- **Entrada de stock**: lote recibido, con su caducidad y su cantidad restante.
- **Movimiento**: cambio de existencias (entrada, venta, devolución o ajuste) con cantidad, autor, fecha y saldo; solo se añade.

## Criterios de éxito *(obligatorio)*

- **SC-001**: Con dos clínicas, 0 lecturas y 0 escrituras cruzadas.
- **SC-002**: Con 50 emisiones simultáneas sobre un stock de 10, el stock final es 0 y nunca negativo.
- **SC-003**: El saldo del último movimiento coincide con el stock actual en el 100 % de los productos de la prueba.
- **SC-004**: Los cinco roles responden como dice `Matriz_roles.md` en todos los endpoints.
- **SC-005**: Una emisión que falla no deja ningún descuento.

## Supuestos y decisiones por confirmar

1. **Depende de FAC (#205, de Tony)**: el catálogo de conceptos y la emisión y cancelación de tickets son suyos. Los primeros PR (productos, entradas, ajustes, alertas) no dependen de él; el descuento y la devolución sí, y se hacen después de que exista FAC.
2. El descuento y la devolución se exponen como una interfaz que FAC invoca dentro de su transacción, no como llamadas HTTP entre módulos, para que un módulo no dependa del otro en el orden de fusión.
3. El producto ligado a una vacuna (VAC-006) se resuelve en la spec de vacunas (#206, de Tony); aquí solo se descuenta lo que el ticket ya trae.
4. Se cuenta el stock vigente como la suma de las entradas no caducadas con existencias; así se evita dos fuentes de verdad.
5. Una entrada caducada se retira con un ajuste manual del `clinica_admin` (INV-008); no se retira sola.
6. Una `recepcionista` ve la existencia en el catálogo (matriz de roles, vacunas), pero no el historial ni las alertas.
