# Plan de implementación: Expediente clínico

**Rama**: `feature/204-spec-expediente` | **Fecha**: 2026-12-01 | **Especificación**: [spec.md](spec.md)

## Resumen

Módulo `com.vetcat.expediente` en el esquema de cada clínica. La consulta es una cabecera y su contenido son versiones que solo se añaden; la base impide cambiarlas. Toda lectura escribe auditoría en la misma transacción.

## Contexto técnico

- Java 25, Spring Boot 4.1, Spring Data JPA (unidad `tenant`), `@PreAuthorize`, Flyway.
- Migración `tenant/V5` (la siguiente libre al escribir esto; se confirma al abrir el PR).
- Pruebas: JUnit 6 + Testcontainers contra PostgreSQL real, con dos clínicas.

## Verificación de la constitución

| Principio | Cumple | Cómo |
|---|---|---|
| I. Los requerimientos mandan | Sí | EXP-001 a EXP-009 citados; lo no escrito va como supuesto |
| II. Aislamiento entre clínicas | Sí | Tablas en el esquema de la clínica; prueba de dos clínicas por endpoint |
| III. El backend autoriza | Sí | `@PreAuthorize` por operación |
| IV. Pruebas primero | Sí | Aislamiento, autorización e integridad antes de la lógica en `tasks.md` |
| V. Contrato antes que código | Sí | Contrato en el PR 1 |
| VI. Cambios pequeños | Sí | Seis PR de 400 líneas o menos |
| VII. Nada nuevo sin decidirlo | Pendiente | El PR 6 necesita elegir la librería de PDF (`Tecnologias_y_patrones.md` §6) |

## Modelo de datos (`tenant/V5`)

| Tabla | Columnas principales | Reglas |
|---|---|---|
| `consulta` | `mascota_id`, `cita_id` opcional, `veterinario_keycloak_id`, `estado`, `abierta_en`, `cerrada_en` | `cita_id` único; `estado` `varchar` con CHECK; cerrada exige `cerrada_en` |
| `consulta_version` | `consulta_id`, `numero`, `autor_keycloak_id`, `creada_en`, `motivo`, `peso_kg`, `temperatura_c`, `anamnesis`, `exploracion` | único (`consulta_id`, `numero`); peso y temperatura positivos |
| `diagnostico`, `tratamiento`, `nota` | `version_id`, `texto` | texto no vacío |
| `receta_medicamento` | `version_id`, `orden`, `nombre`, `dosis`, `frecuencia`, `duracion`, `indicaciones` | nombre, dosis, frecuencia y duración no vacíos |
| `auditoria` | `actor_keycloak_id`, `ocurrida_en`, `accion`, `entidad`, `entidad_id` | solo inserción |

- **Inmutabilidad.** Un trigger `BEFORE UPDATE OR DELETE` en `consulta_version`, sus tablas hijas y `auditoria` rechaza el cambio, como el de `mascota` en `tenant/V1`.
- **Autor estable.** Consulta, versión y auditoría guardan el `keycloak_id`: `cita.veterinario_id` apunta a `catalogo.usuario_clinica`, cuyas filas se borran al quitar un rol. La cita ajena se comprueba traduciendo ese identificador por la fachada del catálogo.
- **Auditoría por esquema** (`Decisiones_tecnicas.md`). La tabla es genérica para que caja e inventario la reutilicen; se confirma con arquitectura antes del PR 1.

## Contrato (resumen)

Bajo `/api/v1`, con el sobre uniforme y paginado `page` y `size`.

| Método y ruta | Roles | Resultado |
|---|---|---|
| `POST /consultas` (`citaId` o `mascotaId`) | `veterinario` | 201; 403 cita ajena; 404 de otra clínica o mascota inactiva; 409 cita con consulta o en estado no válido |
| `PUT /consultas/{id}` (`versionBase` y contenido) | `veterinario` | 200 con la versión nueva; 409 si `versionBase` no es la última |
| `POST /consultas/{id}/cerrar` | `veterinario` | 200; 422 sin diagnóstico o tratamiento; 409 ya cerrada |
| `GET /consultas/{id}` | `veterinario`, `clinica_admin` | última versión; auditada |
| `GET /mascotas/{id}/consultas` | `veterinario`, `clinica_admin` | historial en orden inverso; auditado |
| `GET /consultas/{id}/versiones` y `/{numero}` | `veterinario`, `clinica_admin` | autor, fecha y campos cambiados; auditadas |
| `GET /consultas/{id}/receta.pdf` | `veterinario` | PDF; 409 abierta; 422 sin medicamentos |

## Decisiones de diseño

- **Concurrencia.** Guardar bloquea la fila de `consulta` (`FOR UPDATE`), compara `versionBase` y añade la versión. El único (`consulta_id`, `numero`) respalda la regla.
- **Una consulta por cita.** Lo impide el único de `cita_id`; la violación se responde con 409, sin `SELECT` previo.
- **Fronteras de módulo.** El expediente usa fachadas: `MascotaFachada` (mascota activa y peso) y una fachada de `citas` para leer, confirmar y marcar `ATENDIDA`. No toca repositorios ajenos.
- **Peso.** Al cerrar o corregir, la ficha se actualiza solo si la consulta es la más reciente que trae peso.
- **Auditoría.** El servicio de lectura inserta el registro en la transacción que lee: si falla, no hay respuesta.

## Dependencias

| Necesita | De quién | Bloquea |
|---|---|---|
| Fachada de citas y transiciones `CONFIRMADA` y `ATENDIDA` (#188) | agenda | PR 2 (parte con cita) y PR 5 |
| Confirmar la tabla de auditoría genérica | arquitectura | PR 1 |
| Librería de PDF | arquitectura | PR 6 |
| Datos de la clínica y logo (CON-001, CON-010) | configuración | PR 6 |

## Plan de PR (400 líneas efectivas o menos cada uno)

| PR | Contenido | Historia |
|---|---|---|
| 1 | Contrato OpenAPI, `tenant/V5` y pruebas del esquema | Base |
| 2 | Abrir y guardar consultas | US1 |
| 3 | Leer consulta e historial, con auditoría | US2 |
| 4 | Versiones y corrección | US4 |
| 5 | Cierre, peso y cita atendida | US3 |
| 6 | Receta en PDF | US5 |

## Seguimiento de complejidad

| Violación | Por qué es necesaria | Alternativa más simple descartada porque |
|---|---|---|
| Triggers de inmutabilidad | SC-003: el rechazo debe sostenerse aunque falle la aplicación | Validar solo en el servicio deja abierto el cambio directo |
