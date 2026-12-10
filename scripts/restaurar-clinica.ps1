<#
.SYNOPSIS
    Restaura una clínica desde un respaldo .vetcatbk y lo verifica.

.DESCRIPTION
    Descifra el respaldo de una clínica (respaldar.ps1 -Clinica) y restaura:

      1. El esquema clinica_xxx, con pg_restore en una sola transacción.
      2. La fila de catalogo.clinica y las filas de catalogo.usuario_clinica de
         esa clínica. El resto de clínicas no se toca: todo va filtrado por id.

    Después verifica esquema, fila de catálogo, pertenencia y número de tablas,
    y mide el tiempo de cada paso. Los usuarios de Keycloak no se restauran: se
    listan al final para crearlos o revisarlos a mano.

    Es destructivo sobre la clínica destino (borra y recrea su esquema), así que
    si ya existe pide -Forzar.

.PARAMETER Respaldo
    Archivo .vetcatbk generado por respaldar.ps1 -Clinica.

.PARAMETER Clave
    Contraseña del respaldo. Mejor VETCAT_RESPALDO_CLAVE o la pregunta
    interactiva que por la línea de comandos.

.PARAMETER Forzar
    Restaura aunque la clínica o su esquema ya existan, sobrescribiéndolos.

.PARAMETER SinKeycloak
    No muestra la lista de usuarios de Keycloak del manifiesto (no la consulta
    igual: restaurar usuarios es manual).

.EXAMPLE
    .\scripts\restaurar-clinica.ps1 -Respaldo C:\Respaldos\vetcat-clinica_003-20261208-101500.vetcatbk

.EXAMPLE
    $env:VETCAT_RESPALDO_CLAVE = 'una-frase-larga-de-prueba'
    .\scripts\restaurar-clinica.ps1 -Respaldo .\respaldo.vetcatbk -Forzar
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$Respaldo,
    [string]$EnvFile = '',
    [string]$ComposeFile = '',
    [string]$Clave = '',
    [switch]$Forzar,
    [switch]$SinKeycloak
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)

# --- Utilidades -----------------------------------------------------------------
function Formatear-Segundos([double]$Segundos) {
    $Segundos.ToString('0.0', [Globalization.CultureInfo]::InvariantCulture)
}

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

# Como Invoke-Docker, pero deja stderr en la consola: la salida que se captura
# es un SQL y no debe mezclarse con mensajes de progreso.
function Invoke-DockerSalida([string[]]$Argumentos) {
    $ErrorActionPreference = 'Continue'
    $salida = & docker @Argumentos
    $codigo = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($codigo -ne 0) { throw ("docker {0} falló ({1})" -f ($Argumentos -join ' '), $codigo) }
    return @($salida | ForEach-Object { "$_" })
}

function Invoke-Psql([string]$Sql, [string]$Usuario, [string]$Base) {
    $ErrorActionPreference = 'Continue'
    $salida = $Sql |
        & docker compose -f $ComposeFile --env-file $EnvFile exec -T postgres psql -U $Usuario -d $Base -v ON_ERROR_STOP=1 -tA -q 2>&1
    $codigo = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($codigo -ne 0) { throw "psql falló: $((@($salida) | ForEach-Object { "$_" }) -join ' | ')" }
    return @($salida | ForEach-Object { "$_".Trim() } | Where-Object { $_ -ne '' })
}

# --- Descifrado -----------------------------------------------------------------
# Mismo formato que respaldar.ps1:
#   "VETCATBK" (8) | versión (1) | sal PBKDF2 (16) | IV AES (16) | HMAC (32) | cifrado
$script:MagiaRespaldo = [Text.Encoding]::ASCII.GetBytes('VETCATBK')
$script:VersionRespaldo = 1
$script:LargoCabecera = 8 + 1 + 16 + 16
$script:LargoTag = 32
$script:IteracionesKdf = 200000

