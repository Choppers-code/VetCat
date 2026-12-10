<#
.SYNOPSIS
    Siembra los datos de la demo del corte (#221) en el entorno local: dos
    clínicas con su esquema migrado y un usuario por cada papel que se enseña.

.DESCRIPTION
    Con el stack levantado (`docker compose up -d`) y el catálogo migrado
    (`docker compose run --rm migraciones`), hace siete cosas, comprueba la
    agenda de la demo y se puede repetir sin duplicar nada:

      1. Crea las clínicas «Veterinaria Norte» y «Veterinaria Sur» si no existen.
         Les asigna el plan «Demo completo», con todas las funciones (portal,
         caja, inventario, reportes…); sin plan la clínica no tiene ninguna.
      2. Migra el esquema de toda clínica activa con `migrar-esquemas.ps1`, que
         también se puede correr solo. Repara cualquier clínica creada antes a
         mano, como la de `verificar-h1b.ps1`.
      3. Crea los usuarios en el realm `vetcat` y su pertenencia en
         `catalogo.usuario_clinica`:

           dos.clinicas@vetcat.dev   clinica_admin y veterinario en Norte,
                                     veterinario en Sur
           recepcion@vetcat.dev      recepcionista en Norte
           cliente@vetcat.dev        cliente en Norte
           sin.clinica@vetcat.dev    ninguna: es la cuenta que canjea el código
           plataforma@vetcat.dev     super_admin (rol del realm, sin clínica):
                                     entra al área de la plataforma de la
                                     consola y da de alta clínicas (CLI-001)

      4. Propietarios y mascotas: Ana Torres (Luna y Rocky) y Beto Ruiz (Michi)
         en Norte; Carla Mendez (Nube) en Sur.
      5. Agenda de Norte: «Consultorio 1» con horario de 08:00 a 20:00 todos los
         días y el veterinario de la demo con el mismo horario semanal, para
         crear citas (paso 8) sin SQL a mano. Al final se comprueba que la
         agenda deja franjas disponibles.
      6. Portal: vincula cliente@vetcat.dev con la ficha de Ana Torres, para que
         el cliente vea sus mascotas y sus citas sin canjear nada.
      7. Código de vinculación de un solo uso para la ficha de Beto Ruiz, con
         `codigo-vinculacion-demo.ps1`. Antes devuelve sin.clinica@vetcat.dev a
         «sin clínicas», así que el canje se puede enseñar otra vez. El código se
         imprime al final; para otro sin resembrar, corre ese script solo.

    Además avisa (sin fallar) si el secreto de la cuenta de servicio del .env
    ya no sirve, como pasa después de `down -v` (#656).

    Con eso la demo tiene el paso 3 (elegir entre dos clínicas), el 4 y el 5
    (búsqueda, ficha y alta), el 6 (el 404 se enseña con Beto, id 2: el id 1
    existe en las dos clínicas), el 7 (el cliente recibe 403) y el 8 (al final
    se imprimen el veterinarioId, el consultorioId y el mascotaId que usa).

    Solo para local: no toca el export del realm ni corre contra un Keycloak que
    no esté en localhost. No necesita la API levantada.

.PARAMETER Contrasena
    La misma para los cinco usuarios. Solo local. Si no se pasa, se lee de
    VETCAT_DEMO_CONTRASENA en el .env.

.EXAMPLE
    .\scripts\sembrar-demo.ps1

.NOTES
    Correr la app contra este entorno (teléfono por USB o emulador):

        adb reverse tcp:8080 tcp:8080
        adb reverse tcp:8090 tcp:8090
        cd frontend\apps\vetcat_app
        flutter run --dart-define=KEYCLOAK_EMISOR=http://localhost:8080/realms/vetcat --dart-define=API_BASE_URL=http://localhost:8090/api/v1

    - API_BASE_URL lleva /api/v1: sin él la app llama fuera de la API, recibe
      401 y cierra la sesión sin avisar.
    - Con adb reverse la app usa localhost igual que los scripts, así que la
      API arranca sin cambiar VETCAT_KEYCLOAK_EMISOR.
    - Si `adb` no se reconoce en PowerShell:
        Set-Alias adb "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
#>
[CmdletBinding()]
param(
    [string]$EnvFile = '',
    [string]$ComposeFile = '',
    [string]$KeycloakUrl = '',
    [string]$Contrasena = ''
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)

$resultados = New-Object System.Collections.Generic.List[object]
function Add-Resultado([string]$Paso, [string]$Estado, [string]$Detalle) {
    $resultados.Add([pscustomobject]@{ Paso = $Paso; Estado = $Estado; Detalle = $Detalle })
    $color = switch ($Estado) { 'OK' { 'Green' } 'AVISO' { 'Yellow' } default { 'Red' } }
    Write-Host ("[{0}] {1} — {2}" -f $Estado, $Paso, $Detalle) -ForegroundColor $color
}
function Show-Resumen {
    # Un AVISO no es falla de la semilla: los datos quedaron bien sembrados.
    $fallas = @($resultados | Where-Object { $_.Estado -notin 'OK', 'AVISO' }).Count
    $ok = @($resultados | Where-Object { $_.Estado -eq 'OK' }).Count
    $avisos = @($resultados | Where-Object { $_.Estado -eq 'AVISO' }).Count
    Write-Host ''
    $texto = "Resumen: {0} OK, {1} fallas." -f $ok, $fallas
    if ($avisos) { $texto += " $avisos aviso(s): léelos arriba." }
    Write-Host $texto -ForegroundColor $(if ($fallas) { 'Red' } elseif ($avisos) { 'Yellow' } else { 'Green' })
    if ($fallas) { exit 1 } else { exit 0 }
}

# --- Configuración desde .env ---------------------------------------------------
# En Windows PowerShell 5.1, $PSScriptRoot llega vacío a los valores por defecto
# de param(); por eso las rutas se resuelven aquí, a partir de la raíz del repo.
$raiz = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
if (-not $EnvFile) { $EnvFile = [IO.Path]::Combine($raiz, 'infrastructure', 'docker', '.env') }
if (-not $ComposeFile) { $ComposeFile = [IO.Path]::Combine($raiz, 'infrastructure', 'docker', 'compose.yaml') }
if (-not (Test-Path $EnvFile)) { throw "No encuentro $EnvFile. Copia .env.example a .env primero." }
$entorno = @{}
foreach ($linea in Get-Content $EnvFile -Encoding UTF8) {
    if ($linea -match '^\s*([A-Z][A-Z0-9_]*)=(.*)$') { $entorno[$Matches[1]] = $Matches[2].Trim() }
}
if (-not $KeycloakUrl) {
    $puerto = if ($entorno['KEYCLOAK_PORT']) { $entorno['KEYCLOAK_PORT'] } else { '8080' }
    $KeycloakUrl = "http://localhost:$puerto"
}
$KeycloakUrl = $KeycloakUrl.TrimEnd('/')
if (-not $Contrasena) { $Contrasena = $entorno['VETCAT_DEMO_CONTRASENA'] }
if (-not $Contrasena) {
    $Contrasena = 'Demo-solo-local-2026'
    Write-Host "Aviso: falta VETCAT_DEMO_CONTRASENA en $EnvFile; uso la de .env.example." -ForegroundColor Yellow
}
# Candado: estos usuarios y contraseñas son de demostración y no deben llegar a
# un Keycloak compartido.
if (([uri]$KeycloakUrl).Host -notin @('localhost', '127.0.0.1')) {
    throw "Este script solo siembra un Keycloak local; recibí $KeycloakUrl."
}

function Invoke-Psql([string]$Sql) {
    $usuario = $entorno['VETCAT_DB_USER']; $base = $entorno['VETCAT_DB']
    $salida = $Sql | & docker compose -f $ComposeFile --env-file $EnvFile exec -T postgres `
        psql -U $usuario -d $base -v ON_ERROR_STOP=1 -tA -q 2>&1
    if ($LASTEXITCODE -ne 0) { throw "psql falló: $salida" }
    return @($salida | ForEach-Object { "$_".Trim() } | Where-Object { $_ -ne '' })
}

$clinicas = @('Veterinaria Norte', 'Veterinaria Sur')
$usuarios = @(
    @{ Correo = 'dos.clinicas@vetcat.dev'; Nombre = 'Demo'; Apellido = 'Dos Clinicas'
       Roles = @(@{ Clinica = 'Veterinaria Norte'; Rol = 'clinica_admin' }, @{ Clinica = 'Veterinaria Norte'; Rol = 'veterinario' },
                 @{ Clinica = 'Veterinaria Sur'; Rol = 'veterinario' }) },
    @{ Correo = 'recepcion@vetcat.dev'; Nombre = 'Demo'; Apellido = 'Recepcion'
       Roles = @(@{ Clinica = 'Veterinaria Norte'; Rol = 'recepcionista' }) },
    @{ Correo = 'cliente@vetcat.dev'; Nombre = 'Demo'; Apellido = 'Cliente'
       Roles = @(@{ Clinica = 'Veterinaria Norte'; Rol = 'cliente' }) },
    # Sin pertenencias: entra con el token de identidad y canjea el código del paso 7.
    @{ Correo = 'sin.clinica@vetcat.dev'; Nombre = 'Demo'; Apellido = 'Sin Clinica'
       Roles = @() },
    # super_admin es el único rol que se toma del realm (ADR-0003): no lleva filas en
    # catalogo.usuario_clinica. Sin él nadie entra al área de la plataforma (#655).
    @{ Correo = 'plataforma@vetcat.dev'; Nombre = 'Demo'; Apellido = 'Plataforma'
       Roles = @(); RolesRealm = @('super_admin') }
)

Write-Host ''
Write-Host "Keycloak: $KeycloakUrl   Base: $($entorno['VETCAT_DB'])" -ForegroundColor Cyan
Write-Host ''

# --- 1. Clínicas ------------------------------------------------------------------
$idDe = @{}
try {
    foreach ($nombre in $clinicas) {
        $id = Invoke-Psql @"
WITH nueva AS (
    INSERT INTO catalogo.clinica (nombre, zona_horaria)
    SELECT '$nombre', 'America/Mexico_City'
    WHERE NOT EXISTS (SELECT 1 FROM catalogo.clinica WHERE nombre = '$nombre')
    RETURNING id
)
SELECT coalesce((SELECT id FROM nueva), (SELECT min(id) FROM catalogo.clinica WHERE nombre = '$nombre'));
"@ | Select-Object -Last 1
        $idDe[$nombre] = $id
        Add-Resultado "1. Clínica $nombre" 'OK' "id $id"
    }
} catch {
    Add-Resultado '1. Clínicas' 'FALLA' $_.Exception.Message
    Show-Resumen
}

# --- 1b. Plan de la demo ----------------------------------------------------------------
# Sin plan, la clínica no tiene ninguna función: la app del cliente se queda en «Pídele a
# tu clínica un código» y caja, inventario y reportes responden 422. «Demo completo»
# enciende todas las de V5 y se asigna siempre a las dos clínicas de la demo. Sin pagos
# no hay vigencia, así que la suspensión programada no las toca (PLA-007).
try {
    $ids = ($clinicas | ForEach-Object { $idDe[$_] }) -join ', '
    $plan = Invoke-Psql @"
INSERT INTO catalogo.plan (nombre, descripcion)
VALUES ('Demo completo', 'Solo local: todas las funciones, para sembrar-demo.ps1')
ON CONFLICT (nombre) DO NOTHING;
INSERT INTO catalogo.plan_funcion (plan_id, funcion)
SELECT p.id, f.funcion FROM catalogo.plan p
CROSS JOIN (VALUES ('portal_cliente'), ('recordatorios'), ('ventas'), ('turno_caja'),
                   ('inventario'), ('visitas_domicilio'), ('reportes')) AS f (funcion)
WHERE p.nombre = 'Demo completo'
ON CONFLICT DO NOTHING;
UPDATE catalogo.clinica SET plan_id = (SELECT id FROM catalogo.plan WHERE nombre = 'Demo completo')
WHERE id IN ($ids);
SELECT count(*) FROM catalogo.plan_funcion f JOIN catalogo.plan p ON p.id = f.plan_id
WHERE p.nombre = 'Demo completo';
"@ | Select-Object -Last 1
    Add-Resultado '1b. Plan' 'OK' "«Demo completo» con $plan funciones en Norte y Sur"
} catch {
    Add-Resultado '1b. Plan' 'FALLA' $_.Exception.Message
}

# --- 2. Esquema de cada clínica ------------------------------------------------------
# El runner de esquemas vive aparte (migrar-esquemas.ps1): migrar no es sembrar.
& ([IO.Path]::Combine($raiz, 'scripts', 'migrar-esquemas.ps1')) -EnvFile $EnvFile -ComposeFile $ComposeFile
if ($LASTEXITCODE -ne 0) {
    Add-Resultado '2. Esquemas' 'FALLA' 'migrar-esquemas.ps1 reportó fallas (detalle arriba)'
} else {
    Add-Resultado '2. Esquemas' 'OK' 'todas las clínicas activas al día'
}

# --- 3. Usuarios y pertenencias -------------------------------------------------------
# Justo después de `up -d`, Keycloak sale como «Started» pero tarda de 30 a 60 s en
# importar el realm y aceptar conexiones: sin esta espera, la semilla falla aquí con
# «La conexión ha terminado de forma inesperada». Se espera a que responda el realm vetcat.
$limite = (Get-Date).AddSeconds(180)
$avisado = $false
while ($true) {
    try {
        Invoke-WebRequest -UseBasicParsing -TimeoutSec 5 `
            -Uri "$KeycloakUrl/realms/vetcat/.well-known/openid-configuration" | Out-Null
        break
    } catch {
        if ((Get-Date) -gt $limite) { break }  # el paso 3 reporta el error real
        if (-not $avisado) {
            Write-Host 'Espero a que Keycloak termine de arrancar (hasta 3 min)...' -ForegroundColor Yellow
            $avisado = $true
        }
        Start-Sleep -Seconds 5
    }
}

try {
    $admin = Invoke-RestMethod -Method Post -Uri "$KeycloakUrl/realms/master/protocol/openid-connect/token" `
        -ContentType 'application/x-www-form-urlencoded' -Body @{
            grant_type = 'password'; client_id = 'admin-cli'
            username = $entorno['KEYCLOAK_ADMIN']; password = $entorno['KEYCLOAK_ADMIN_PASSWORD']
        }
    $auth = @{ Authorization = "Bearer $($admin.access_token)" }
} catch {
    Add-Resultado '3. Admin de Keycloak' 'FALLA' $_.Exception.Message
    Show-Resumen
}
$base = "$KeycloakUrl/admin/realms/vetcat"
$subDe = @{}

foreach ($u in $usuarios) {
    try {
        $correo = $u.Correo
        $buscar = "$base/users?email=$([uri]::EscapeDataString($correo))&exact=true"
        # Invoke-RestMethod entrega un arreglo JSON como un solo objeto; ForEach-Object lo desenvuelve.
        $existente = @(Invoke-RestMethod -Uri $buscar -Headers $auth | ForEach-Object { $_ })
        $cuerpo = @{
            username = $correo; email = $correo; firstName = $u.Nombre; lastName = $u.Apellido
            enabled = $true; emailVerified = $true; requiredActions = @()
        } | ConvertTo-Json
        if ($existente.Count -eq 0) {
            Invoke-RestMethod -Method Post -Uri "$base/users" -Headers $auth -ContentType 'application/json' -Body $cuerpo | Out-Null
            $existente = @(Invoke-RestMethod -Uri $buscar -Headers $auth | ForEach-Object { $_ })
        } else {
            Invoke-RestMethod -Method Put -Uri "$base/users/$($existente[0].id)" -Headers $auth -ContentType 'application/json' -Body $cuerpo | Out-Null
        }
        $sub = $existente[0].id
        $subDe[$correo] = $sub
        Invoke-RestMethod -Method Put -Uri "$base/users/$sub/reset-password" -Headers $auth -ContentType 'application/json' `
            -Body (@{ type = 'password'; value = $Contrasena; temporary = $false } | ConvertTo-Json) | Out-Null

        if ($u.RolesRealm) {
            # Solo se asigna lo que falta: la segunda corrida no toca nada.
            $actuales = @(Invoke-RestMethod -Uri "$base/users/$sub/role-mappings/realm" -Headers $auth | ForEach-Object { $_ } |
                ForEach-Object { $_.name })
            $faltan = @($u.RolesRealm | Where-Object { $_ -notin $actuales } |
                ForEach-Object {
                    $rol = Invoke-RestMethod -Uri "$base/roles/$_" -Headers $auth
                    # Solo id y name: la descripción trae acentos y Windows PowerShell
                    # 5.1 la envía con una codificación que Keycloak rechaza (400).
                    @{ id = $rol.id; name = $rol.name }
                })
            if ($faltan.Count -gt 0) {
                Invoke-RestMethod -Method Post -Uri "$base/users/$sub/role-mappings/realm" -Headers $auth `
                    -ContentType 'application/json' -Body (ConvertTo-Json -InputObject $faltan -Depth 5) | Out-Null
            }
        }
        if ($u.Roles.Count -eq 0) {
            if ($u.RolesRealm) {
                Add-Resultado "3. $correo" 'OK' ("{0} (rol del realm, sin clínicas)" -f ($u.RolesRealm -join ', '))
            } else {
                # Su pertenencia la crea el canje y la quita codigo-vinculacion-demo.ps1 (paso 7).
                Add-Resultado "3. $correo" 'OK' 'sin clínicas'
            }
            continue
        }
        # El nombre sale en documentos como la receta (V12, #408).
        $nombre = "$($u.Nombre) $($u.Apellido)".Replace("'", "''")
        $filas = ($u.Roles | ForEach-Object { "('$sub', $($idDe[$_.Clinica]), '$($_.Rol)', '$nombre')" }) -join ",`n       "
        Invoke-Psql @"
INSERT INTO catalogo.usuario_clinica (keycloak_id, clinica_id, rol, nombre)
VALUES $filas
ON CONFLICT (keycloak_id, clinica_id, rol) DO UPDATE SET estado = 'ACTIVO', nombre = EXCLUDED.nombre;
SELECT 'ok';
"@ | Out-Null
        $detalle = ($u.Roles | ForEach-Object { "$($_.Rol) en $($_.Clinica)" }) -join ', '
        Add-Resultado "3. $correo" 'OK' $detalle
    } catch {
        Add-Resultado "3. $($u.Correo)" 'FALLA' $_.Exception.Message
    }
}

# --- 3b. Cuenta de servicio de la Admin API (#656) ------------------------------------
# Después de `down -v` el secreto del .env ya no sirve y el alta de clínica de la API
# respondería 503. No es falla de la semilla, pero conviene enterarse aquí.
. ([IO.Path]::Combine($raiz, 'scripts', 'comun', 'cuenta-servicio.ps1'))
$cuenta = Test-CuentaServicio -Entorno $entorno -KeycloakUrl $KeycloakUrl
switch ($cuenta.Estado) {
    'OK' { Add-Resultado '3b. Cuenta de servicio' 'OK' $cuenta.Detalle }
    'SIN_SECRETO' { Add-Resultado '3b. Cuenta de servicio' 'OK' $cuenta.Detalle }
    'RECHAZADO' {
        Add-Resultado '3b. Cuenta de servicio' 'AVISO' "$($cuenta.Detalle). Antes de arrancar la API corre: $ComandoCuentaServicio"
    }
    default { Add-Resultado '3b. Cuenta de servicio' 'AVISO' $cuenta.Detalle }
}

# --- 4. Propietarios y mascotas de la demo -----------------------------------------
# La ficha de #167 ya lee mascota de tenant/V1: con estos datos los pasos 4, 6 y 7
# tienen algo que enseñar aunque #169 no haya entrado.
$semilla = @(
    @{ Clinica = 'Veterinaria Norte'; Nombre = 'Ana Torres'; Telefono = '555 111 0001'; Correo = 'ana@demo.vetcat.dev'
       Mascotas = @(
           @{ Nombre = 'Luna'; Especie = 'GATO'; Raza = 'Mestiza'; Sexo = 'HEMBRA'; Nacimiento = '2021-03-15'; Peso = '4.20' },
           @{ Nombre = 'Rocky'; Especie = 'PERRO'; Raza = 'Labrador'; Sexo = 'MACHO'; Nacimiento = '2019-11-02'; Peso = '28.50' }
       ) },
    @{ Clinica = 'Veterinaria Norte'; Nombre = 'Beto Ruiz'; Telefono = '555 111 0002'; Correo = 'beto@demo.vetcat.dev'
       Mascotas = @(
           @{ Nombre = 'Michi'; Especie = 'GATO'; Raza = 'Siames'; Sexo = 'MACHO'; Nacimiento = '2022-07-20'; Peso = '3.80' }
       ) },
    @{ Clinica = 'Veterinaria Sur'; Nombre = 'Carla Mendez'; Telefono = '555 222 0001'; Correo = 'carla@demo.vetcat.dev'
       Mascotas = @(
           @{ Nombre = 'Nube'; Especie = 'PERRO'; Raza = 'Mestiza'; Sexo = 'HEMBRA'; Nacimiento = '2020-01-10'; Peso = '12.40' }
       ) }
)

foreach ($p in $semilla) {
    try {
        $esquema = (Invoke-Psql "SELECT esquema FROM catalogo.clinica WHERE id = $($idDe[$p.Clinica]);" | Select-Object -Last 1)
        if ($esquema -notmatch '^clinica_\d{3,}$') { throw "esquema inesperado: $esquema" }
        $nombre = $p.Nombre.Replace("'", "''")
        $telefono = $p.Telefono.Replace("'", "''")
        $correo = $p.Correo.Replace("'", "''")
        $propietarioId = Invoke-Psql @"
WITH nuevo AS (
    INSERT INTO $esquema.propietario (nombre, telefono, correo)
    SELECT '$nombre', '$telefono', '$correo'
    WHERE NOT EXISTS (
        SELECT 1 FROM $esquema.propietario
        WHERE telefono_normalizado = regexp_replace('$telefono', '\D', '', 'g')
    )
    RETURNING id
)
SELECT coalesce(
    (SELECT id FROM nuevo),
    (SELECT id FROM $esquema.propietario
     WHERE telefono_normalizado = regexp_replace('$telefono', '\D', '', 'g') LIMIT 1)
);
"@ | Select-Object -Last 1
        if (-not $propietarioId) { throw "no se pudo crear $($p.Nombre)" }
        foreach ($m in $p.Mascotas) {
            $mascota = $m.Nombre.Replace("'", "''")
            $raza = $m.Raza.Replace("'", "''")
            Invoke-Psql @"
INSERT INTO $esquema.mascota (propietario_id, nombre, especie, raza, sexo, fecha_nacimiento, peso_kg)
SELECT $propietarioId, '$mascota', '$($m.Especie)', '$raza', '$($m.Sexo)', DATE '$($m.Nacimiento)', $($m.Peso)
WHERE NOT EXISTS (
    SELECT 1 FROM $esquema.mascota
    WHERE propietario_id = $propietarioId AND nombre = '$mascota'
);
"@ | Out-Null
        }
        Add-Resultado "4. $($p.Nombre)" 'OK' ("$($p.Mascotas.Count) mascota(s) en $($p.Clinica)")
    } catch {
        Add-Resultado "4. $($p.Nombre)" 'FALLA' $_.Exception.Message
    }
}

# --- 5. Agenda de Norte (paso 8) -------------------------------------------------------
# El consultorio y el veterinario con horario todos los días, para que la cita
# del paso 8 caiga dentro del horario sea cual sea el día de la demo.
$paso8 = $null
$agendaNorte = $null
try {
    $norte = $idDe['Veterinaria Norte']
    $esquema = (Invoke-Psql "SELECT esquema FROM catalogo.clinica WHERE id = $norte;" | Select-Object -Last 1)
    if ($esquema -notmatch '^clinica_\d{3,}$') { throw "esquema inesperado: $esquema" }
    $consultorioId = Invoke-Psql @"
WITH nuevo AS (
    INSERT INTO $esquema.consultorio (nombre)
    SELECT 'Consultorio 1'
    WHERE NOT EXISTS (SELECT 1 FROM $esquema.consultorio WHERE nombre = 'Consultorio 1')
    RETURNING id
)
SELECT coalesce((SELECT id FROM nuevo), (SELECT min(id) FROM $esquema.consultorio WHERE nombre = 'Consultorio 1'));
"@ | Select-Object -Last 1
    Invoke-Psql @"
INSERT INTO $esquema.horario_consultorio (consultorio_id, dia_semana, inicio, fin)
SELECT $consultorioId, d, '08:00', '20:00' FROM generate_series(1, 7) AS d
WHERE NOT EXISTS (
    SELECT 1 FROM $esquema.horario_consultorio h
    WHERE h.consultorio_id = $consultorioId AND h.dia_semana = d AND h.fecha_excepcion IS NULL
);
SELECT 'ok';
"@ | Out-Null
    $sub = $subDe['dos.clinicas@vetcat.dev']
    if (-not $sub) { throw 'no se creó dos.clinicas@vetcat.dev (ver paso 3)' }
    $veterinarioId = Invoke-Psql "SELECT id FROM catalogo.usuario_clinica WHERE keycloak_id = '$sub' AND clinica_id = $norte AND rol = 'veterinario' AND estado = 'ACTIVO';" | Select-Object -Last 1
    if (-not $veterinarioId) { throw 'no se encontró el veterinario de dos.clinicas@vetcat.dev en Norte' }
    # Sin horario del veterinario no hay franjas (#562, CON-006). Se siembra
    # 08:00-20:00 los 7 días, en hora local de la clínica: la API interpreta
    # estos `time` con la zona de la clínica. Es idempotente: crea el día que
    # falta, ajusta el que tiene una sola fila activa y deja intacto el que ya
    # está configurado a mano con varias (unificarlas podría solaparse).
    Invoke-Psql @"
INSERT INTO $esquema.horario_veterinario (veterinario_id, dia_semana, inicio, fin)
SELECT $veterinarioId, d, '08:00', '20:00'
FROM generate_series(1, 7) AS d
WHERE NOT EXISTS (
    SELECT 1 FROM $esquema.horario_veterinario h
    WHERE h.veterinario_id = $veterinarioId AND h.dia_semana = d AND h.activo
);

UPDATE $esquema.horario_veterinario h
SET inicio = '08:00', fin = '20:00', actualizado_en = now()
WHERE h.veterinario_id = $veterinarioId AND h.activo
  AND (h.inicio <> '08:00' OR h.fin <> '20:00')
  AND (SELECT count(*) FROM $esquema.horario_veterinario h2
       WHERE h2.veterinario_id = $veterinarioId AND h2.dia_semana = h.dia_semana AND h2.activo) = 1;

SELECT count(*) FROM $esquema.horario_veterinario
WHERE veterinario_id = $veterinarioId AND activo;
"@ | Out-Null
    $agendaNorte = @{ Esquema = $esquema; VeterinarioId = $veterinarioId; ConsultorioId = $consultorioId }
    $mascotaId = Invoke-Psql @"
SELECT m.id FROM $esquema.mascota m JOIN $esquema.propietario p ON p.id = m.propietario_id
WHERE m.nombre = 'Luna' AND p.telefono_normalizado = '5551110001' LIMIT 1;
"@ | Select-Object -Last 1
    if (-not $veterinarioId -or -not $mascotaId) { throw "faltan datos: veterinarioId=$veterinarioId mascotaId=$mascotaId" }
    $paso8 = "veterinarioId=$veterinarioId, consultorioId=$consultorioId, mascotaId=$mascotaId (Luna)"
    Add-Resultado '5. Agenda de Norte' 'OK' "consultorio $consultorioId y veterinario $veterinarioId con horario de 08:00 a 20:00 todos los días"
} catch {
    Add-Resultado '5. Agenda de Norte' 'FALLA' $_.Exception.Message
}

# --- 6. Portal: el cliente ya vinculado a Ana Torres -----------------------------------
# Lo mismo que deja un canje: la fila en vinculacion_portal. La pertenencia de cliente
# en Norte ya la creó el paso 3. Si la ficha ya tiene otra cuenta, no se toca.
try {
    $norte = $idDe['Veterinaria Norte']
    $esquema = (Invoke-Psql "SELECT esquema FROM catalogo.clinica WHERE id = $norte;" | Select-Object -Last 1)
    if ($esquema -notmatch '^clinica_\d{3,}$') { throw "esquema inesperado: $esquema" }
    $sub = $subDe['cliente@vetcat.dev']
    if (-not $sub) { throw 'no se creó cliente@vetcat.dev (ver paso 3)' }
    $cuenta = Invoke-Psql @"
INSERT INTO $esquema.vinculacion_portal (propietario_id, keycloak_id)
SELECT p.id, '$sub' FROM $esquema.propietario p WHERE p.telefono_normalizado = '5551110001'
ON CONFLICT (propietario_id) DO NOTHING;
SELECT v.keycloak_id FROM $esquema.vinculacion_portal v
JOIN $esquema.propietario p ON p.id = v.propietario_id
WHERE p.telefono_normalizado = '5551110001';
"@ | Select-Object -Last 1
    if ($cuenta -ne $sub) { throw "la ficha de Ana Torres ya está vinculada a otra cuenta ($cuenta)" }
    Add-Resultado '6. Portal' 'OK' 'cliente@vetcat.dev vinculado a Ana Torres (Luna y Rocky) en Norte'
} catch {
    Add-Resultado '6. Portal' 'FALLA' $_.Exception.Message
}

# --- 7. Código de vinculación de un solo uso -------------------------------------------
$codigo = $null
$salida = & ([IO.Path]::Combine($raiz, 'scripts', 'codigo-vinculacion-demo.ps1')) `
    -EnvFile $EnvFile -ComposeFile $ComposeFile -KeycloakUrl $KeycloakUrl -SoloCodigo
if ($LASTEXITCODE -eq 0 -and $salida) {
    $codigo = "$($salida | Select-Object -Last 1)".Trim()
    Add-Resultado '7. Código de vinculación' 'OK' "$codigo para Beto Ruiz en Norte (vence en 2 días)"
} else {
    Add-Resultado '7. Código de vinculación' 'FALLA' 'codigo-vinculacion-demo.ps1 falló (detalle arriba)'
}

# --- Verificación: la agenda de la demo sí ofrece franjas -----------------------------
# El paso 8 y la app dependen de que el veterinario tenga horario y de que cruce
# con el del consultorio. Se valida con la misma regla que DisponibilidadService:
# franjas de 30 minutos del consultorio contenidas en el horario del veterinario.
try {
    if (-not $agendaNorte) { throw 'no se sembró la agenda de Norte (ver paso 5)' }
    $esquema = $agendaNorte.Esquema
    $veterinarioId = $agendaNorte.VeterinarioId
    $consultorioId = $agendaNorte.ConsultorioId
    $activos = Invoke-Psql "SELECT count(*) FROM $esquema.horario_veterinario WHERE veterinario_id = $veterinarioId AND activo;" | Select-Object -Last 1
    if ([int]$activos -lt 1) { throw "el veterinario $veterinarioId no tiene horario activo" }
    $franjas = Invoke-Psql @"
WITH consultorio AS (
    SELECT h.dia_semana, h.inicio, h.fin
    FROM $esquema.horario_consultorio h
    WHERE h.consultorio_id = $consultorioId AND h.activo
      AND h.fecha_excepcion IS NULL AND NOT h.es_cierre
), franjas AS (
    SELECT c.dia_semana, g AS inicio
    FROM consultorio c
    CROSS JOIN LATERAL generate_series(
        timestamp '2000-01-01' + c.inicio,
        timestamp '2000-01-01' + c.fin - interval '30 minutes',
        interval '30 minutes') AS g
)
SELECT count(*)
FROM franjas f
WHERE EXISTS (
    SELECT 1 FROM $esquema.horario_veterinario v
    WHERE v.veterinario_id = $veterinarioId AND v.activo
      AND v.dia_semana = f.dia_semana
      AND f.inicio::time >= v.inicio
      AND (f.inicio + interval '30 minutes')::time <= v.fin
);
"@ | Select-Object -Last 1
    if ([int]$franjas -lt 1) { throw 'la consulta de disponibilidad no tendría franjas' }
    Add-Resultado 'Verificación de agenda' 'OK' "$activos horario(s) activo(s) y $franjas franja(s) de 30 min en la semana"
} catch {
    Add-Resultado 'Verificación de agenda' 'FALLA' $_.Exception.Message
}

Write-Host ''
Write-Host "Contraseña de los cinco usuarios: $Contrasena" -ForegroundColor Cyan
Write-Host 'Plataforma: plataforma@vetcat.dev entra a la consola (http://localhost:8081) y ve «Clínicas de la plataforma».' -ForegroundColor Cyan
if ($codigo) {
    Write-Host "Canje: entra con sin.clinica@vetcat.dev y escribe $codigo. Sirve una vez; otro: .\scripts\codigo-vinculacion-demo.ps1" -ForegroundColor Cyan
}
Write-Host "Propietarios de demo: 2 en Norte y 1 en Sur, con mascotas. El 404 del paso 6 se enseña con Beto (id 2)." -ForegroundColor Cyan
if ($paso8) {
    Write-Host "Paso 8: POST /api/v1/citas en Norte con $paso8." -ForegroundColor Cyan
}
Write-Host 'App: ver Get-Help .\scripts\sembrar-demo.ps1 -Full (adb reverse y API_BASE_URL con /api/v1).' -ForegroundColor Cyan
Show-Resumen
