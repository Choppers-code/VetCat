# VetCat: cómo ejecutarlo

Todo el sistema (base de datos, inicio de sesión, servidor, correo de pruebas y
consola web) va en **una sola imagen de Docker**, con datos inventados de tres clínicas.

## Qué hace falta

- Computadora con **Docker Desktop** abierto, 8 GB de RAM y 5 GB libres.
- Teléfono **Android** en la **misma red wifi** que la computadora.

## 1. Arrancar

Copia la carpeta completa a la computadora.

- **Mac:** abre Terminal, escribe `bash ` (con espacio), arrastra `iniciar.sh` a
  la ventana y pulsa Enter.
- **Windows:** doble clic en `iniciar.cmd`.

La primera vez tarda unos minutos. Al terminar muestra la dirección que se
escribe en el teléfono, por ejemplo `192.168.1.20`, y abre la consola web en
<http://localhost:8081>. Si Windows o Mac preguntan si permiten conexiones
entrantes para Docker, hay que **permitirlas**.

## 2. App en el teléfono

1. Pasa `VetCat.apk` al teléfono e instálalo (hay que permitir «instalar apps de
   origen desconocido»).
2. Abre la app, toca **Configurar servidor**, escribe la dirección y guarda.
3. Toca **Iniciar sesión**.

## 3. Usuarios

Todos los correos terminan en `@vetcat.dev`. La contraseña depende del rol:

| Rol | Contraseña |
|---|---|
| Administrador de clínica | `admin*1234` |
| Veterinario | `doctor*1234` |
| Recepción | `recepcion*1234` |
| Cliente | `cliente*1234` |
| Administrador de la plataforma | `plataforma*1234` |

| Clínica (plan) | Administrador | Veterinario | Recepción | Cliente |
|---|---|---|---|---|
| Huellitas (Básico) | `admin.huellitas` | `admin.huellitas` | `recepcion.huellitas` | `cliente.huellitas` |
| Familia Canina (Profesional) | `admin.familiacanina` | `vet.familiacanina` y `admin.huachivet` | `recepcion.familiacanina` | `cliente.familiacanina` |
| HuachiVet (Premium) | `admin.huachivet` | `vet.huachivet` | `recepcion.huachivet` | `cliente.huachivet` |

El administrador de la plataforma es `plataforma@vetcat.dev`.

El plan Básico no incluye caja, inventario ni reportes, y el Profesional no
incluye reportes ni visitas a domicilio: esas opciones no aparecen.

Los correos que envía el sistema se ven en <http://localhost:8025>.

## Si algo falla

| Síntoma | Qué hacer |
|---|---|
| El teléfono no conecta | Misma wifi; abre `http://DIRECCIÓN:8080` en el navegador del teléfono. Si no carga, el firewall bloquea o la red no permite equipos entre sí: usa la zona wifi de una laptop o de un celular |
| El alta de una clínica dice «no está disponible» recién arrancado | Espera un minuto y repite: la primera vez puede tardar de más |
| Cambiaste de red wifi | Vuelve a arrancar y escribe la dirección nueva en la app |
| «Puerto en uso» | Cierra lo que use 8080, 8081, 8090 u 8025 |
| Ver qué pasa | `docker logs vetcat` |

Apagar: `docker stop vetcat`. Los datos se conservan. Para empezar de cero:
`docker rm -f vetcat` y `docker volume rm vetcat-datos`.

Es una demostración local: usa HTTP y contraseñas de ejemplo. No sirve para
publicarla en internet.