function Get-ClavesDeContrasena([string]$Contrasena, [byte[]]$Sal) {
    try {
        $kdf = [Security.Cryptography.Rfc2898DeriveBytes]::new($Contrasena, $Sal, $script:IteracionesKdf,
            [Security.Cryptography.HashAlgorithmName]::SHA256)
    } catch {
        throw "Este .NET no soporta PBKDF2-SHA256 (hace falta .NET Framework 4.7.2 o superior): $($_.Exception.Message)"
    }
    try { $bytes = $kdf.GetBytes(64) } finally { $kdf.Dispose() }
    $aes = New-Object byte[] 32
    $mac = New-Object byte[] 32
    [Array]::Copy($bytes, 0, $aes, 0, 32)
    [Array]::Copy($bytes, 32, $mac, 0, 32)
    return [pscustomobject]@{ Aes = $aes; Mac = $mac }
}

function Leer-Exacto($Flujo, [int]$Cantidad) {
    $bytes = New-Object byte[] $Cantidad
    $leidos = 0
    while ($leidos -lt $Cantidad) {
        $n = $Flujo.Read($bytes, $leidos, $Cantidad - $leidos)
        if ($n -le 0) { throw 'El archivo de respaldo está truncado.' }
        $leidos += $n
    }
    return ,$bytes
}

function Test-BytesIguales([byte[]]$A, [byte[]]$B) {
    if ($A.Length -ne $B.Length) { return $false }
    $diferencia = 0
    for ($i = 0; $i -lt $A.Length; $i++) { $diferencia = $diferencia -bor ($A[$i] -bxor $B[$i]) }
    return ($diferencia -eq 0)
}

function Get-HmacDeCabeceraYCifrado([byte[]]$Cabecera, [string]$Ruta, [long]$Desde, [byte[]]$ClaveMac) {
    $hmac = [Security.Cryptography.HMACSHA256]::new($ClaveMac)
    try {
        $hmac.TransformBlock($Cabecera, 0, $Cabecera.Length, $null, 0) | Out-Null
        $flujo = [IO.File]::OpenRead($Ruta)
        try {
            $flujo.Position = $Desde
            $buffer = New-Object byte[] 81920
            while (($n = $flujo.Read($buffer, 0, $buffer.Length)) -gt 0) {
                $hmac.TransformBlock($buffer, 0, $n, $null, 0) | Out-Null
            }
            $hmac.TransformFinalBlock((New-Object byte[] 0), 0, 0) | Out-Null
            return ,$hmac.Hash
        } finally { $flujo.Dispose() }
    } finally { $hmac.Dispose() }
}

