<#
.SYNOPSIS
    Prueba local de punta a punta del respaldo y la restauración de una clínica.

.DESCRIPTION
    Contra el compose de desarrollo (stack levantado y catálogo migrado):

      1. Crea (o reutiliza) un usuario de prueba en Keycloak.
      2. Crea la clínica «Clinica prueba respaldo 514», migra su esquema, le da
         una pertenencia y siembra un propietario y una mascota.
      3. Toma una huella: fila de catálogo, pertenencia y, por tabla, filas y
         md5 de su contenido.
      4. Respalda la clínica con respaldar.ps1 -Clinica y mide el tiempo.
      5. Borra el esquema y las filas de catálogo de esa clínica.
      6. La restaura con restaurar-clinica.ps1 -Forzar y mide el tiempo.
      7. Vuelve a tomar la huella y la compara: tiene que ser idéntica.

    Al terminar limpia la clínica y el usuario de prueba, salvo -Mantener. La
    contraseña del respaldo de la prueba se genera al vuelo y no se imprime.

.PARAMETER Destino
    Carpeta donde la prueba crea una subcarpeta única. Debe ser temporal o
    llamarse *prueba*, *test*, *tmp* o *temp*: la prueba borra solo esa
    subcarpeta, nunca esta carpeta. Por defecto, la carpeta temporal del sistema.

.PARAMETER Mantener
    No borra la clínica restaurada, el usuario de Keycloak ni los respaldos, para
    poder inspeccionarlos.

.EXAMPLE
    .\scripts\probar-respaldo-clinica.ps1

.EXAMPLE
    .\scripts\probar-respaldo-clinica.ps1 -Mantener
#>
[CmdletBinding()]
param(
    [string]$EnvFile = '',
    [string]$ComposeFile = '',
    [string]$KeycloakUrl = '',
    [string]$Destino = '',
    [switch]$Mantener
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)

$NombreClinica = 'Clinica prueba respaldo 514'
$CorreoPrueba = 'respaldo514@vetcat.dev'

function Invoke-Docker([string[]]$Argumentos) {
    $ErrorActionPreference = 'Continue'
    $salida = & docker @Argumentos 2>&1
    $codigo = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($codigo -ne 0) {
        $texto = (@($salida) | ForEach-Object { "$_" } | Select-Object -Last 8) -join ' | '
        throw ("docker {0} falló ({1}): {2}" -f ($Argumentos -join ' '), $codigo, $texto)
    }
    return @($salida | ForEach-Object { "$_" })
}

function Invoke-Psql([string]$Sql) {
    $ErrorActionPreference = 'Continue'
    $salida = $Sql |
        & docker compose -f $ComposeFile --env-file $EnvFile exec -T postgres psql -U $usuarioVetcat -d $baseVetcat -v ON_ERROR_STOP=1 -tA -q 2>&1
    $codigo = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($codigo -ne 0) { throw "psql falló: $((@($salida) | ForEach-Object { "$_" }) -join ' | ')" }
    return @($salida | ForEach-Object { "$_".Trim() } | Where-Object { $_ -ne '' })
}

function Formatear-Segundos([double]$Segundos) {
    $Segundos.ToString('0.0', [Globalization.CultureInfo]::InvariantCulture)
}

function Get-HashTexto([string]$Texto) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $bytes = $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($Texto))
        return ([BitConverter]::ToString($bytes)).Replace('-', '').ToLowerInvariant()
    } finally { $sha.Dispose() }
}

function Get-HuellaClinica([long]$IdClinica, [string]$Esquema) {
    $partes = New-Object System.Collections.Generic.List[string]
    $partes.Add('-- catalogo.clinica')
    Invoke-Psql "SELECT row_to_json(c)::text FROM catalogo.clinica c WHERE c.id = $IdClinica;" | ForEach-Object { $partes.Add($_) }
    $partes.Add('-- catalogo.usuario_clinica')
    Invoke-Psql "SELECT row_to_json(u)::text FROM catalogo.usuario_clinica u WHERE u.clinica_id = $IdClinica ORDER BY u.id;" | ForEach-Object { $partes.Add($_) }
    $partes.Add('-- esquema')
    $generador = Invoke-Psql "SELECT format('SELECT %L AS tabla, count(*) AS filas, md5(coalesce(string_agg(t::text, %L ORDER BY t::text), %L)) AS huella FROM %I.%I t', tablename, '|', '', schemaname, tablename) FROM pg_tables WHERE schemaname = '$Esquema' ORDER BY tablename;"
    if ($generador.Count -gt 0) {
        $consulta = ($generador -join ' UNION ALL ') + ' ORDER BY tabla;'
        Invoke-Psql $consulta | ForEach-Object { $partes.Add($_) }
    }
    return ($partes -join [char]10)
}

