# Flujo de trabajo

Cómo se mueve el trabajo en VetCat: del issue a la rama, de la rama al PR y del PR al release. Es la guía operativa del día a día; las reglas de arquitectura están en los otros documentos. Cómo se organiza el trabajo en sprints está en [`Scrum.md`](Scrum.md).

## 1. Las ramas

| Rama | Nace de | Se fusiona a | Vida |
|---|---|---|---|
| `main` | — | — | Permanente. Solo recibe releases y hotfixes |
| `develop` | `main` | — | Permanente. Integración de todo el trabajo |
| `feature/<issue>-<slug>` | `develop` | `develop` | Hasta el merge |
| `bugfix/<issue>-<slug>` | `develop` | `develop` | Hasta el merge |
| `release/x.y.z` | `develop` | `main` y `develop` | Durante el corte de versión |
| `hotfix/<issue>-<slug>` | `main` | `main` y `develop` | Hasta el parche |

`feature/` es trabajo nuevo y `bugfix/` es la corrección de algo ya entregado; las dos nacen de `develop` y mueren en `develop`. `hotfix/` es otra cosa: el parche que sale de `main` porque lo roto está en producción.

La rama por defecto del repositorio es **`develop`**. Un PR abierto desde la web apunta ahí, no a `main`. Es intencional: llegar a `main` exige pasar por un release.

El porqué de este mapa, y por qué `git flow` se usa solo para crear ramas y no para fusionarlas, está en [`adr/0001-git-flow-sin-finish.md`](adr/0001-git-flow-sin-finish.md).

## 2. El ciclo de un issue

1. El issue existe en el tablero con `Área`, `Fase` y **un solo** responsable.
2. Al empezar, se mueve a *En curso* y se crea la rama desde `develop`.
3. Los commits siguen la convención y referencian el issue.
4. Se abre el PR contra `develop` con `Closes #N`. El tablero lo mueve a *En revisión*.
5. CODEOWNERS pide revisión al equipo del área. Alguien distinto del autor aprueba.
6. Merge con *squash*. El issue se cierra y la tarjeta pasa a *Hecho*.

```powershell
.\scripts\nueva-rama.ps1 -Issue 23 -Slug empalme-consultorio

# trabajo

git add .
git commit -m "feat(citas): bloquear empalme por consultorio" -m "Refs #23"

.\scripts\terminar-rama.ps1 -Issue 23
```

El primer script crea la rama desde `develop` actualizado, igual que `git flow feature start`. El segundo sube, abre el PR con `Closes #23` y, cuando está aprobado, fusiona con squash y borra la rama: es el equivalente a `git flow feature finish`, con una diferencia — el merge lo hace GitHub. La primera vez que lo ejecutas solo abre el PR; la segunda, ya aprobado, fusiona. El porqué está en [`adr/0001-git-flow-sin-finish.md`](adr/0001-git-flow-sin-finish.md).

## 3. Commits

Formato: `tipo(scope): descripción en español`.

| Tipo | Cuándo |
|---|---|
| `feat` | Funcionalidad nueva |
| `fix` | Corrección de un error |
| `docs` | Solo documentación |
| `refactor` | Cambio interno sin cambiar el comportamiento |
| `test` | Pruebas |
| `chore` | Configuración, dependencias, infraestructura |
| `perf` | Mejora de rendimiento |

El `scope` es el paquete del módulo, no el nombre del área: `propietarios`, `mascotas`, `expediente`, `citas`, `vacunas`, `facturacion`, `portal`, `plataforma`, `tenancy`, `planes`, `notificaciones`, `inventario`, `reportes`, `identidad`, `frontend`, `docker`.

El pie `Refs #23` enlaza el commit con el issue. `Closes #23`, que va en el PR, es lo que lo cierra al fusionar.

## 4. Pull requests

- **Un PR, un issue.** Si toca dos áreas, probablemente sean dos PRs.
- El título repite el formato del commit; con squash, se convierte en el mensaje final.
- El cuerpo completa la plantilla: qué cambia, issue, checklist de Definition of Done y riesgo.
- No se fusiona con el CI en rojo ni con la revisión pedida pendiente.
- Método de merge: **squash**. Deja un commit por issue y evita el ruido de las ramas.
- **Un PR por módulo y rebanada, no por archivo.** Hasta **1 200 líneas efectivas** (añadidas más borradas, sin contar generados ni migraciones) con una **guía de revisión de una página**: qué mirar, qué es mecánico, qué decisión se pide. Por encima de 1 200 se parte antes de abrirlo. Los PR de documentación, de configuración o de un solo archivo no tienen presupuesto.
- **La aprobación sobrevive a los pushes** desde el ruleset del 2026-12-02: corregir una observación ya no cuesta una revisión nueva. Aun así, se rebasa antes de pedir revisión.
- **Se rebasa antes de pedir revisión, no después.** Una rama desactualizada obliga a revisar dos veces el mismo diff.
- **La migración se numera al abrir el PR, con el siguiente libre.** El número es el siguiente por encima del mayor ya fusionado en esa carpeta (`git ls-tree origin/develop database/migrations/tenant`). Nunca por debajo ni reutilizado: Flyway no aplica migraciones fuera de orden y una base ya migrada se queda atrás. Los bloques por módulo se descartaron: en cuanto uno se adelanta —#352 tomó `tenant/V19`— invalidan a los demás.
- **Nada de refactores de paso.** Si un archivo no aparece en el issue, no va en el PR. Un diff que toca cosas que nadie pidió se devuelve.
- **Cada módulo maneja sus errores.** Las excepciones de un módulo se traducen en su propio `@RestControllerAdvice` (`planes`, `citas`, `configuracion`…). El consejo compartido (`shared/ApiExceptionHandler`) se queda solo con lo transversal: validación, cuerpo ilegible, parámetros y `AgendaException`. Así añadir un error no toca el archivo de otro.
- **En `openapi.yaml` se añade al final y no se reordena.** Los paths nuevos van al final de `paths:` y los esquemas al final de `schemas:`. Reordenar el archivo garantiza un conflicto con cualquier PR abierta.

