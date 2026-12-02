# Especificación de funcionalidad: Expediente clínico

**Rama de la funcionalidad**: `feature/204-spec-expediente`

**Creada**: 2026-12-01 · **Estado**: Borrador

**Entrada**: Issue #204 y épica #7 (fase 6).

**Requerimientos que cubre**: EXP-001 a EXP-009 (`docs/requerimientos/07_EXP_expediente.md`), AGE-011, RNF-AUD-002 y RNF-SEG-002.

## Escenarios de usuario y pruebas *(obligatorio)*

Regla general: toda consulta vive en la clínica activa del token. Solo el `veterinario` escribe; el `clinica_admin` lee; `recepcionista` y `super_admin` no acceden. Nada del expediente se sobrescribe ni se borra, y toda lectura queda en la auditoría de la clínica.

### Historia de usuario 1 - Abrir y capturar una consulta (Prioridad: P1)

Como `veterinario`, quiero abrir una consulta, con o sin cita, y guardarla como borrador para registrar la atención mientras ocurre.

**Prueba independiente**: se abre una consulta sin cita, se guarda dos veces y se retoma.

**Escenarios de aceptación**:

1. **Dado** una mascota activa, **Cuando** el veterinario abre una consulta sin cita, **Entonces** queda `ABIERTA`, a su nombre y sin cita (EXP-003).
2. **Dado** una cita `CONFIRMADA` de su agenda, **Cuando** inicia la consulta desde ella, **Entonces** queda ligada a la cita y a su mascota, con el motivo precargado (EXP-001).
3. **Dado** una cita `PENDIENTE` suya, **Cuando** inicia la consulta, **Entonces** la cita se confirma antes de abrirla (AGE-011).
4. **Dado** una cita que ya tiene consulta, **Cuando** se intenta abrir otra, **Entonces** 409.
5. **Dado** una cita de otro veterinario, **Cuando** intenta iniciarla, **Entonces** 403.
6. **Dado** una consulta abierta, **Cuando** guarda motivo, peso, temperatura, anamnesis, exploración, diagnóstico, tratamiento, notas o medicamentos, **Entonces** queda una versión nueva y la puede retomar (EXP-002, EXP-004).

---

### Historia de usuario 2 - Leer el historial clínico (Prioridad: P1)

Como `veterinario` o `clinica_admin`, quiero ver el historial de una mascota para conocer lo que se le ha hecho.

**Prueba independiente**: con dos clínicas, se lista el historial y se comprueba la auditoría.

**Escenarios de aceptación**:

1. **Dado** una mascota con consultas, **Cuando** se abre su historial, **Entonces** salen de la más reciente a la más antigua con fecha, veterinario, motivo y diagnóstico (EXP-007).
2. **Dado** cualquier lectura de una consulta, un historial o una versión, **Cuando** responde con datos, **Entonces** queda registrado quién, cuándo y qué (RNF-AUD-002).
3. **Dado** que la auditoría no se puede escribir, **Cuando** alguien lee, **Entonces** no recibe datos clínicos.
4. **Dado** una `recepcionista`, un `cliente` o un `super_admin`, **Cuando** piden datos clínicos aunque conozcan el identificador, **Entonces** 403 (EXP-008).
5. **Dado** una consulta de la clínica A, **Cuando** alguien de la B la pide, **Entonces** "no encontrado".

---

### Historia de usuario 3 - Cerrar la consulta (Prioridad: P1)

Como `veterinario`, quiero cerrar la consulta para dejarla como registro de la atención.

**Escenarios de aceptación**:

1. **Dado** una consulta sin diagnóstico o sin tratamiento, **Cuando** se cierra, **Entonces** 422 y sigue abierta (EXP-005).
2. **Dado** una consulta completa ligada a una cita `CONFIRMADA`, **Cuando** se cierra, **Entonces** guarda fecha de cierre y la cita pasa a `ATENDIDA` en la misma operación.
3. **Dado** una consulta sin cita, **Cuando** se cierra, **Entonces** no cambia ninguna cita.
4. **Dado** un peso capturado en la consulta más reciente, **Cuando** se cierra, **Entonces** la ficha de la mascota muestra ese peso (PRO-006).

---

### Historia de usuario 4 - Corregir con historial de versiones (Prioridad: P2)

Como `veterinario`, quiero corregir una consulta cerrada sin perder lo anterior.

**Escenarios de aceptación**:

1. **Dado** una consulta cerrada, **Cuando** cualquier veterinario de la clínica la corrige, **Entonces** se crea una versión con su autor y fecha, y las anteriores quedan intactas (EXP-006).
2. **Dado** una consulta con versiones, **Cuando** se listan, **Entonces** cada una indica qué campos cambió.
3. **Dado** dos correcciones sobre la misma versión, **Cuando** llegan a la vez, **Entonces** solo una se guarda y la otra recibe 409.
4. **Dado** un intento de modificar o borrar una versión directamente en la base, **Entonces** la base lo rechaza.

