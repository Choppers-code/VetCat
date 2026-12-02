# ADR-0012 — librería de PDF

| | |
|---|---|
| **Estado** | Aceptada |
| **Fecha** | 2026-12-02 |
| **Área** | 1 — Arquitectura |
| **Issue** | #200 |
| **Decide** | El PDF se genera en la API con OpenPDF 3.0.5; la app y las consolas solo descargan el archivo |

## Contexto

Tres documentos salen en PDF: el comprobante de la cita (AGE-015), la receta (EXP-009) y el ticket de la venta (FAC). Los tres se generan al vuelo y no se almacenan ([ADR-0009](0009-sin-almacenamiento-de-objetos.md)), y los tres llevan datos de la clínica —nombre, dirección, teléfono y logo (CON-010)— que hoy viven en la base.

La receta tiene además una regla de acceso: el cliente descarga solo la receta de sus mascotas, nunca el resto de la consulta (EXP-009). El comprobante lo descarga el cliente (AGE-015) y el ticket lo imprime recepción (FAC).

`Tecnologias_y_patrones.md` §6 dejó esta elección abierta. Faltaba decidir **dónde** se genera, que es lo que condiciona todo lo demás.

## Opciones consideradas

| Opción | Ventaja | Coste |
|---|---|---|
| **OpenPDF 3.0.5 en la API** | API de documento y tablas, licencia LGPL/MPL, pide Java 21 o superior (estamos en 25) | Una dependencia nueva en el backend; el diseño se escribe a mano |
| Apache PDFBox en la API | Apache 2.0, muy extendido | Sin motor de maquetación: cada tabla y cada salto se colocan a mano |
| Flying Saucer + OpenPDF (HTML a PDF) | Plantillas HTML/CSS, el diseño se cambia sin tocar Java | Más dependencias y un XHTML estricto que hay que validar |
| Paquete `pdf` de Dart en la app | Sin backend nuevo | Duplica la lógica para las consolas; obliga a enviar al cliente todo el contenido clínico para armar la receta y rompe EXP-009 |
| iText 8 | Muy completo | AGPL o licencia comercial: descartado |

## Decisión

1. **El PDF se genera en la API**, no en la app. Es el único lugar donde están a la vez los datos de la clínica, el permiso del cliente y el contenido clínico; generarlo en la app obligaría a enviar al cliente más datos de los que puede ver y a mantener dos implementaciones.
2. **OpenPDF 3.0.5** (22 de mayo de 2026), licencia LGPL/MPL, sobre Java 25. Se usa su API de documento y tablas; no se añade motor de plantillas.
3. Se genera **al vuelo y se responde como `application/pdf`**, sin guardarlo ni cachearlo (ADR-0009). La app y las consolas solo descargan y comparten el archivo.
4. Cada documento tiene su plantilla en el módulo que lo posee: agenda el comprobante (#3), expediente la receta (#2), facturación el ticket (#3). Comparten una clase pequeña de cabecera y pie.
5. La receta lleva la leyenda de que no tiene validez legal; el ticket no es factura fiscal, que está fuera de alcance.

## Consecuencias

- Una dependencia nueva en el backend, declarada aquí y no en un PR de funcionalidad.
- Al no almacenarse, cada descarga cuesta una generación: milisegundos para estos documentos.
- Las pruebas comprueban el tipo de contenido, que el archivo abre y que el texto trae los campos obligatorios; no se comparan bytes.
- El logo es la única imagen y sale de la base (CON-010): no hay bucket ni adjuntos.
- Si más adelante hace falta diseño editorial, se cambia la plantilla y no la decisión: el generador queda detrás de un servicio de cada módulo.