### Cuando no cabe en un PR: PR apilados

Solo si un módulo no cabe en 1 200 líneas se parte en PRs **en serie**: cada uno con su base en la rama del anterior, no todos contra `develop` a la vez. Apilar es la excepción, no la norma: cada base que se fusiona hay que reorientarla.

```text
PR 1  ->  base: develop
PR 2  ->  base: rama del PR 1
PR 3  ->  base: rama del PR 2
```

- El cuerpo de cada PR dice de qué PR cuelga y qué parte del issue cubre.
- **Solo se fusiona el de abajo.** Fusionar un PR en la rama intermedia lo marca como fusionado sin que su código llegue a `develop`: pasó con #132 y #133 y hubo que rehacerlos. El servidor lo permite porque las ramas `feature/*` no están protegidas; el flujo no.
- Al fusionar el de abajo, el de arriba se rebasa y se reapunta a `develop`. El rebase descarta la aprobación y hay que volver a pedirla:

```powershell
git switch feature/23-parte-2
git rebase --onto develop <rama-del-pr-1>
git push --force-with-lease
gh pr edit <n> --base develop
```

- **No se borra ninguna rama hasta que la pila entera está en `develop`.** Borrar la base de un PR apilado lo deja sin diff y GitHub puede cerrarlo sin dejar reabrirlo. El repositorio ya no borra ramas al fusionar; se limpian a mano al final, o con `gh pr merge --delete-branch` en el último.
- **No se trae `develop` a una rama del medio con merge.** El hijo acaba mostrando los cambios del padre en su diff. Se rebasa, como arriba.

## 5. Lo que el repositorio impide

Estas reglas están activas y sin excepciones: el ruleset no tiene bypass, ni siquiera para administradores.

| Acción | Resultado |
|---|---|
| `git push` directo a `develop` o `main` | Rechazado por el servidor |
| `git push --force` sobre esas ramas | Rechazado |
| Borrar la rama en el remoto | Rechazado |
| Fusionar un PR sin aprobación | Bloqueado |
| Fusionar sin la aprobación del equipo dueño | Bloqueado |
| Fusionar con `build y pruebas`, `compose válido`, `analyze y test` o `nombre de rama` en rojo | Bloqueado: los cuatro son checks obligatorios |
| Aprobar tu propio PR | Imposible: GitHub no lo permite |
| Subir commits después de la aprobación | La revisión se descarta y hay que volver a pedirla |

## 6. Releases

Un release no se corta por calendario, sino cuando su milestone está al 100 %.

| Milestone | Contenido |
|---|---|
| `v1.0` | Fases 4 a 7 |
| `v1.1` | Fase 8 |
| `v1.2` | Fase 9 |
| `v1.3` | Fase 10 |
| `v2.0` | Fase 11 |

```powershell
git switch develop
git pull --ff-only
git switch -c release/1.0.0

# solo correcciones: nada de funcionalidad nueva

git push -u origin release/1.0.0
gh pr create --base main --title "release: v1.0.0" --body "Milestone v1.0 completo"
# tras aprobar y fusionar en main:
git switch main
git pull --ff-only
git tag -a v1.0.0 -m "v1.0 — agenda, mascotas, expediente y vacunas"
git push origin v1.0.0
# devolver el corte a integración:
git switch develop
git merge --no-ff release/1.0.0
git push origin develop
```

El tag se crea en `main`, nunca en `develop`. Después se cierra el milestone.

## 7. Hotfix

Sale de `main`, no de `develop`, porque lo que hay que arreglar está en producción.

```powershell
git switch main
git pull --ff-only
git switch -c hotfix/87-folio-duplicado
# corrección
git push -u origin hotfix/87-folio-duplicado
gh pr create --base main --title "fix(facturacion): folio duplicado" --body "Closes #87"
# tras fusionar:
git tag -a v1.0.1 -m "v1.0.1 — folio duplicado"
git push origin v1.0.1
git switch develop
git merge --no-ff main
git push origin develop
```

## 8. El tablero

