# Plan de implementación: Notificaciones

**Issue**: #210 · **Fecha**: 2026-12-02 · **Especificación**: [spec.md](spec.md)

## Resumen

Implementar la bandeja como fuente de verdad por usuario y clínica, con retención de 90 días; registrar tokens de dispositivo en inicio de sesión y retirarlos al cerrar sesión; enviar push a través de un adaptador Firebase. Los jobs reciben el tenant explícitamente. Solo los recordatorios NOT-006 y NOT-007 consultan la función de plan `recordatorios`.

## Contexto técnico

- Backend: Java 25, Spring Boot 4.1, PostgreSQL 17 y capas `controller → service → repository`.
- App: Flutter Android para `cliente` y `veterinario`; UI coordinada con el área 4.
- Persistencia: avisos por clínica en el esquema tenant; token ligado a usuario/dispositivo conforme a la decisión de catálogo y pertenencia multi-clínica.
- Push: Firebase Cloud Messaging detrás de un adaptador; credenciales como secreto de infraestructura, nunca en el repo.
- Pruebas: JUnit 6 y Testcontainers 2 contra PostgreSQL; pruebas de app para registrar y retirar el token.
- Autorización: `@PreAuthorize`, clínica del token y validación de pertenencia; validar de nuevo el recurso al abrir un aviso.
- Jobs: entrada explícita con tenant validado y transacción resuelta para esa clínica. No leer, heredar ni guardar tenant en `ThreadLocal` o campo singleton.
- Privacidad: persistir el aviso primero; el intento de push va separado y su error no revierte la transacción de bandeja. Texto y payload sin datos clínicos.
- Retención: consulta excluye vencidos y tarea de limpieza elimina filas de más de 90 días en cada tenant.

## Verificación de la constitución

| Principio | Cumple | Cómo |
|---|---|---|
| I. Los requerimientos mandan | Sí | NOT-001 a NOT-009 trazados en spec.md |
| II. Aislamiento entre clínicas | Sí | Tenant validado y pruebas con dos clínicas; los jobs lo reciben explícitamente |
| III. El backend autoriza | Sí | Rol, pertenencia y recurso verificados en servidor |
| IV. Pruebas primero | Sí | Aislamiento, autorización, privacidad y fallo de push antes de la lógica |
| V. Contrato antes que código | Sí | Contrato del módulo se prepara en su PR de implementación; no se toca OpenAPI en este PR de especificación |
| VI. Cambios pequeños | Sí | Este PR solo contiene Markdown en esta carpeta y no excede 400 líneas |
| VII. Nada nuevo sin decidirlo | Sí | Reutiliza adaptador, eventos y stack aprobados por ADR-0008 |

## Secuencia de implementación

1. **Base y contrato**: definir almacenamiento por tenant, retención y operaciones de bandeja; pruebas de aislamiento y autorización. Este PR actual no modifica contratos ni código.
2. **Bandeja y avisos de dominio**: NOT-001 a NOT-005, con textos generales y enlaces internos autorizados.
3. **Push y dispositivos**: adapter Firebase, persistencia de avisos independiente del envío, registro con permiso y eliminación al cerrar sesión; pruebas de contenido y fallo.
4. **Jobs de recordatorios**: NOT-006 y NOT-007, tenant explícito, función `recordatorios`, ventanas temporales y deduplicación.
5. **Integración de app y cierre**: bandeja, contador, lectura y navegación autenticada; validar DoD y límite por PR.

Cada PR de implementación debe atender un único incremento y permanecer en 400 líneas efectivas o menos; dividir por issues si no cabe. Este trabajo de especificación queda limitado a `spec.md`, `plan.md` y `tasks.md`, todos Markdown en `specs/010-notificaciones/`.

## Responsabilidades y dependencias

- Área 3 es responsable del backend de notificaciones y de sus pruebas de módulo.
- Área 4 apoya con la app móvil y la bandeja visual.
- Área 5 provee proyecto y secreto Firebase y apoya las pruebas transversales; ninguna credencial se añade al repositorio.
- Requiere la base de identidad, aislamiento multi-tenant y función de plan descrita por la arquitectura. No requiere código previo del módulo; la entrega push requiere infraestructura Firebase disponible.

## Riesgos y controles

- **Fallo externo**: bandeja persistida antes del envío; el fallo queda observable y no rompe su consulta.
- **Fuga clínica**: texto genérico y prueba sobre texto más payload capturado del adaptador.
- **Cruce de clínicas en jobs**: parámetro tenant obligatorio, sin fallback, prueba ejecutada con dos tenants.
- **Token obsoleto o sesión cerrada**: revocar el token del dispositivo al cerrar sesión; errores de token no afectan a la bandeja.
- **PR mayor a 400 líneas**: dividir implementación por los incrementos anteriores; el PR de esta spec no incluirá código, OpenAPI ni archivos fuera de la carpeta indicada.
