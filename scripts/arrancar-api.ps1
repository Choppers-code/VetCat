<#
.SYNOPSIS
    Arranca la API en local con la configuración del .env, en un solo comando.

.DESCRIPTION
    Hace lo mismo que los pasos a mano de la prueba de arranque desde cero:

      1. Carga en esta terminal las variables de infrastructure\docker\.env
         (VETCAT_TOKEN_CLAVE, VETCAT_DB_PASSWORD, VETCAT_DB_URL, ...). Si el .env
         no trae VETCAT_DB_URL, la arma con POSTGRES_PORT. Si no trae
         VETCAT_MIGRACIONES_TENANT, la apunta a database\migrations\tenant del
         repo con ruta absoluta: bootRun corre dentro de backend\ y la ruta
         relativa por defecto no existiría (#572).
      2. Fija SERVER_PORT (8090 por defecto): Keycloak ya ocupa el 8080 y la app
         espera la API en el 8090 (adb reverse tcp:8090 tcp:8090).
      3. Comprueba que el puerto esté libre y que la clave del token tenga 32
         bytes o más; si no, se detiene antes de compilar.
      4. Compara las migraciones del repo con las aplicadas en la base: el
         catálogo (database/migrations/catalogo) y el esquema de cada clínica
         activa (database/migrations/tenant). La API nunca migra el catálogo, así
         que con la base atrasada arranca y falla después, en la primera consulta
         que toque una columna nueva. Si falta algo, dice qué comando correr y se
         detiene.
      5. Si el .env trae VETCAT_KEYCLOAK_ADMIN_SECRETO, pide un token
         client_credentials con él. Después de `down -v` ese secreto ya no
         sirve y el alta de clínica respondería 503 (#656): si Keycloak lo
         rechaza, dice qué comando correr y se detiene. También avisa si falta
         VETCAT_BFF_CLIENTE_SECRETO: la API arranca, pero el login de la
         consola respondería 503 (ADR-0013).
      6. Corre .\gradlew.bat bootRun dentro de backend\.

    Las variables quedan en la terminal desde la que se corre (igual que al
    cargarlas a mano). Solo para local.

.PARAMETER Puerto
    Puerto de la API. Por defecto 8090.

.PARAMETER IgnorarMigraciones
    Arranca aunque falten migraciones. Útil si a propósito se prueba contra una
    base vieja. No salta el caso de la base apagada: sin ella la API no arranca.

.PARAMETER IgnorarCuentaServicio
    Arranca aunque Keycloak rechace el secreto de la cuenta de servicio. El
    alta de clínica fallará con 503 hasta recrearla.

.EXAMPLE
    .\scripts\arrancar-api.ps1

.EXAMPLE
    .\scripts\arrancar-api.ps1 -Puerto 8091

.NOTES
    Antes, con Docker Desktop abierto:

        docker compose -f infrastructure\docker\compose.yaml --env-file infrastructure\docker\.env up -d postgres postgres-init keycloak mailpit

    Si el servicio `api` del compose está arriba, deténlo antes:
        docker compose -f infrastructure\docker\compose.yaml stop api

    Para detener la API: Ctrl+C en esta terminal.
#>
[CmdletBinding()]
param(
    [int]$Puerto = 8090,
    [string]$EnvFile = '',
    [string]$ComposeFile = '',
    [switch]$IgnorarMigraciones,
    [switch]$IgnorarCuentaServicio
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)

function Write-Paso([string]$Texto) { Write-Host "-> $Texto" -ForegroundColor Cyan }
function Write-Aviso([string]$Texto) { Write-Host "   $Texto" -ForegroundColor Yellow }
function Stop-Script([string]$Texto) {
    Write-Host ''
    Write-Host $Texto -ForegroundColor Red
    exit 1
}

# --- Rutas ------------------------------------------------------------------------
# En Windows PowerShell 5.1, $PSScriptRoot llega vacío a los valores por defecto
# de param(); por eso las rutas se resuelven aquí, a partir de la raíz del repo.
$raiz = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
if (-not $EnvFile) { $EnvFile = [IO.Path]::Combine($raiz, 'infrastructure', 'docker', '.env') }
if (-not $ComposeFile) { $ComposeFile = [IO.Path]::Combine($raiz, 'infrastructure', 'docker', 'compose.yaml') }
$backend = [IO.Path]::Combine($raiz, 'backend')
if (-not (Test-Path $EnvFile)) { Stop-Script "No encuentro $EnvFile. Copia .env.example a .env primero." }

# --- 1. Variables del .env --------------------------------------------------------
Write-Paso "Cargo las variables de $EnvFile"
$entorno = @{}
foreach ($linea in Get-Content $EnvFile -Encoding UTF8) {
    if ($linea -match '^\s*([A-Z][A-Z0-9_]*)=(.*)$') {
        $entorno[$Matches[1]] = $Matches[2].Trim()
        Set-Item -Path "env:$($Matches[1])" -Value $Matches[2].Trim()
    }
}
if (-not $entorno['VETCAT_DB_URL']) {
    $puertoDb = if ($entorno['POSTGRES_PORT']) { $entorno['POSTGRES_PORT'] } else { '5432' }
    $base = if ($entorno['VETCAT_DB']) { $entorno['VETCAT_DB'] } else { 'vetcat_db' }
    $env:VETCAT_DB_URL = "jdbc:postgresql://localhost:$puertoDb/$base"
    Write-Aviso "El .env no trae VETCAT_DB_URL; uso $env:VETCAT_DB_URL"
}
# La API migra el esquema de cada clínica nueva desde VETCAT_MIGRACIONES_TENANT. Su valor
# por defecto es relativo al directorio de trabajo, y bootRun corre dentro de backend\,
# donde database\migrations\tenant no existe: el alta fallaría (#572).
if (-not $env:VETCAT_MIGRACIONES_TENANT) {
    $tenant = [IO.Path]::Combine($raiz, 'database', 'migrations', 'tenant')
    if (-not (Test-Path $tenant)) { Stop-Script "No encuentro las migraciones de tenant en $tenant." }
    $env:VETCAT_MIGRACIONES_TENANT = 'filesystem:' + $tenant.Replace('\', '/')
}
Write-Host ("   {0} variables cargadas. Migraciones de tenant: {1}" -f $entorno.Count, $env:VETCAT_MIGRACIONES_TENANT)

# --- 2 y 3. Puerto y clave --------------------------------------------------------
$env:SERVER_PORT = "$Puerto"
Write-Paso "SERVER_PORT=$Puerto"

$ocupado = $false
$cliente = New-Object System.Net.Sockets.TcpClient
try {
    $intento = $cliente.BeginConnect('127.0.0.1', $Puerto, $null, $null)
    if ($intento.AsyncWaitHandle.WaitOne(500) -and $cliente.Connected) { $ocupado = $true }
} catch { } finally { $cliente.Close() }
if ($ocupado) {
    Stop-Script ("El puerto $Puerto ya está ocupado. ¿Hay otra API en otra terminal o el contenedor api del compose? " +
        "Detén el contenedor con 'docker compose -f infrastructure\docker\compose.yaml stop api' o usa -Puerto con otro número.")
}

$clave = $env:VETCAT_TOKEN_CLAVE
if (-not $clave -or [Text.Encoding]::UTF8.GetByteCount($clave) -lt 32) {
    Stop-Script "VETCAT_TOKEN_CLAVE falta o tiene menos de 32 bytes en $EnvFile; la API no arrancaría."
}

# --- 4. Migraciones ---------------------------------------------------------------
function Invoke-Psql([string]$Sql) {
    # docker compose escribe avisos en stderr; con 'Stop', Windows PowerShell 5.1
    # los tomaría como error. Aquí se decide por el código de salida.
    $ErrorActionPreference = 'Continue'
    $salida = $Sql | & docker compose -f $ComposeFile --env-file $EnvFile exec -T postgres `
        psql -U $entorno['VETCAT_DB_USER'] -d $entorno['VETCAT_DB'] -v ON_ERROR_STOP=1 -tA -q 2>&1
    $codigo = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($codigo -ne 0) { throw ((@($salida) | ForEach-Object { "$_" }) -join ' ') }
    return @($salida | ForEach-Object { "$_".Trim() } | Where-Object { $_ -ne '' })
}
function Get-UltimaVersion([string]$Carpeta) {
    $versiones = Get-ChildItem -Path $Carpeta -Filter 'V*__*.sql' |
        ForEach-Object { if ($_.Name -match '^V(\d+)__') { [int]$Matches[1] } }
    return ($versiones | Measure-Object -Maximum).Maximum
}

$comandoCatalogo = 'docker compose -f infrastructure\docker\compose.yaml --env-file infrastructure\docker\.env run --rm migraciones'
$faltan = New-Object System.Collections.Generic.List[string]
Write-Paso 'Reviso las migraciones de la base'
try {
    $esperadaCatalogo = Get-UltimaVersion ([IO.Path]::Combine($raiz, 'database', 'migrations', 'catalogo'))
    $esperadaTenant = Get-UltimaVersion ([IO.Path]::Combine($raiz, 'database', 'migrations', 'tenant'))

    $historial = Invoke-Psql "SELECT to_regclass('catalogo.flyway_schema_history') IS NOT NULL;" | Select-Object -Last 1
    $aplicadaCatalogo = 0
    if ($historial -eq 't') {
        $aplicadaCatalogo = [int](Invoke-Psql @"
SELECT coalesce(max(version::int), 0) FROM catalogo.flyway_schema_history
WHERE success AND version IS NOT NULL;
"@ | Select-Object -Last 1)
    }
    if ($aplicadaCatalogo -lt $esperadaCatalogo) {
        $faltan.Add("Catálogo: la base va en V$aplicadaCatalogo y el repo en V$esperadaCatalogo.")
    } else {
        Write-Host "   Catálogo al día (V$aplicadaCatalogo)."
    }

    if ($historial -eq 't') {
        $esquemas = Invoke-Psql "SELECT esquema FROM catalogo.clinica WHERE estado = 'ACTIVA' ORDER BY id;"
        foreach ($esquema in $esquemas) {
            if ($esquema -notmatch '^clinica_\d{3,}$') { continue }
            $tiene = Invoke-Psql "SELECT to_regclass('$esquema.flyway_schema_history') IS NOT NULL;" | Select-Object -Last 1
            $aplicada = 0
            if ($tiene -eq 't') {
                $aplicada = [int](Invoke-Psql @"
SELECT coalesce(max(version::int), 0) FROM $esquema.flyway_schema_history
WHERE success AND version IS NOT NULL;
"@ | Select-Object -Last 1)
            }
            if ($aplicada -lt $esperadaTenant) {
                $faltan.Add("Esquema ${esquema}: va en V$aplicada y el repo en V$esperadaTenant.")
            }
        }
        if (@($esquemas).Count -and -not ($faltan | Where-Object { $_ -like 'Esquema*' })) {
            Write-Host ("   {0} esquema(s) de clínica al día (V{1})." -f @($esquemas).Count, $esperadaTenant)
        }
    }
} catch {
    # Sin base la API tampoco arrancaría: -IgnorarMigraciones no salta este caso,
    # solo el de la base atrasada.
    Stop-Script ("No pude conectarme a la base: $($_.Exception.Message)`n" +
        "Levanta la infraestructura y vuelve a correr este script:`n" +
        "   docker compose -f infrastructure\docker\compose.yaml --env-file infrastructure\docker\.env up -d postgres postgres-init keycloak mailpit")
}

if ($faltan.Count) {
    foreach ($f in $faltan) { Write-Aviso "Falta migrar. $f" }
    Write-Host ''
    Write-Host 'Desde la raíz del repo:' -ForegroundColor Yellow
    if ($faltan | Where-Object { $_ -like 'Catálogo*' }) { Write-Host "   $comandoCatalogo" -ForegroundColor Yellow }
    Write-Host '   .\scripts\migrar-esquemas.ps1   (o .\scripts\sembrar-demo.ps1, que también migra)' -ForegroundColor Yellow
    if (-not $IgnorarMigraciones) {
        Stop-Script 'No arranco la API con la base atrasada. Para hacerlo de todos modos: -IgnorarMigraciones'
    }
    Write-Aviso 'Sigo por -IgnorarMigraciones.'
}

# --- 5. Cuenta de servicio de la Admin API -----------------------------------------
. ([IO.Path]::Combine($raiz, 'scripts', 'comun', 'cuenta-servicio.ps1'))
Write-Paso 'Reviso la cuenta de servicio de Keycloak'
$cuenta = Test-CuentaServicio -Entorno $entorno
switch ($cuenta.Estado) {
    'OK' { Write-Host "   Cuenta de servicio al día: $($cuenta.Detalle)." }
    'SIN_SECRETO' { Write-Host "   Sin secreto en el .env: la API usa el usuario admin (solo local)." }
    'SIN_KEYCLOAK' {
        # La API arranca sin Keycloak; lo que falla después es el inicio de sesión.
        Write-Aviso "No pude comprobarla: $($cuenta.Detalle)"
        Write-Aviso '¿Está arriba el stack? Sin Keycloak nadie podrá iniciar sesión.'
    }
    'RECHAZADO' {
        Write-Aviso "La cuenta de servicio ya no sirve: $($cuenta.Detalle)."
        Write-Aviso 'Con ella el alta de clínica respondería 503.'
        Write-Host ''
        Write-Host 'Desde la raíz del repo, recrea el cliente y guarda el secreto nuevo en el .env:' -ForegroundColor Yellow
        Write-Host "   $ComandoCuentaServicio" -ForegroundColor Yellow
        Write-Host 'Después vuelve a correr este script.' -ForegroundColor Yellow
        if (-not $IgnorarCuentaServicio) {
            Stop-Script 'No arranco la API con la cuenta de servicio rota. Para hacerlo de todos modos: -IgnorarCuentaServicio'
        }
        Write-Aviso 'Sigo por -IgnorarCuentaServicio.'
    }
}

# --- 5b. Secreto del BFF de login -------------------------------------------------
if (-not $entorno['VETCAT_BFF_CLIENTE_SECRETO']) {
    Write-Aviso 'Falta VETCAT_BFF_CLIENTE_SECRETO: el login de la consola responderá 503.'
    Write-Aviso 'Créalo con: .scriptscliente-bff-keycloak.ps1 -ActualizarEnv'
} else {
    Write-Host '   Secreto del BFF de login presente.'
}

# --- 6. bootRun -------------------------------------------------------------------
Write-Paso "Arranco la API en http://localhost:$Puerto/api/v1 (Ctrl+C para detenerla)"
Write-Host ''
Push-Location $backend
try {
    & .\gradlew.bat bootRun
    $codigo = $LASTEXITCODE
} finally {
    Pop-Location
}
exit $codigo
