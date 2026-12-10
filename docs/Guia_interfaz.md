# Guía de interfaz

Cómo se ve y cómo se comporta la app de VetCat, y dónde vive cada pieza. Sirve para que una pantalla nueva salga con el mismo aspecto sin pedirle a nadie un diseño. Es parte del rediseño #263; la estructura de carpetas está en [`Estructura_proyecto.md`](Estructura_proyecto.md) y los patrones de código en [`Tecnologias_y_patrones.md`](Tecnologias_y_patrones.md).

## 1. Estilo

Minimalista y cálido: turquesa como color de marca, coral como acento, tarjetas redondeadas, botones y campos en forma de píldora e ilustraciones propias de un perro y un gato. Poco texto por pantalla y un solo botón principal por vista.

- La consola captura correo y contraseña en el formulario propio de VetCat y la API los canjea en Keycloak (IDA-001, ADR-0013). La app móvil sigue pasando por la página de Keycloak hasta su bloque.
- El nombre del producto es **VetCat**.
- Todo el texto visible va en español, con el vocabulario del dominio: propietario, mascota, cita, consulta, cliente.

## 2. Dónde vive cada cosa

**Colores, tipografía, espaciados, radios, el tema y los componentes compartidos viven solo en `frontend/packages/ui`.** Las apps (`vetcat_app`, `vetcat_admin`) los usan y no definen los suyos.

| Archivo | Qué contiene |
|---|---|
| `src/tokens.dart` | `VetcatColores`, `VetcatTipografia`, `VetcatEspaciado`, `VetcatRadios`, `VetcatElevacion` y los colores de las ilustraciones (`VetcatIlustracion`) |
| `src/tema.dart` | `VetcatTema.claro`, construido solo con los tokens |
| `src/mensaje.dart` | `VetcatMensaje`: aviso centrado con botón «Reintentar» |
| `src/marca.dart` | `VetcatLogo` y `VetcatMarca` |
| `src/fondo.dart` | `VetcatFondoDeOndas` |
| `src/ilustraciones.dart` | `VetcatPerro` y `VetcatGato` |

Todo se importa con `package:vetcat_ui/vetcat_ui.dart`.

### Regla de oro: ningún color a mano

Un color se pide a `VetcatColores`, o se toma del tema con `Theme.of(context)`. No se escribe `Color(0x…)`, `Color.fromARGB(…)` ni `Colors.algo`. Hay una prueba que lo hace cumplir:

- `packages/ui/test/tema_test.dart`, para el paquete de interfaz.
- `apps/vetcat_app/test/sin_colores_a_mano_test.dart` y `apps/vetcat_admin/test/sin_colores_a_mano_test.dart`, para las apps.

Lo mismo vale para medidas: espaciados, radios y tamaños salen de los tokens, no de números sueltos. Si falta un valor, se añade a `tokens.dart` en su propio PR, no en el de la pantalla.

## 3. Tokens

### Color

| Token | Uso |
|---|---|
| `principal` | Turquesa de la marca: botón principal, elementos activos |
| `principalOscuro` | Degradados y texto sobre `suave` |
| `acento` | Coral: resaltar un elemento. Con texto blanco no llega a contraste 4,5:1, por eso el texto encima usa `sobreAcento` |
| `suave` | Fondo turquesa tenue de iconos y selecciones |
| `durazno` | Fondo coral tenue de avisos amables |
| `fondo` / `superficie` | Fondo de pantalla / fondo de tarjetas |
| `texto` / `textoSecundario` | Texto principal / subtítulos y ayudas |
| `borde` | Líneas y contornos |
| `exito`, `aviso`, `error` | Estados; el texto encima usa `sobreEstado` |
| `sobrePrincipal`, `sobreAcento`, `sobreEstado` | Color del texto sobre cada fondo anterior |
| `sombra` | Sombra de las tarjetas |

Los colores de `VetcatIlustracion` son solo para dibujos. No se usan en texto ni en controles.

### Tipografía

La fuente es la del sistema; no se añade ninguna dependencia de fuentes. Escala: `marca` 38, `titulo` 28, `subtitulo` 20, `cuerpo` 16, `cuerpoPequeno` 14 y `etiqueta` 12. Pesos: `pesoNormal` y `pesoEnfasis`.

### Espaciado, radios y elevación

- Espaciado: `xs` 4, `s` 8, `m` 16, `l` 24, `xl` 32.
- Objetivo táctil mínimo: `objetivoTactil`, 48.
- Radios: `s` 8, `m` 12, `l` 16, `xl` 20 (tarjetas) y `pildora` 28 (botones y campos).
- Elevación de tarjeta: `VetcatElevacion.tarjeta`.

## 4. Pantallas

### Estados que toda pantalla con datos resuelve

| Estado | Qué se muestra |
|---|---|
| Cargando | Indicador de progreso |
| Error recuperable | `VetcatMensaje` con «Reintentar» |
| Sin resultados | Un mensaje corto que diga qué falta, no una pantalla vacía |
| Sin permiso | «No tienes permiso» y un botón al inicio |
| Aún sin backend | «Próximamente», sin datos de ejemplo |

**Nunca se inventan datos.** Una sección cuyo backend no existe dice «Próximamente».

### Mensajes de error

- 401, 403 y 5xx muestran un texto fijo de la app. El texto del backend no se muestra en esos casos.
- 409 y 422 muestran el mensaje del backend, porque está escrito para la persona.
- Nunca se muestra una traza, un nombre de clase ni texto de SQL.

Ocultar un botón o una pantalla no es autorización. El backend decide; la interfaz solo evita ofrecer lo que sabe que será rechazado.

### Navegación

- Cada vista tiene su árbol de rutas: `/veterinario` y `/cliente`. Una carpeta de vista no importa a la otra.
- La vista de cliente usa una barra inferior con **Inicio, Mascotas, Citas y Perfil**.
- «Atrás» desde una sección lleva a Inicio; desde Inicio sale de la app. Si hay un menú abierto, solo lo cierra.
- Cambiar de clínica o de vista no pide credenciales.

### Patrón de una pantalla nueva

La pantalla de mascotas (#172) es la referencia:

1. Un repositorio por módulo, que habla con la API y devuelve los DTOs.
2. Un provider que **observa `clinicaIdProvider`**, para que otra clínica no herede los datos de la anterior.
3. La pantalla, que lee el provider y resuelve los estados de la tabla anterior.
4. Una prueba de widget con el repositorio falso y otra de que otra clínica no conserva lo abierto.

## 5. Accesibilidad

- Objetivo táctil de al menos 48.
- Contraste mínimo de 4,5:1 para texto. Los pares de color ya validados son los de la tabla; no se combinan colores de otra manera.
- Las ilustraciones y el logo son decorativos: se envuelven en `ExcludeSemantics`.
- El texto debe poder crecer con el tamaño de letra del sistema sin romper la pantalla.

## 6. Cómo cambiar esta guía o el sistema

Un cambio en `packages/ui` o en el tema de Keycloak se hace en su propio PR y lo revisan frontend y arquitectura, según `CODEOWNERS`. Es la regla propuesta en el #263 y sigue pendiente de acuerdo del equipo.

Para añadir un componente: se crea en `packages/ui/lib/src/`, se exporta en `vetcat_ui.dart`, se usa solo con tokens, lleva su prueba y se añade a la tabla de la sección 2 de este documento.
