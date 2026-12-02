# Especificación de funcionalidad: Reportes

**Rama de la funcionalidad**: `feature/209-spec-reportes`

**Creada**: 2026-12-01 · **Estado**: Borrador

**Entrada**: Issue #209 y fase 9.

**Requerimientos que cubre**: REP-001 a REP-004, RNF-DAT-005 y PLA-004.

## Escenarios de usuario y pruebas *(obligatorio)*

Regla general: los reportes son de **solo lectura**, los pide solo el `clinica_admin` por rango de fechas y muestran conteos y totales de la clínica, **nunca el contenido de un expediente**, ni mascotas ni propietarios. Todo el módulo exige que el plan incluya `reportes`; REP-002 además `ventas`, y REP-004 `ventas` e `inventario`. Los rangos se interpretan en la zona horaria de la clínica.

### Historia de usuario 1 - Reporte de citas (Prioridad: P1)

Como `clinica_admin`, quiero ver cuántas citas hubo por estado y por veterinario en un rango para saber cómo trabaja la clínica.

**Prueba independiente**: con citas en cinco estados y dos veterinarios se comprueban los conteos y los porcentajes.

**Escenarios de aceptación**:

1. **Dado** un rango, **Cuando** el `clinica_admin` pide el reporte, **Entonces** ve el total de citas, el número y el porcentaje de cada estado y el desglose por veterinario (REP-001).
2. **Dado** un veterinario elegido, **Cuando** filtra, **Entonces** todos los números corresponden solo a ese veterinario.
3. **Dado** un rango sin citas, **Cuando** pide el reporte, **Entonces** recibe ceros y no un error.
4. **Dado** una cita a las 23:30 de la zona de la clínica, **Cuando** el rango termina ese día, **Entonces** se cuenta en ese día aunque en UTC ya sea el siguiente (RNF-DAT-005).
5. **Dado** una clínica sin `reportes`, **Cuando** pide el reporte, **Entonces** la API responde función no disponible en el plan.

---

### Historia de usuario 2 - Reporte de ventas (Prioridad: P2)

Como `clinica_admin`, quiero ver cuánto se vendió por día para cuadrar con la caja.

**Escenarios de aceptación**:

1. **Dado** tickets pagados y cancelados en el rango, **Cuando** pide el reporte, **Entonces** ve el número de tickets pagados y el total, sin contar los cancelados, y el total por día (REP-002).
2. **Dado** el rango, **Cuando** se compara con la consulta de tickets pagados de FAC-008, **Entonces** el total coincide.
3. **Dado** una clínica con `reportes` pero sin `ventas`, **Cuando** pide este reporte, **Entonces** función no disponible; los demás reportes siguen disponibles.

---

### Historia de usuario 3 - Reporte de vacunas aplicadas (Prioridad: P3)

**Escenarios de aceptación**:

1. **Dado** un rango, **Cuando** pide el reporte, **Entonces** ve cuántas dosis se aplicaron de cada vacuna, sin mascotas ni propietarios (REP-003).
2. **Dado** una vacuna sin aplicaciones en el rango, **Cuando** se pide, **Entonces** aparece con cero o no aparece, según se confirme en «Supuestos».

---

### Historia de usuario 4 - Reporte de productos (Prioridad: P3)

**Escenarios de aceptación**:

1. **Dado** un rango, **Cuando** pide el reporte, **Entonces** ve la cantidad vendida de cada producto y los más vendidos primero (REP-004).
2. **Dado** productos en stock bajo, **Cuando** abre el reporte, **Entonces** la lista coincide con la de INV-007.
3. **Dado** una clínica sin `inventario`, **Cuando** pide este reporte, **Entonces** función no disponible.

### Casos límite

- Rango invertido, mayor al máximo permitido o con fechas inválidas: 422.
- Una cita que cambia de estado después de generado el reporte: el siguiente reporte la cuenta en su estado nuevo; no hay copias.
- Un `veterinario`, una `recepcionista`, un `cliente` o un `super_admin` que pide un reporte: 403.
- Un veterinario dado de baja con citas en el rango sigue apareciendo en el desglose.

## Requisitos *(obligatorio)*

- **FR-001**: Toda operación DEBE rechazarse con función no disponible si el plan no incluye `reportes`, y cada reporte DEBE exigir además las funciones que dice su requerimiento, en el servidor y en cada petición (PLA-004).
- **FR-002**: El sistema DEBE calcular cada reporte solo con conteos y totales, sin devolver datos clínicos, de mascotas ni de propietarios.
- **FR-003**: El rango DEBE interpretarse en la zona horaria de la clínica y tener un máximo configurable; fuera de él, 422 (RNF-DAT-005).
- **FR-004**: El reporte de citas DEBE incluir el total, el número y el porcentaje por estado y por veterinario, con filtro por veterinario (REP-001).
- **FR-005**: El reporte de ventas DEBE sumar solo tickets pagados, excluir cancelados y coincidir con FAC-008 (REP-002).
- **FR-006**: Los reportes de vacunas y productos DEBEN mostrar solo conteos por vacuna o producto (REP-003, REP-004).
- **FR-007**: Los reportes NO DEBEN guardar copias de sus resultados: se calculan al pedirlos desde los datos vigentes.
- **FR-008**: Solo el `clinica_admin` DEBE acceder; los demás roles, 403 (`Matriz_roles.md`).
- **FR-009**: La clínica sale solo del token; los datos de otra clínica nunca entran en un total.

### Entidades clave

- **Rango de fechas**: inicio y fin en la zona de la clínica.
- **Reporte**: respuesta de solo lectura con filas de conteos o totales; no es una entidad guardada.

## Criterios de éxito *(obligatorio)*

- **SC-001**: Con dos clínicas con datos distintos, cada total contiene solo los datos de la suya.
- **SC-002**: El total de ventas coincide con la suma de los tickets pagados del mismo rango en el 100 % de las pruebas.
- **SC-003**: Ninguna respuesta contiene un campo de expediente, de mascota ni de propietario (prueba que revisa los campos).
- **SC-004**: Los cinco roles responden como dice `Matriz_roles.md`.
- **SC-005**: Un reporte de un mes con 10 000 citas responde en menos de 3 segundos en la base de pruebas.

## Supuestos y decisiones por confirmar

1. **El módulo depende de los datos de otros**: citas (#203, fusionada), ventas (#205), vacunas (#206) e inventario (#207). Cada reporte se construye cuando existe su fuente; el de citas puede ir primero.
2. Cada reporte consulta a la fachada o a una vista de solo lectura del módulo dueño del dato, sin duplicar sus reglas; no hay tablas propias.
3. El máximo del rango se fija en 366 días; no está en los requerimientos y se confirma.
4. En el reporte de vacunas se listan solo las vacunas con aplicaciones; se confirma.
5. El umbral de 3 segundos de SC-005 es una propuesta de esta spec, no un requerimiento.
6. Sin exportación a PDF ni a hoja de cálculo: no está en los requerimientos.
