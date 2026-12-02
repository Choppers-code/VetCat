# Especificación de funcionalidad: Vacunas

**Rama**: `feature/206-spec-vacunas`  
**Creada**: 2026-12-01 · **Estado**: Borrador  
**Entrada**: Issue #206 y fase 7.  
**Requerimientos**: VAC-001 a VAC-008 (`docs/requerimientos/08_VAC_vacunas.md`), RNF-SEG-002, RNF-SEG-003, RNF-AUD-002, PLA-004 y POR-003.

## Escenarios de usuario y pruebas *(obligatorio)*

Regla general: catálogo y aplicaciones residen en el esquema de la clínica activa del JWT. Cada aplicación pertenece a una mascota activa y vacuna compatible de esa clínica. El backend aplica los permisos; la `recepcionista` solo ve el catálogo, nunca aplicaciones, cartillas o alertas. El `super_admin` no accede a datos clínicos.

### Historia de usuario 1 - Mantener el catálogo (Prioridad: P1)

Como `clinica_admin` o `veterinario`, quiero mantener el catálogo de vacunas de mi clínica.

**Prueba independiente**: crear, editar y desactivar una vacuna; verificar compatibilidad y que sus aplicaciones no cambien.

**Escenarios de aceptación**:

1. **Dado** nombre, especie e intervalo entero positivo, **Cuando** se crea o edita una vacuna, **Entonces** aparece en el catálogo de la clínica (VAC-001).
2. **Dado** una vacuna aplicada, **Cuando** se intenta borrarla o cambiar su intervalo, **Entonces** se conserva el historial y no se recalculan sus dosis; desactivarla impide nuevas aplicaciones (VAC-001).
3. **Dado** dos clínicas, **Cuando** cada una mantiene su catálogo, **Entonces** no pueden leer ni modificar los datos de la otra.

### Historia de usuario 2 - Registrar una aplicación y calcular la próxima dosis (Prioridad: P1)

Como `veterinario`, quiero registrar cada dosis y ajustar la próxima fecha sin perder el cálculo original.

**Prueba independiente**: aplicar el 10 de enero con intervalo de 365 días; comprobar suma exacta de días, conservar el cálculo tras un ajuste y rechazar un ajuste inválido. El cálculo es prioridad 5 de pruebas del proyecto.

**Escenarios de aceptación**:

1. **Dado** una mascota activa y vacuna activa compatible, **Cuando** se registra fecha de aplicación no futura, **Entonces** se guarda en la cartilla; lote y observaciones son opcionales (VAC-002).
2. **Dado** intervalo de 365 días, **Cuando** se calcula la próxima dosis, **Entonces** es la fecha de aplicación más exactamente 365 días (VAC-003).
3. **Dado** un ajuste manual posterior a la aplicación, **Cuando** el veterinario lo guarda, **Entonces** es la fecha efectiva, se conserva la calculada y queda marcado como manual; fecha igual o anterior se rechaza con 422 (VAC-004).
4. **Dado** varias dosis de una vacuna, **Cuando** se determina la vigente, **Entonces** es la de aplicación más reciente; una corrección conserva versión previa, autor y fecha según EXP-006, y dos correcciones desde la misma versión producen un solo éxito y un 409.

### Historia de usuario 3 - Consultar cartilla y alertas (Prioridad: P1)

Como `veterinario` o `clinica_admin`, quiero consultar el historial y dar seguimiento a las dosis.

**Escenarios de aceptación**:

1. La cartilla lista vacuna, fecha, lote, veterinario y próxima dosis en orden inverso, agrupada por vacuna; sus lecturas quedan auditadas (VAC-005, RNF-AUD-002).
2. Las alertas separan vencidas y próximas dentro de 30 días configurables, ordenan por fecha efectiva y muestran solo mascotas activas y la dosis vigente (VAC-007).
3. Una nueva dosis reemplaza la alerta anterior de esa vacuna; el historial no se borra. El veterinario solo consulta la clínica activa.

### Historia de usuario 4 - Consultar el catálogo desde recepción (Prioridad: P2)

Como `recepcionista`, quiero saber qué vacunas ofrece la clínica, sin acceder a datos clínicos.

**Escenarios de aceptación**:

1. El catálogo muestra nombre y especie; existencia solo si hay producto ligado y el plan incluye `inventario` (VAC-008).
2. Intentar mantener el catálogo, registrar una aplicación, abrir cartilla o consultar alertas responde 403.
3. Una notificación relacionada con vacunas no incluye datos clínicos, de mascotas ni de propietarios.

### Matriz de roles

| Acción | `super_admin` | `clinica_admin` | `veterinario` | `recepcionista` | `cliente` |
|---|---:|---:|---:|---:|---:|
| Mantener catálogo | — | Sí | Sí | — | — |
| Consultar catálogo | — | Sí | Sí | Sí | — |
| Aplicar o corregir | — | — | Sí | — | — |
| Cartilla | — | Sí | Sí | — | Solo propias, por POR-003 |
| Alertas | — | Sí | Sí | — | — |