---

### Historia de usuario 5 - Descargar la receta en PDF (Prioridad: P3)

Como `veterinario`, quiero descargar la receta de una consulta cerrada para entregarla.

**Escenarios de aceptación**:

1. **Dado** una consulta cerrada, **Cuando** pide el PDF, **Entonces** trae nombre, dirección, teléfono y logo (si lo hay) de la clínica, mascota, fecha, veterinario y los medicamentos de la última versión, con la leyenda de que no tiene validez legal (EXP-009, CON-010).
2. **Dado** una consulta abierta, **Cuando** pide el PDF, **Entonces** 409.

La descarga por el `cliente` se especifica en el portal (#208), con la verificación de propiedad y la función `portal_cliente`.

### Casos límite

- Mascota inactiva: no admite consultas nuevas; su historial se lee y se corrige.
- Dos peticiones abren a la vez una consulta para la misma cita: solo una la crea.
- Corregir una consulta antigua no cambia el peso de la ficha si hay otra posterior con peso.
- Peso o temperatura no positivos: 422.
- Veterinario dado de baja: sus consultas y versiones conservan el autor.
- Una consulta sin medicamentos es válida; el PDF de una consulta sin medicamentos se rechaza con 422.

## Requisitos *(obligatorio)*

- **FR-001**: Solo el `veterinario` DEBE poder abrir, guardar, cerrar y corregir consultas (EXP-001 a EXP-006, EXP-008).
- **FR-002**: El sistema DEBE abrir consultas con cita (una como máximo por cita) o sin cita para una mascota activa (EXP-001, EXP-003).
- **FR-003**: El sistema DEBE guardar cada edición como una versión nueva, con autor y fecha, y la base DEBE impedir modificarlas o borrarlas (EXP-006).
- **FR-004**: El sistema DEBE rechazar una edición hecha sobre una versión que ya no es la última.
- **FR-005**: La receta DEBE guardar por medicamento nombre, dosis, frecuencia, duración e indicaciones, y versionarse con la consulta (EXP-004).
- **FR-006**: Cerrar DEBE exigir diagnóstico y tratamiento, guardar la fecha y hora y marcar `ATENDIDA` la cita ligada, sin generar cobro (EXP-005, AGE-011).
- **FR-007**: El historial y las versiones DEBEN estar disponibles solo para `veterinario` y `clinica_admin` (EXP-007, EXP-008).
- **FR-008**: Cada lectura de datos clínicos DEBE registrarse en la auditoría de la clínica en la misma transacción (RNF-AUD-002).
- **FR-009**: Las respuestas de escritura NO DEBEN devolver contenido clínico: solo identificador, estado y número de versión, para que leer pase siempre por la auditoría.
- **FR-010**: El `veterinario` DEBE poder descargar la receta de una consulta cerrada en un PDF generado al momento y no almacenado (EXP-009).
- **FR-011**: La clínica DEBE salir solo del token; 401 sin token, 403 con rol sin permiso, 404 para un identificador de otra clínica.

### Entidades clave

- **Consulta**: encuentro con una mascota. Veterinario que la abrió, cita opcional, estado `ABIERTA` o `CERRADA`, apertura y cierre.
- **Versión de consulta**: foto inmutable del contenido, numerada, con autor y fecha. Motivo, peso, temperatura, anamnesis y exploración.
- **Diagnóstico, tratamiento, nota y receta**: entidades propias de cada versión (`Decisiones_tecnicas.md` §6).
- **Registro de auditoría**: quién, cuándo, qué acción y sobre qué registro. Solo se añade.

## Criterios de éxito *(obligatorio)*

- **SC-001**: Con dos clínicas, 0 lecturas y 0 escrituras cruzadas.
- **SC-002**: Los cinco roles responden como dice `Matriz_roles.md` en todos los endpoints del módulo.
- **SC-003**: El 100 % de los intentos de modificar o borrar una versión fallan, también por SQL.
- **SC-004**: El 100 % de las lecturas de datos clínicos tienen su registro de auditoría.
- **SC-005**: De dos ediciones simultáneas sobre la misma versión, exactamente una se guarda.

## Supuestos y decisiones por confirmar

1. Cada guardado, también en borrador, crea una versión: cumple a la vez EXP-002, EXP-006 y `Decisiones_tecnicas.md` §6 sin un borrador mutable aparte.
2. Cualquier `veterinario` de la clínica puede continuar una consulta abierta, igual que corregir una cerrada. Los requerimientos no lo dicen.
3. El `clinica_admin` no descarga la receta: la matriz de roles no se lo concede.
4. La consulta de la auditoría (RNF-AUD-003) se especifica aparte; aquí solo se escribe.
5. El peso pasa a la ficha de la mascota al cerrar o corregir, no con cada borrador.
6. La referencia entre cita y consulta de AGE-011 se resuelve con el identificador de cita guardado en la consulta.
7. Sin adjuntos ni fotografías (retirado del alcance).