function Unprotect-Archivo([string]$Origen, [string]$Destino, [string]$Contrasena) {
    $flujo = [IO.File]::OpenRead($Origen)
    try {
        if ($flujo.Length -lt ($script:LargoCabecera + $script:LargoTag + 16)) {
            throw 'El archivo no es un respaldo de VetCat (.vetcatbk) o está truncado.'
        }
        $cabecera = Leer-Exacto $flujo $script:LargoCabecera
        for ($i = 0; $i -lt 8; $i++) {
            if ($cabecera[$i] -ne $script:MagiaRespaldo[$i]) { throw 'El archivo no es un respaldo de VetCat (.vetcatbk).' }
        }
        if ($cabecera[8] -ne $script:VersionRespaldo) { throw "Versión de respaldo no soportada: $($cabecera[8])." }
        $sal = New-Object byte[] 16; [Array]::Copy($cabecera, 9, $sal, 0, 16)
        $iv = New-Object byte[] 16; [Array]::Copy($cabecera, 25, $iv, 0, 16)
        $claves = Get-ClavesDeContrasena $Contrasena $sal

        $tag = Leer-Exacto $flujo $script:LargoTag
        $tagEsperado = Get-HmacDeCabeceraYCifrado $cabecera $Origen ($script:LargoCabecera + $script:LargoTag) $claves.Mac
        if (-not (Test-BytesIguales $tag $tagEsperado)) {
            throw 'La contraseña no es correcta o el respaldo está alterado (falla el HMAC).'
        }

        $flujo.Position = $script:LargoCabecera + $script:LargoTag
        $aes = [Security.Cryptography.Aes]::Create()
        try {
            $aes.KeySize = 256; $aes.Mode = 'CBC'; $aes.Padding = 'PKCS7'
            $aes.Key = $claves.Aes; $aes.IV = $iv
            $descifrado = [Security.Cryptography.CryptoStream]::new($flujo, $aes.CreateDecryptor(),
                [Security.Cryptography.CryptoStreamMode]::Read, $true)
            $salida = [IO.File]::Open($Destino, [IO.FileMode]::Create, [IO.FileAccess]::Write)
            try { $descifrado.CopyTo($salida) } finally { $salida.Dispose(); $descifrado.Dispose() }
        } finally { $aes.Dispose() }
    } finally { $flujo.Dispose() }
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

$Respaldo = [IO.Path]::GetFullPath($Respaldo)
if (-not (Test-Path $Respaldo)) { throw "No encuentro el respaldo $Respaldo." }

if (-not $Clave) { $Clave = $env:VETCAT_RESPALDO_CLAVE }
if (-not $Clave) {
    $segura = Read-Host 'Contraseña del respaldo (no se muestra)' -AsSecureString
    $Clave = (New-Object System.Management.Automation.PSCredential('x', $segura)).GetNetworkCredential().Password
}

$sello = (Get-Date).ToString('yyyyMMdd-HHmmss')
$temporal = [IO.Path]::Combine([IO.Path]::GetTempPath(), "vetcat-restauracion-$sello-$([guid]::NewGuid().ToString('N').Substring(0, 8))")
$dirContenedor = "/tmp/vetcat-restauracion-$sello-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
New-Item -ItemType Directory -Path $temporal -Force | Out-Null
$zip = [IO.Path]::Combine($temporal, 'respaldo.zip')
$contenido = [IO.Path]::Combine($temporal, 'contenido')
$codigoSalida = 0
$dockerTocado = $false
$relojTotal = [Diagnostics.Stopwatch]::StartNew()

try {
    Write-Host ''
    Write-Host "Restaurando $Respaldo" -ForegroundColor Cyan

    Unprotect-Archivo $Respaldo $zip $Clave
    Expand-Archive -Path $zip -DestinationPath $contenido -Force

    $manifiesto = Get-Content ([IO.Path]::Combine($contenido, 'manifiesto.json')) -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($manifiesto.tipo -ne 'clinica') { throw 'Este respaldo no es de una clínica; restaurar-clinica.ps1 espera uno hecho con respaldar.ps1 -Clinica.' }
    $idClinica = [long]$manifiesto.clinica.id
    $esquema = [string]$manifiesto.clinica.esquema
    $nombre = [string]$manifiesto.clinica.nombre
    if ($esquema -notmatch '^clinica_\d{3,}$') { throw "El manifiesto trae un esquema inesperado: $esquema" }
    if ($idClinica -le 0) { throw "El manifiesto trae un id de clínica inválido: $idClinica" }

    # --- Guardas: no tocar otra clínica ni sobrescribir sin querer ---------------
    $existe = [int](@(Invoke-Psql "SELECT count(*) FROM catalogo.clinica WHERE id = $idClinica;" $usuarioVetcat $baseVetcat)[0])
    $choque = Invoke-Psql "SELECT json_build_object('id', id, 'esquema', esquema, 'nombre', nombre) FROM catalogo.clinica WHERE esquema = '$esquema' AND id <> $idClinica;" $usuarioVetcat $baseVetcat
    if ($choque.Count -gt 0) { throw "El esquema $esquema ya pertenece a otra clínica ($($choque -join '; ')). No se toca nada." }
    $esquemaExiste = [int](@(Invoke-Psql "SELECT count(*) FROM information_schema.schemata WHERE schema_name = '$esquema';" $usuarioVetcat $baseVetcat)[0])
    if (($existe -gt 0 -or $esquemaExiste -gt 0) -and -not $Forzar) {
        $actual = if ($existe -gt 0) { @(Invoke-Psql "SELECT nombre FROM catalogo.clinica WHERE id = $idClinica;" $usuarioVetcat $baseVetcat)[0] } else { '(sin fila en el catálogo)' }
        throw "La clínica $idClinica ya existe («$actual») o su esquema $esquema está en la base. La restauración los sobrescribe: repite con -Forzar."
    }

    # Huella de las demás clínicas: al final tiene que ser la misma.
    $huellaOtras = @(Invoke-Psql "SELECT md5(coalesce(string_agg(c::text, '|' ORDER BY c.id), '')) FROM catalogo.clinica c WHERE c.id <> $idClinica;" $usuarioVetcat $baseVetcat)[0]
    $huellaPertenencia = @(Invoke-Psql "SELECT md5(coalesce(string_agg(u::text, '|' ORDER BY u.id), '')) FROM catalogo.usuario_clinica u WHERE u.clinica_id <> $idClinica;" $usuarioVetcat $baseVetcat)[0]

    $idContenedor = ((Invoke-Docker @('compose', '-f', $ComposeFile, '--env-file', $EnvFile, 'ps', '-q', 'postgres')) -join '').Trim()
    if (-not $idContenedor) { throw 'El contenedor postgres no está levantado. Corre: docker compose -f infrastructure\docker\compose.yaml up -d postgres' }

    Invoke-Docker @('compose', '-f', $ComposeFile, '--env-file', $EnvFile, 'exec', '-T', 'postgres', 'mkdir', '-p', $dirContenedor) | Out-Null
    $dockerTocado = $true
    foreach ($archivo in @('esquema.dump', 'catalogo-clinica.csv', 'catalogo-usuario-clinica.csv')) {
        $origen = [IO.Path]::Combine($contenido, $archivo)
        if (-not (Test-Path $origen)) { throw "El respaldo no contiene $archivo; está incompleto." }
        Invoke-Docker @('cp', $origen, "$($idContenedor):$dirContenedor/$archivo") | Out-Null
    }

    # --- 1. Esquema -------------------------------------------------------------
    # Se restaura el SQL de pg_restore, no el volcado directo, para corregir el
    # search_path: el dump lo deja vacío y btree_gist/unaccent viven en `ext`, así
    # que los EXCLUDE USING gist no resolverían su clase de operadores. Se envuelve
    # en una transacción para que un error no deje el esquema a medias.
    $relojEsquema = [Diagnostics.Stopwatch]::StartNew()
    $sqlEsquema = Invoke-DockerSalida @('compose', '-f', $ComposeFile, '--env-file', $EnvFile, 'exec', '-T', 'postgres',
        'pg_restore', '--no-owner', '--no-privileges', '-f', '-', "$dirContenedor/esquema.dump")
    $traeEsquema = @($sqlEsquema | Select-String -SimpleMatch "CREATE SCHEMA $esquema").Count -gt 0
    $sqlEsquema = @($sqlEsquema | ForEach-Object {
        if ($_ -like "*set_config('search_path'*") { "SELECT pg_catalog.set_config('search_path', 'ext, public', false);" } else { $_ }
    })
    # El DROP va en la misma transacción que la restauración: si algo falla,
    # el esquema anterior no queda borrado.
    $preludio = @('BEGIN;', "DROP SCHEMA IF EXISTS $esquema CASCADE;")
    if (-not $traeEsquema) { $preludio += "CREATE SCHEMA $esquema;" }
    $sqlEsquema = $preludio + $sqlEsquema + @('COMMIT;')
    Invoke-Psql ($sqlEsquema -join [Environment]::NewLine) $usuarioVetcat $baseVetcat | Out-Null
    $relojEsquema.Stop()

    # --- 2. Catálogo (solo esta clínica) ----------------------------------------
    $relojCatalogo = [Diagnostics.Stopwatch]::StartNew()
    $sqlCatalogo = @'
\set ON_ERROR_STOP on
BEGIN;
CREATE TEMP TABLE tmp_clinica AS SELECT * FROM catalogo.clinica WITH NO DATA;
\copy tmp_clinica FROM '@@DIR@@/catalogo-clinica.csv' WITH (FORMAT csv, HEADER true)
CREATE TEMP TABLE tmp_usuario_clinica AS SELECT * FROM catalogo.usuario_clinica WITH NO DATA;
\copy tmp_usuario_clinica FROM '@@DIR@@/catalogo-usuario-clinica.csv' WITH (FORMAT csv, HEADER true)
DO $do$
DECLARE
    columnas text;
    cambios text;
BEGIN
    SELECT string_agg(quote_ident(attname), ', ' ORDER BY attnum),
           string_agg(format('%1$I = EXCLUDED.%1$I', attname), ', ' ORDER BY attnum) FILTER (WHERE attname <> 'id')
      INTO columnas, cambios
      FROM pg_attribute
     WHERE attrelid = 'catalogo.clinica'::regclass
       AND attnum > 0 AND NOT attisdropped AND attgenerated = '';
    EXECUTE format('INSERT INTO catalogo.clinica (%s) OVERRIDING SYSTEM VALUE SELECT %s FROM tmp_clinica ON CONFLICT (id) DO UPDATE SET %s', columnas, columnas, cambios);

    DELETE FROM catalogo.usuario_clinica WHERE clinica_id = @@ID@@;

    SELECT string_agg(quote_ident(attname), ', ' ORDER BY attnum)
      INTO columnas
      FROM pg_attribute
     WHERE attrelid = 'catalogo.usuario_clinica'::regclass
       AND attnum > 0 AND NOT attisdropped AND attgenerated = '';
    EXECUTE format('INSERT INTO catalogo.usuario_clinica (%s) OVERRIDING SYSTEM VALUE SELECT %s FROM tmp_usuario_clinica', columnas, columnas);

    PERFORM setval(pg_get_serial_sequence('catalogo.clinica', 'id'),
                   (SELECT coalesce(max(id), 1) FROM catalogo.clinica),
                   (SELECT max(id) IS NOT NULL FROM catalogo.clinica));
    PERFORM setval(pg_get_serial_sequence('catalogo.usuario_clinica', 'id'),
                   (SELECT coalesce(max(id), 1) FROM catalogo.usuario_clinica),
                   (SELECT max(id) IS NOT NULL FROM catalogo.usuario_clinica));
END $do$;
COMMIT;
'@
    $sqlCatalogo = $sqlCatalogo.Replace('@@DIR@@', $dirContenedor).Replace('@@ID@@', "$idClinica")
    Invoke-Psql $sqlCatalogo $usuarioVetcat $baseVetcat | Out-Null
    $relojCatalogo.Stop()

    # --- 3. Verificación --------------------------------------------------------
    $relojVerificacion = [Diagnostics.Stopwatch]::StartNew()
    $fila = @(Invoke-Psql "SELECT json_build_object('id', id, 'esquema', esquema, 'nombre', nombre, 'estado', estado) FROM catalogo.clinica WHERE id = $idClinica;" $usuarioVetcat $baseVetcat)
    if ($fila.Count -ne 1) { throw 'La clínica no quedó en catalogo.clinica.' }
    $clinica = $fila[0] | ConvertFrom-Json
    if ([string]$clinica.esquema -ne $esquema) { throw "El esquema restaurado no coincide: $($clinica.esquema) <> $esquema" }
    if ([string]$clinica.nombre -ne $nombre) { throw "El nombre restaurado no coincide: $($clinica.nombre) <> $nombre" }

    $usuarios = [int](@(Invoke-Psql "SELECT count(*) FROM catalogo.usuario_clinica WHERE clinica_id = $idClinica;" $usuarioVetcat $baseVetcat)[0])
    if ($usuarios -ne [int]$manifiesto.usuarios_clinica) {
        throw "La pertenencia no coincide: $usuarios filas, el respaldo tenía $($manifiesto.usuarios_clinica)."
    }
    $tablas = [int](@(Invoke-Psql "SELECT count(*) FROM information_schema.tables WHERE table_schema = '$esquema' AND table_type = 'BASE TABLE';" $usuarioVetcat $baseVetcat)[0])
    if ($tablas -ne [int]$manifiesto.tablas_esquema) {
        throw "El esquema no coincide: $tablas tablas, el respaldo tenía $($manifiesto.tablas_esquema)."
    }
    $version = @(Invoke-Psql "SELECT coalesce((SELECT version FROM $esquema.flyway_schema_history WHERE success AND version IS NOT NULL ORDER BY string_to_array(version, '.')::int[] DESC LIMIT 1), '0');" $usuarioVetcat $baseVetcat)[0]

    $otrasDespues = @(Invoke-Psql "SELECT md5(coalesce(string_agg(c::text, '|' ORDER BY c.id), '')) FROM catalogo.clinica c WHERE c.id <> $idClinica;" $usuarioVetcat $baseVetcat)[0]
    $pertenenciaDespues = @(Invoke-Psql "SELECT md5(coalesce(string_agg(u::text, '|' ORDER BY u.id), '')) FROM catalogo.usuario_clinica u WHERE u.clinica_id <> $idClinica;" $usuarioVetcat $baseVetcat)[0]
    if ($otrasDespues -ne $huellaOtras -or $pertenenciaDespues -ne $huellaPertenencia) {
        throw 'Otra clínica cambió durante la restauración. Revisa el catálogo: no debería haber pasado.'
    }
    $relojVerificacion.Stop()
    $relojTotal.Stop()

    Write-Host ''
    Write-Host ("Restauración de {0} «{1}» (id {2})" -f $esquema, $nombre, $idClinica) -ForegroundColor Cyan
    Write-Host ("  [OK] esquema ................ {0} s" -f (Formatear-Segundos $relojEsquema.Elapsed.TotalSeconds)) -ForegroundColor Green
    Write-Host ("  [OK] catálogo y pertenencia . {0} s" -f (Formatear-Segundos $relojCatalogo.Elapsed.TotalSeconds)) -ForegroundColor Green
    Write-Host ("  [OK] verificación ........... {0} s" -f (Formatear-Segundos $relojVerificacion.Elapsed.TotalSeconds)) -ForegroundColor Green
    Write-Host ("       tablas {0} · usuarios {1} · Flyway V{2}" -f $tablas, $usuarios, $version)
    Write-Host ("  Total: {0} s (criterio: menos de una hora)" -f (Formatear-Segundos $relojTotal.Elapsed.TotalSeconds)) -ForegroundColor Cyan

    if (-not $SinKeycloak) {
        $rutaKc = [IO.Path]::Combine($contenido, 'keycloak-usuarios.json')
        if (Test-Path $rutaKc) {
            $datosKc = Get-Content $rutaKc -Raw -Encoding UTF8 | ConvertFrom-Json
            Write-Host ''
            Write-Host '[MANUAL] Usuarios de Keycloak: no se restauran; revisa que existan y restablece contraseñas.' -ForegroundColor Yellow
            foreach ($u in @($datosKc.usuarios)) {
                if ($null -eq $u) { continue }
                if ($u.existe) { Write-Host ("  - {0} ({1})" -f $u.correo, $u.id) }
                else { Write-Host ("  - {0}: no estaba en Keycloak al respaldar" -f $u.id) }
            }
            if ($datosKc.consultado -ne $true) { Write-Host '  (El respaldo no pudo consultar Keycloak: no hay correos.)' -ForegroundColor Yellow }
        }
    }
    Write-Host ''
    Write-Host 'Si hace falta, vuelve a migrar el esquema: .\scripts\migrar-esquemas.ps1'
} catch {
    Write-Host ''
    Write-Host "[FALLA] $($_.Exception.Message)" -ForegroundColor Red
    $codigoSalida = 1
} finally {
    if ($dockerTocado) {
        try { Invoke-Docker @('compose', '-f', $ComposeFile, '--env-file', $EnvFile, 'exec', '-T', 'postgres', 'rm', '-rf', $dirContenedor) | Out-Null } catch { }
    }
    Remove-Item $temporal -Recurse -Force -ErrorAction SilentlyContinue
}
exit $codigoSalida