El `cliente` obtiene solo la proyección de POR-003, con `portal_cliente` y verificación de propiedad en cada petición; no usa endpoints VAC.

### Casos límite

- Intervalo cero, negativo o fraccionario; fecha futura; ajuste manual igual o anterior a la aplicación: 422.
- Mascota inactiva o vacuna incompatible/inactiva: no se registra una dosis. Mascotas inactivas no aparecen en alertas; su cartilla se conserva.
- Año bisiesto: sumar días calendario, no meses ni años. Dosis del mismo día: ambas se conservan; la registrada más recientemente es la vigente.
- Identificador de otra clínica: 404. La clínica nunca se acepta del cuerpo, parámetro o encabezado.
- Notificación de vacuna: sin nombre, identificador o dato clínico que permita identificar mascota, propietario o tratamiento.

## Requisitos *(obligatorio)*

- **FR-001**: Catálogo por clínica; `clinica_admin` y `veterinario` mantienen nombre, especie e intervalo positivo (VAC-001).
- **FR-002**: Vacuna aplicada no se borra; desactivarla impide nuevas dosis. Cambiar intervalo no altera dosis guardadas (VAC-001).
- **FR-003**: Solo `veterinario` aplica/corrige dosis de mascota activa y especie compatible; fecha no futura; lote y observaciones opcionales (VAC-002).
- **FR-004**: Próxima dosis calculada = fecha de aplicación + intervalo en días. Ajuste posterior a aplicación conserva cálculo original y marca el valor manual (VAC-003, VAC-004).
- **FR-005**: Correcciones preservan versiones anteriores según EXP-006; una corrección sobre versión obsoleta responde 409.
- **FR-006**: Cartilla para `veterinario` y `clinica_admin`, en orden inverso y agrupada; cada lectura clínica se audita (VAC-005, RNF-AUD-002).
- **FR-007**: Alertas muestran mascotas activas y la dosis vigente vencida o dentro del umbral configurable de 30 días (VAC-007).
- **FR-008**: `recepcionista` solo consulta catálogo, nombre, especie y existencia condicional; no obtiene dosis ni datos clínicos (VAC-008).
- **FR-009**: Vínculo a concepto es opcional; VAC-006 deja cargo pendiente para recepción, nunca lo cobra. Descuento de producto ocurre al emitir ticket mediante FAC/INV (VAC-006, FAC-002).
- **FR-010**: Verificar `ventas`, `inventario` y `portal_cliente` en el servidor cuando corresponda (PLA-004).
- **FR-011**: Tenant solo del JWT: 401 sin token, 403 rol no permitido, 404 recurso de otra clínica; `super_admin` no accede a datos clínicos (RNF-SEG-002/003).
- **FR-012**: No incluir datos clínicos en notificaciones; cliente solo ve POR-003 con propiedad comprobada en cada petición.

### Entidades clave

- **Catálogo**: nombre, especie, intervalo único en días, activo y concepto opcional; vive en el esquema de la clínica.
- **Aplicación**: mascota, vacuna, fecha, veterinario, lote/observaciones opcionales, cálculo, fecha efectiva y versiones de corrección.
- **Cartilla y alerta**: vistas derivadas de aplicaciones; no duplican el expediente. Una aplicación no exige consulta; FAC-002 enlaza el cargo a la consulta si aplica.

## Criterios de éxito *(obligatorio)*

- **SC-001**: Con dos clínicas, cero lecturas o escrituras cruzadas.
- **SC-002**: Los cinco roles se comportan según la matriz; recepción no accede a aplicaciones, cartillas ni alertas.
- **SC-003**: 100 % de cálculos suman exactamente el intervalo en días; ajuste conserva el original y se prueba con límites de fecha.
- **SC-004**: Cada corrección conserva autor, fecha y versión anterior; cada lectura de cartilla deja auditoría.
- **SC-005**: Alertas solo de mascota activa y dosis vigente, con umbral configurable de 30 días; notificaciones sin datos clínicos.

## Supuestos y decisiones por confirmar

1. La aplicación pertenece a mascota y catálogo; VAC-002 no exige consulta. Si hay consulta, FAC-002 relaciona el cargo sin duplicar EXP.
2. VAC-006 no define el cargo de una aplicación fuera de consulta. Antes de esa integración, FAC confirma si exige consulta o admite cargo pendiente sin ella; VAC nunca cobra.
3. La cartilla de cliente se sirve mediante POR-003, omite lote y veterinario y requiere plan `portal_cliente`.
4. Las especies son las del esquema OpenAPI: `PERRO`, `GATO`, `AVE`, `ROEDOR`, `REPTIL`, `OTRA`. Recordatorios/entrega por NOT no se especifican aquí.
