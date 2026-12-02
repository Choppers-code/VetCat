# Especificaciones de VetCat

Índice único de las specs: **qué spec falta, de quién es y en qué fase se necesita**. La regla que lo sostiene es simple: **nadie empieza el código de un módulo hasta que su spec está en `develop`**. Sin spec, el reparto de issues se inventa.

Este archivo materializa el issue #213 y se actualiza en el mismo PR que abra o fusione una spec; no se edita «de paso» en otro.

## Índice

| Módulo | Carpeta | Fase | Dueño | Issue | Estado |
|---|---|---|---|---|---|
| PRO — Propietarios y mascotas | [`005-propietarios-mascotas`](005-propietarios-mascotas/spec.md) | 4 | Raul | #115 | **Fusionada** |
| AGE — Agenda | [`006-agenda`](006-agenda/spec.md) | 5 | Tony | #203 | **Fusionada** |
| EXP — Expediente | [`007-expediente`](007-expediente/spec.md) | 6 | Raul | #204 | **Fusionada** |
| VAC - Vacunas | [`008-vacunas`](008-vacunas/spec.md) | 7 | Tony | #206 | **Fusionada** |
| POR — Portal del cliente | [`009-portal`](009-portal/spec.md) | 8 | Raul | #208 | **Fusionada** |
| NOT - Notificaciones | [`010-notificaciones`](010-notificaciones/spec.md) | 8 | Tony | #210 | **Fusionada** |
| FAC - Facturación y caja | [`011-facturacion`](011-facturacion/spec.md) | 9 | Tony | #205 | **Fusionada** |
| INV — Inventario | [`012-inventario`](012-inventario/spec.md) | 9 | Raul | #207 | **Fusionada** |
| REP - Reportes | [`013-reportes`](013-reportes/spec.md) | 9 | Raul | #209 | **Fusionada** |
| CON — Configuración y personal | [`004-configuracion`](004-configuracion/spec.md) | 3 | Raul | #211 | **Fusionada** (retroactiva; ver su tabla de estado) |
| PLA — Planes | [`002-planes`](002-planes/spec.md) | 3 | Anton | #212 | **Fusionada** |

## Sin spec, a propósito

- **CLI — Clínicas y plataforma** e **IDA — Identidad** se construyeron con ADR e issues (#3, #4), y el contrato ya está en código y pruebas. Si se quiere una spec retroactiva, se abre su issue y se añade aquí.

## Cómo se usa

1. La spec se escribe **antes** que el código del módulo, en la carpeta que marca la tabla, con `spec.md`, `plan.md` y `tasks.md` (`docs/Spec_Kit.md` §4).
2. Se revisa como cualquier PR. Al fusionarse, esta tabla pasa a *Fusionada* y el primer issue de código del módulo deja de estar bloqueado.
3. El número de la carpeta es el del módulo, no el del issue: `specs/006-agenda` es siempre la agenda.
4. Si un módulo se adelanta o se parte, se actualiza aquí en el mismo PR.

## Criterio de cierre

- Cada fila tiene dueño, fase e issue; ninguna spec pendiente sin dueño.
- Toda spec nueva se añade aquí al abrir su issue.
- El índice se cierra cuando la última spec esté fusionada; hasta entonces vive abierto (#213).

**Última revisión:** 2026-12-01.
