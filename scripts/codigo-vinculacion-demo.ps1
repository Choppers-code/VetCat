<#
.SYNOPSIS
    Genera en local un código de vinculación de un solo uso para una ficha de
    propietario (IDA-008) y deja la cuenta de demo «sin clínicas» lista para
    canjearlo.

.DESCRIPTION
    El código lo genera normalmente la recepción desde la ficha del propietario
    (POST /portal/propietarios/{id}/codigo-vinculacion). Este script hace lo
    mismo directo en la base, sin la API ni la app, para probar el canje
    (POST /sesion/vinculaciones) cuantas veces haga falta:

      1. Devuelve sin.clinica@vetcat.dev a «sin clínicas»: pone INACTIVO todas
         sus pertenencias y borra sus vinculaciones de portal en cada clínica.
      2. Caduca los códigos pendientes de la ficha, como hace la API al generar
         uno nuevo.
      3. Crea el código con las mismas reglas que CodigosDeVinculacion: 10
         caracteres sin 0, O, 1, I ni L; solo se guarda su SHA-256 y vence en
         2 días.
      4. Imprime el código como lo ve la persona: XXXXX-XXXXX.

    Por defecto la ficha es Beto Ruiz en Veterinaria Norte, que no tiene cuenta.
    Casos para probar el canje (respuesta de POST /sesion/vinculaciones):

      200  sin.clinica@vetcat.dev canjea el código de Beto: entra a Norte como
           cliente y ve a Michi.
      422  el mismo código otra vez, un código inventado o uno vencido:
           «El código no es válido o ya venció».
      409  un código de Ana Torres (-Telefono '555 111 0001'), cuya ficha ya es de
           cliente@vetcat.dev: «Este propietario ya está vinculado a otra cuenta».
           La API no deja generar ese código; el script sí, solo para este caso.

    Solo para local: se niega a correr contra un Keycloak que no esté en
    localhost. Necesita haber corrido antes sembrar-demo.ps1.

.PARAMETER Clinica
    Nombre de la clínica. Por defecto «Veterinaria Norte».

.PARAMETER Telefono
    Teléfono de la ficha, como en sembrar-demo.ps1. Por defecto el de Beto Ruiz.

.PARAMETER SoloCodigo
    Escribe en la salida solo el código; lo usa sembrar-demo.ps1.

.EXAMPLE
    .\scripts\codigo-vinculacion-demo.ps1

.EXAMPLE
    .\scripts\codigo-vinculacion-demo.ps1 -Telefono '555 111 0001'
#>
[CmdletBinding()]
param(
    [string]$Clinica = 'Veterinaria Norte',
    [string]$Telefono = '555 111 0002',
    [string]$EnvFile = '',
    [string]$ComposeFile = '',
    [string]$KeycloakUrl = '',
    [switch]$SoloCodigo
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)

$CuentaSinClinica = 'sin.clinica@vetcat.dev'
# El mismo alfabeto y la misma longitud que CodigosDeVinculacion.java.
$Alfabeto = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'
$Longitud = 10

function Fallar([string]$Mensaje) {
    Write-Host "[FALLA] $Mensaje" -ForegroundColor Red
    exit 1
}

# --- Configuración desde .env (igual que sembrar-demo.ps1) -------------------------
$raiz = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
if (-not $EnvFile) { $EnvFile = [IO.Path]::Combine($raiz, 'infrastructure', 'docker', '.env') }
if (-not $ComposeFile) { $ComposeFile = [IO.Path]::Combine($raiz, 'infrastructure', 'docker', 'compose.yaml') }
if (-not (Test-Path $EnvFile)) { Fallar "No encuentro $EnvFile. Copia .env.example a .env primero." }
$entorno = @{}
foreach ($linea in Get-Content $EnvFile -Encoding UTF8) {
    if ($linea -match '^\s*([A-Z][A-Z0-9_]*)=(.*)$') { $entorno[$Matches[1]] = $Matches[2].Trim() }
}
if (-not $KeycloakUrl) {
    $puerto = if ($entorno['KEYCLOAK_PORT']) { $entorno['KEYCLOAK_PORT'] } else { '8080' }
    $KeycloakUrl = "http://localhost:$puerto"
}
$KeycloakUrl = $KeycloakUrl.TrimEnd('/')
if (([uri]$KeycloakUrl).Host -notin @('localhost', '127.0.0.1')) {
    Fallar "Este script solo trabaja con un Keycloak local; recibí $KeycloakUrl."
}