function Remove-ClinicaPrueba([long]$IdClinica, [string]$Esquema) {
    Invoke-Psql "DROP SCHEMA IF EXISTS $Esquema CASCADE;" | Out-Null
    Invoke-Psql "DELETE FROM catalogo.usuario_clinica WHERE clinica_id = $IdClinica; DELETE FROM catalogo.migracion_tenant WHERE esquema = '$Esquema'; DELETE FROM catalogo.clinica WHERE id = $IdClinica;" | Out-Null
}

# --- Configuración --------------------------------------------------------------
$raiz = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
if (-not $EnvFile) { $EnvFile = [IO.Path]::Combine($raiz, 'infrastructure', 'docker', '.env') }
if (-not $ComposeFile) { $ComposeFile = [IO.Path]::Combine($raiz, 'infrastructure', 'docker', 'compose.yaml') }
if (-not (Test-Path $EnvFile)) { throw "No encuentro $EnvFile. Copia .env.example a .env primero." }
$entorno = @{}
foreach ($linea in Get-Content $EnvFile -Encoding UTF8) {
    if ($linea -match '^\s*([A-Z][A-Z0-9_]*)=(.*)$') { $entorno[$Matches[1]] = $Matches[2].Trim() }
}
$usuarioVetcat = $entorno['VETCAT_DB_USER']; $baseVetcat = $entorno['VETCAT_DB']
if (-not $usuarioVetcat -or -not $baseVetcat) { throw "Faltan VETCAT_DB_USER o VETCAT_DB en $EnvFile." }
if (-not $KeycloakUrl) {
    if ($entorno['VETCAT_KEYCLOAK_URL']) { $KeycloakUrl = $entorno['VETCAT_KEYCLOAK_URL'] }
    else { $KeycloakUrl = "http://localhost:$(if ($entorno['KEYCLOAK_PORT']) { $entorno['KEYCLOAK_PORT'] } else { '8080' })" }
}
$KeycloakUrl = $KeycloakUrl.TrimEnd('/')
$realm = if ($entorno['VETCAT_KEYCLOAK_REALM']) { $entorno['VETCAT_KEYCLOAK_REALM'] } else { 'vetcat' }
# La prueba crea su propia subcarpeta y borra solo esa: nunca el destino raíz.
if (-not $Destino) { $Destino = [IO.Path]::GetTempPath() }
$destinoRaiz = [IO.Path]::GetFullPath($Destino)
$tempSistema = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')
$dentroDeTemp = $destinoRaiz.TrimEnd('\').Equals($tempSistema, [StringComparison]::OrdinalIgnoreCase) -or
    $destinoRaiz.StartsWith($tempSistema + '\', [StringComparison]::OrdinalIgnoreCase)
$hojaDestino = Split-Path -Leaf $destinoRaiz
if (-not $dentroDeTemp -and $hojaDestino -notmatch '(?i)(prueba|test|tmp|temp)') {
    throw "El destino $destinoRaiz no parece de prueba: usa una carpeta temporal o una que se llame *prueba*, *test* o *tmp* (o no pases -Destino)."
}
if (-not (Test-Path $destinoRaiz)) { New-Item -ItemType Directory -Path $destinoRaiz -Force | Out-Null }
$carpetaPrueba = [IO.Path]::Combine($destinoRaiz, "prueba-$((Get-Date).ToString('yyyyMMdd-HHmmss'))-$([guid]::NewGuid().ToString('N').Substring(0, 8))")
New-Item -ItemType Directory -Path $carpetaPrueba -Force | Out-Null

# Contraseña efímera: los scripts hijos la leen de la variable de entorno.
if (-not $env:VETCAT_RESPALDO_CLAVE) {
    $bytes = New-Object byte[] 18
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
    $env:VETCAT_RESPALDO_CLAVE = [Convert]::ToBase64String($bytes)
}

# Token nuevo en cada uso: el de la Admin API dura minutos y la prueba tarda más.
function Get-AuthKeycloak {
    $token = Invoke-RestMethod -Method Post -Uri "$KeycloakUrl/realms/master/protocol/openid-connect/token" -ContentType 'application/x-www-form-urlencoded' -Body @{
        grant_type = 'password'; client_id = 'admin-cli'
        username = $entorno['KEYCLOAK_ADMIN']; password = $entorno['KEYCLOAK_ADMIN_PASSWORD']
    }
    return @{ Authorization = "Bearer $($token.access_token)" }
}

$scriptRespaldar = [IO.Path]::Combine($raiz, 'scripts', 'respaldar.ps1')
$scriptRestaurar = [IO.Path]::Combine($raiz, 'scripts', 'restaurar-clinica.ps1')
$relojTotal = [Diagnostics.Stopwatch]::StartNew()
$idClinica = $null
$esquema = $null
$idKeycloak = $null

Write-Host ''
Write-Host "Prueba de respaldo y restauración · clínica «$NombreClinica»" -ForegroundColor Cyan
Write-Host ''

try {
    # --- 1. Usuario de Keycloak -------------------------------------------------
    $auth = Get-AuthKeycloak
    $baseKc = "$KeycloakUrl/admin/realms/$realm"
    $consulta = "$baseKc/users?email=$([uri]::EscapeDataString($CorreoPrueba))&exact=true"
    $existente = @(Invoke-RestMethod -Uri $consulta -Headers $auth | ForEach-Object { $_ })
    if ($existente.Count -eq 0) {
        $cuerpo = @{ username = $CorreoPrueba; email = $CorreoPrueba; firstName = 'Prueba'; lastName = 'Respaldo 514'; enabled = $true; emailVerified = $true } | ConvertTo-Json
        Invoke-RestMethod -Method Post -Uri "$baseKc/users" -Headers $auth -ContentType 'application/json' -Body $cuerpo | Out-Null
        $existente = @(Invoke-RestMethod -Uri $consulta -Headers $auth | ForEach-Object { $_ })
    }
    $idKeycloak = $existente[0].id
    Write-Host "[OK] Usuario de Keycloak: $CorreoPrueba ($idKeycloak)"

    # --- 2. Clínica de prueba ---------------------------------------------------
    $previa = Invoke-Psql "SELECT id FROM catalogo.clinica WHERE nombre = '$NombreClinica' ORDER BY id;"
    foreach ($idPrevio in $previa) {
        $esquemaPrevio = @(Invoke-Psql "SELECT esquema FROM catalogo.clinica WHERE id = $idPrevio;")[0]
        Remove-ClinicaPrueba ([long]$idPrevio) $esquemaPrevio
        Write-Host "[OK] Limpiada una clínica de prueba anterior (id $idPrevio)"
    }
    $idClinica = [long](@(Invoke-Psql "INSERT INTO catalogo.clinica (nombre, zona_horaria) VALUES ('$NombreClinica', 'America/Mexico_City') RETURNING id;")[0])
    $esquema = @(Invoke-Psql "SELECT esquema FROM catalogo.clinica WHERE id = $idClinica;")[0]
    Invoke-Psql "INSERT INTO catalogo.usuario_clinica (keycloak_id, clinica_id, rol) VALUES ('$idKeycloak', $idClinica, 'veterinario');" | Out-Null
    Write-Host "[OK] Clínica de prueba creada: id $idClinica, esquema $esquema"

    Invoke-Docker @('compose', '-f', $ComposeFile, '--env-file', $EnvFile, 'run', '--rm', '-T',
        '-e', "FLYWAY_SCHEMAS=$esquema,ext", '-e', "FLYWAY_DEFAULT_SCHEMA=$esquema", 'migraciones-tenant') | Out-Null
    Write-Host '[OK] Esquema migrado con Flyway'

    $propietario = @(Invoke-Psql "INSERT INTO $($esquema).propietario (nombre, telefono, correo) VALUES ('Propietario de prueba 514', '5550000514', '$CorreoPrueba') RETURNING id;")[0]
    Invoke-Psql "INSERT INTO $($esquema).mascota (propietario_id, nombre, especie) VALUES ($propietario, 'Mascota de prueba 514', 'PERRO');" | Out-Null
    Write-Host "[OK] Datos de prueba sembrados en el esquema (propietario $propietario y su mascota)"

    # --- 3. Huella antes --------------------------------------------------------
    $huellaAntes = Get-HuellaClinica $idClinica $esquema
    $hashAntes = Get-HashTexto $huellaAntes
    $otrasAntes = @(Invoke-Psql "SELECT md5(coalesce(string_agg(c::text, '|' ORDER BY c.id), '')) FROM catalogo.clinica c WHERE c.id <> $idClinica;")[0]
    Write-Host "[OK] Huella antes: $hashAntes"

    # --- 4. Respaldo ------------------------------------------------------------
    $relojRespaldo = [Diagnostics.Stopwatch]::StartNew()
    & powershell -NoProfile -ExecutionPolicy Bypass -File $scriptRespaldar -Clinica $esquema -Destino $carpetaPrueba -EnvFile $EnvFile -ComposeFile $ComposeFile -KeycloakUrl $KeycloakUrl
    $codigo = $LASTEXITCODE
    $relojRespaldo.Stop()
    if ($codigo -ne 0) { throw "respaldar.ps1 falló (código $codigo)." }
    $archivo = Get-ChildItem $carpetaPrueba -Filter '*.vetcatbk' | Sort-Object LastWriteTime | Select-Object -Last 1
    if (-not $archivo) { throw "No quedó ningún .vetcatbk en $carpetaPrueba." }
    Write-Host "[OK] Respaldo: $($archivo.Name) ($([math]::Round($archivo.Length / 1KB, 1)) KB)"

    # --- 5. Borrar la clínica ---------------------------------------------------
    Remove-ClinicaPrueba $idClinica $esquema
    $quedan = [int](@(Invoke-Psql "SELECT count(*) FROM catalogo.clinica WHERE id = $idClinica;")[0])
    $esquemaQueda = [int](@(Invoke-Psql "SELECT count(*) FROM information_schema.schemata WHERE schema_name = '$esquema';")[0])
    if ($quedan -ne 0 -or $esquemaQueda -ne 0) { throw 'La clínica de prueba no se borró del todo.' }
    Write-Host '[OK] Clínica borrada (esquema y catálogo)'

    # --- 6. Restauración -------------------------------------------------------
    $relojRestauracion = [Diagnostics.Stopwatch]::StartNew()
    & powershell -NoProfile -ExecutionPolicy Bypass -File $scriptRestaurar -Respaldo $archivo.FullName -Forzar -EnvFile $EnvFile -ComposeFile $ComposeFile
    $codigo = $LASTEXITCODE
    $relojRestauracion.Stop()
    if ($codigo -ne 0) { throw "restaurar-clinica.ps1 falló (código $codigo)." }

    # --- 7. Huella después ------------------------------------------------------
    $huellaDespues = Get-HuellaClinica $idClinica $esquema
    $hashDespues = Get-HashTexto $huellaDespues
    $otrasDespues = @(Invoke-Psql "SELECT md5(coalesce(string_agg(c::text, '|' ORDER BY c.id), '')) FROM catalogo.clinica c WHERE c.id <> $idClinica;")[0]
    if ($hashAntes -ne $hashDespues) {
        Write-Host '[FALLA] La clínica restaurada no quedó igual. Diferencias:' -ForegroundColor Red
        Compare-Object ($huellaAntes -split [char]10) ($huellaDespues -split [char]10) | Select-Object -First 20 | Format-Table -AutoSize
        throw 'La huella cambió tras restaurar.'
    }
    if ($otrasAntes -ne $otrasDespues) { throw 'Otra clínica cambió durante la prueba.' }
    Write-Host "[OK] Huella después: $hashDespues (idéntica; ninguna otra clínica cambió)"

    $relojTotal.Stop()
    Write-Host ''
    Write-Host 'Resultado: PASA' -ForegroundColor Green
    Write-Host ("  respaldo ......... {0} s" -f (Formatear-Segundos $relojRespaldo.Elapsed.TotalSeconds))
    Write-Host ("  restauración ..... {0} s" -f (Formatear-Segundos $relojRestauracion.Elapsed.TotalSeconds))
    Write-Host ("  total de la prueba {0} s" -f (Formatear-Segundos $relojTotal.Elapsed.TotalSeconds))
    Write-Host ("  respaldos en ..... {0}" -f $carpetaPrueba)
} catch {
    $relojTotal.Stop()
    Write-Host ''
    Write-Host "[FALLA] $($_.Exception.Message)" -ForegroundColor Red
    exit 1
} finally {
    if (-not $Mantener) {
        try {
            if ($idClinica -and $esquema) { Remove-ClinicaPrueba $idClinica $esquema }
            if ($idKeycloak) {
                # Token nuevo: el de la creación del usuario ya expiró.
                $authLimpieza = Get-AuthKeycloak
                Invoke-RestMethod -Method Delete -Uri "$baseKc/users/$idKeycloak" -Headers $authLimpieza | Out-Null
            }
        } catch {
            Write-Host "[AVISO] No se pudo limpiar del todo: $($_.Exception.Message)" -ForegroundColor Yellow
        }
        if ($carpetaPrueba) { Remove-Item $carpetaPrueba -Recurse -Force -ErrorAction SilentlyContinue }
    } else {
        Write-Host "[AVISO] -Mantener: quedan la clínica $esquema, el usuario $CorreoPrueba y los respaldos en $carpetaPrueba." -ForegroundColor Yellow
    }
}