| Campo | Uso |
|---|---|
| Status | Backlog → Listo → En curso → En revisión → Hecho |
| Área | El equipo responsable: 1 Arquitectura, 2 Pacientes, 3 Operación, 4 Frontend, 5 Infraestructura |
| Fase | La fase del roadmap a la que pertenece |
| Tamaño | S, M, L. Una tarjeta `L` se divide antes de empezar |
| Sprint | El sprint al que pertenece el issue |

- *Listo* significa criterios de aceptación escritos y, si toca la API, contrato definido. No significa "me toca".
- El responsable se asigna **a una sola persona**. Los apoyos se piden como revisores del PR, no como co-asignados.
- Los issues de una fase cuelgan de su épica como sub-issues; la épica se cierra cuando se cierran todas.
- Un sprint no es un release: el sprint es un periodo de trabajo y el release se corta cuando su milestone está al 100 %.

Vistas: `Tablero` (por estado), `Por persona` (carga real, filtrada a lo no cerrado) y `Por fase`.

## 9. Quién aprueba

| Área | Equipo | Miembros |
|---|---|---|
| 1 | `arquitectura` | `Anton-code-sp`, `Raul-Rolu` |
| 2 | `pacientes` | `Raul-Rolu`, `Anton-code-sp` |
| 3 | `operacion` | `ToNyyF1`, `Anton-code-sp` |
| 4 | `frontend` | `Nacho-Nacho3`, `Anton-code-sp` |
| 5 | `infraestructura` | `Carlosss1819`, `Anton-code-sp` |

Cada área tiene dos miembros justamente para que nadie necesite aprobar su propio PR. Si el dueño no está, aprueba el otro miembro del equipo.

**Suplencia.** Hoy solo el área 5 tiene suplente declarado: la persona 1 entra si la tarjeta lleva 7 días en *En curso* sin PR ni avance, o 5 días en *Listo* sin arrancar cuando bloquea la fase. Mientras dure, la revisión va en sentido inverso — si escribe la persona 1, aprueba la 5, y al revés. Las reglas completas están en `Equipo_responsabilidades.md`.

Un PR que toque dos áreas necesita las dos aprobaciones. Si eso ocurre con frecuencia, el cambio está mal separado.

### Qué mira una revisión

Cuatro puntos, en este orden. Si uno falla, el PR se devuelve con el motivo escrito; no se arregla en un comentario al pasar.

| Punto | Qué se comprueba |
|---|---|
| Contrato | El endpoint, el DTO o la migración dicen lo que dice el issue y lo que dice el OpenAPI del módulo |
| Aislamiento y permisos | El `tenant_id` no sale de la petición, el `@PreAuthorize` está puesto y la prueba de un rol ajeno falla como debe |
| Pruebas | Hay una prueba que falla sin el cambio. "No aplica" solo vale en documentación |
| Nombres y sobre | Vocabulario en español, `{success, message, data}`, dinero sin `float`, sin lógica de negocio en el controlador |

En inventario (#317), la integración temporal del catálogo se hace por un puerto interno. La revisión debe confirmar que no se inventó ni se modificó el esquema de conceptos: la existencia real y la comprobación de tipo `PRODUCTO` se conectan cuando entre #205.

No se revisa el formato del código — eso lo hace el formateador — ni el estilo personal. Si para aprobar hay que reescribir el PR, el PR estaba mal separado.

## 10. Errores comunes

| Síntoma | Causa | Solución |
|---|---|---|
| `protected branch hook declined` al hacer push | Intentaste subir directo a `develop` | Crea una rama y abre un PR |
| El PR dice *Waiting for code owner review* y nadie aparece | El área no tiene a nadie en su equipo | Avisa al área 1 para añadir al miembro |
| El issue sigue abierto tras el merge | Falta `Closes #N` en el cuerpo del PR | Ciérralo a mano y no olvidarlo la próxima |
| Los cambios aparecen en `develop` local sin querer | Commiteaste antes de crear la rama | `git switch -c feature/...` arrastra los cambios sin perderlos |
| El PR tiene conflictos | `develop` avanzó mientras trabajabas | `git switch develop; git pull --ff-only; git switch -; git rebase develop` |
| El PR tiene 900 líneas y nadie lo revisa | Se acumuló trabajo de varios días en una sola rama | Parte el issue antes de empezar; el tope es 400 líneas |
| El PR de arriba muestra también los cambios del de abajo | Su base es la rama del PR de abajo y no se rebasó | `git rebase --onto develop <base-vieja>`, luego `gh pr edit <n> --base develop` |
| GitHub cerró un PR al fusionar otro y no deja reabrirlo | Se borró la rama que era su base | No se borran ramas hasta cerrar la pila; el borrado automático está desactivado |

## 11. Antes de empezar el día

```powershell
git switch develop
git pull --ff-only
git branch -a
```

Si trabajas en una rama vieja, rebasa sobre `develop` antes de abrir el PR. Un PR con conflictos no se revisa.

## 12. Regla de oro

**Sin issue no hay rama, sin rama no hay PR, sin PR no hay merge.** Todo lo demás en este documento son detalles de cómo cumplir esa frase.