function Invoke-Psql([string]$Sql) {
    $usuario = $entorno['VETCAT_DB_USER']; $base = $entorno['VETCAT_DB']
    $salida = $Sql | & docker compose -f $ComposeFile --env-file $EnvFile exec -T postgres `
        psql -U $usuario -d $base -v ON_ERROR_STOP=1 -tA -q 2>&1
    if ($LASTEXITCODE -ne 0) { throw "psql falló: $salida" }
    return @($salida | ForEach-Object { "$_".Trim() } | Where-Object { $_ -ne '' })
}

function New-Codigo {
    # Rechazo de bytes >= 248 (8 vueltas completas de 31 letras) para que todas
    # salgan con la misma probabilidad. Funciona también en Windows PowerShell 5.1.
    $azar = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    $byte = New-Object byte[] 1
    $codigo = New-Object System.Text.StringBuilder
    while ($codigo.Length -lt $Longitud) {
        $azar.GetBytes($byte)
        if ($byte[0] -lt 248) { [void]$codigo.Append($Alfabeto[$byte[0] % $Alfabeto.Length]) }
    }
    $azar.Dispose()
    return $codigo.ToString()
}

function Get-Resumen([string]$Codigo) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $bytes = $sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($Codigo))
    $sha.Dispose()
    return (($bytes | ForEach-Object { $_.ToString('x2') }) -join '')
}

try {
    # --- Clínica y ficha -----------------------------------------------------------
    $nombreClinica = $Clinica.Replace("'", "''")
    $fila = Invoke-Psql "SELECT id || '|' || esquema || '|' || zona_horaria FROM catalogo.clinica WHERE nombre = '$nombreClinica' ORDER BY id LIMIT 1;" |
        Select-Object -Last 1
    if (-not $fila) { Fallar "No existe la clínica «$Clinica». Corre sembrar-demo.ps1 primero." }
    $clinicaId, $esquema, $zona = $fila -split '\|'
    if ($esquema -notmatch '^clinica_\d{3,}$') { Fallar "esquema inesperado: $esquema" }
    if ($zona -notmatch '^[A-Za-z_]+(/[A-Za-z0-9_+-]+)*$') { Fallar "zona horaria inesperada: $zona" }

    $digitos = ($Telefono -replace '\D', '')
    $ficha = Invoke-Psql @"
SELECT p.id || '|' || p.nombre || '|' || coalesce(v.keycloak_id::text, '')
FROM $esquema.propietario p
LEFT JOIN $esquema.vinculacion_portal v ON v.propietario_id = p.id
WHERE p.telefono_normalizado = '$digitos' AND p.activo
LIMIT 1;
"@ | Select-Object -Last 1
    if (-not $ficha) { Fallar "No hay ficha activa con teléfono $Telefono en «$Clinica»." }
    $propietarioId, $propietario, $cuentaDeLaFicha = $ficha -split '\|'

    $creador = Invoke-Psql @"
SELECT keycloak_id FROM catalogo.usuario_clinica
WHERE clinica_id = $clinicaId AND rol IN ('clinica_admin', 'recepcionista') AND estado = 'ACTIVO'
ORDER BY id LIMIT 1;
"@ | Select-Object -Last 1
    if (-not $creador) { Fallar "«$Clinica» no tiene clinica_admin ni recepcionista activo que firme el código." }

    # --- 1. sin.clinica@vetcat.dev vuelve a «sin clínicas» ----------------------------
    $admin = Invoke-RestMethod -Method Post -Uri "$KeycloakUrl/realms/master/protocol/openid-connect/token" `
        -ContentType 'application/x-www-form-urlencoded' -Body @{
            grant_type = 'password'; client_id = 'admin-cli'
            username = $entorno['KEYCLOAK_ADMIN']; password = $entorno['KEYCLOAK_ADMIN_PASSWORD']
        }
    $auth = @{ Authorization = "Bearer $($admin.access_token)" }
    $buscar = "$KeycloakUrl/admin/realms/vetcat/users?email=$([uri]::EscapeDataString($CuentaSinClinica))&exact=true"
    $usuario = @(Invoke-RestMethod -Uri $buscar -Headers $auth | ForEach-Object { $_ })
    if ($usuario.Count -eq 0) { Fallar "No existe $CuentaSinClinica en Keycloak. Corre sembrar-demo.ps1 primero." }
    $sub = $usuario[0].id

    $esquemas = Invoke-Psql @"
SELECT c.esquema FROM catalogo.clinica c
JOIN catalogo.migracion_tenant m ON m.esquema = c.esquema
WHERE m.version_aplicada IS NOT NULL;
"@
    $borradas = 0
    foreach ($e in $esquemas) {
        if ($e -notmatch '^clinica_\d{3,}$') { continue }
        $n = Invoke-Psql @"
WITH borradas AS (DELETE FROM $e.vinculacion_portal WHERE keycloak_id = '$sub' RETURNING 1)
SELECT count(*) FROM borradas;
"@ | Select-Object -Last 1
        $borradas += [int]$n
    }
    $inactivas = Invoke-Psql @"
WITH cambiadas AS (
    UPDATE catalogo.usuario_clinica SET estado = 'INACTIVO'
    WHERE keycloak_id = '$sub' AND estado = 'ACTIVO'
    RETURNING 1
)
SELECT count(*) FROM cambiadas;
"@ | Select-Object -Last 1
    if (-not $SoloCodigo) {
        Write-Host "[OK] $CuentaSinClinica sin clínicas ($inactivas pertenencia(s) desactivada(s), $borradas vinculación(es) borrada(s))" -ForegroundColor Green
    }

    # La ficha pudo quedar vinculada a otra cuenta por un canje anterior.
    if ($cuentaDeLaFicha -eq $sub) { $cuentaDeLaFicha = '' }
    if ($cuentaDeLaFicha) {
        Write-Host "Aviso: la ficha de $propietario ya tiene cuenta ($cuentaDeLaFicha): canjear este código da 409." -ForegroundColor Yellow
    }

    # --- 2 y 3. Caducar los pendientes y crear el código -------------------------------
    $codigo = New-Codigo
    $resumen = Get-Resumen $codigo
    $vence = Invoke-Psql @"
UPDATE catalogo.codigo_vinculacion SET expira_en = GREATEST(creado_en, now())
WHERE clinica_id = $clinicaId AND propietario_id = $propietarioId
  AND usado_en IS NULL AND expira_en > now();
INSERT INTO catalogo.codigo_vinculacion (clinica_id, propietario_id, codigo_hash, creado_por, expira_en)
VALUES ($clinicaId, $propietarioId, '$resumen', '$creador', now() + interval '2 days')
RETURNING to_char(expira_en AT TIME ZONE '$zona', 'YYYY-MM-DD HH24:MI');
"@ | Select-Object -Last 1
} catch {
    Fallar $_.Exception.Message
}

# --- 4. El código como lo ve la persona ----------------------------------------------
$paraMostrar = $codigo.Substring(0, $Longitud / 2) + '-' + $codigo.Substring($Longitud / 2)
if ($SoloCodigo) {
    Write-Output $paraMostrar
    exit 0
}
Write-Host "[OK] Código para $propietario en $Clinica, vence el $vence (hora de la clínica):" -ForegroundColor Green
Write-Host ''
Write-Host "    $paraMostrar" -ForegroundColor Cyan
Write-Host ''
Write-Host "Entra en la app con $CuentaSinClinica, elige vincular cuenta y escríbelo. Sirve una sola vez." -ForegroundColor Cyan
exit 0
