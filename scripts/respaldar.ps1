<#
.SYNOPSIS
    Respalda y cifra la base de VetCat: todo el stack o una sola clínica.

.DESCRIPTION
    Dos modos:

    - Completo (por defecto): pg_dump de vetcat_db y keycloak_db en formato
      personalizado, más un manifiesto. Sirve para recuperar el entorno entero.
    - Por clínica (-Clinica): el esquema clinica_xxx, las filas de
      catalogo.clinica y catalogo.usuario_clinica de esa clínica, y la lista de
      sus usuarios de Keycloak (sin credenciales). Restaurar una clínica son
      tres piezas; este respaldo cubre las tres, pero crear los usuarios que
      falten en Keycloak sigue siendo manual: restaurar-clinica.ps1 lo verifica.

    El resultado es un solo archivo .vetcatbk cifrado con AES-256-CBC y
    autenticado con HMAC-SHA256; la clave sale de una contraseña con
    PBKDF2-SHA256. Se escribe fuera del repositorio (por defecto
    %USERPROFILE%\VetCat-respaldos), nunca dentro.

    Usa el pg_dump del contenedor postgres, así que hace falta el stack
    levantado (docker compose) y no pg_dump instalado en la máquina.

.PARAMETER Clinica
    Id, esquema (clinica_003) o nombre de la clínica. Sin este parámetro se
    respalda todo el stack.

.PARAMETER Destino
    Carpeta del respaldo, fuera del repositorio. También vale la variable de
    entorno VETCAT_RESPALDO_DESTINO. Por defecto, %USERPROFILE%\VetCat-respaldos.

.PARAMETER Clave
    Contraseña del cifrado, de 12 caracteres o más. Mejor no pasarla por la
    línea de comandos: usa VETCAT_RESPALDO_CLAVE o la pregunta interactiva.

.PARAMETER SinKeycloak
    En el modo por clínica, no consulta la lista de usuarios en Keycloak. El
    respaldo queda marcado como incompleto en esa pieza.

.EXAMPLE
    .\scripts\respaldar.ps1

.EXAMPLE
    .\scripts\respaldar.ps1 -Clinica clinica_003

.EXAMPLE
    $env:VETCAT_RESPALDO_CLAVE = 'una-frase-larga-de-prueba'
    .\scripts\respaldar.ps1 -Clinica "Veterinaria Norte" -Destino D:\Respaldos
#>
[CmdletBinding(DefaultParameterSetName = 'Completo')]
param(
    [Parameter(ParameterSetName = 'Clinica', Mandatory = $true, Position = 0)]
    [string]$Clinica,
    [Parameter(ParameterSetName = 'Completo')]
    [switch]$Completo,
    [string]$Destino = '',
    [string]$EnvFile = '',
    [string]$ComposeFile = '',
    [string]$KeycloakUrl = '',
    [string]$Clave = '',
    [switch]$SinKeycloak
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)

# --- Utilidades -----------------------------------------------------------------
function Escribir-Json([string]$Ruta, $Objeto) {
    $json = ConvertTo-Json -InputObject $Objeto -Depth 8
    [IO.File]::WriteAllText($Ruta, $json, (New-Object Text.UTF8Encoding($false)))
}

function Aviso([string]$Texto) { Write-Host "[AVISO] $Texto" -ForegroundColor Yellow }
function Paso([string]$Texto) { Write-Host "[OK] $Texto" -ForegroundColor Green }

function Formatear-Segundos([double]$Segundos) {
    $Segundos.ToString('0.0', [Globalization.CultureInfo]::InvariantCulture)
}

# docker compose escribe progreso en stderr; con ErrorActionPreference Stop,
# Windows PowerShell lo tomaría como error. Se decide por el código de salida.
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

function Invoke-Psql([string]$Sql, [string]$Usuario, [string]$Base) {
    $ErrorActionPreference = 'Continue'
    $salida = $Sql |
        & docker compose -f $ComposeFile --env-file $EnvFile exec -T postgres psql -U $Usuario -d $Base -v ON_ERROR_STOP=1 -tA -q 2>&1
    $codigo = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($codigo -ne 0) { throw "psql falló: $((@($salida) | ForEach-Object { "$_" }) -join ' | ')" }
    return @($salida | ForEach-Object { "$_".Trim() } | Where-Object { $_ -ne '' })
}

# --- Cifrado --------------------------------------------------------------------
# Formato .vetcatbk:
#   "VETCATBK" (8) | versión (1) | sal PBKDF2 (16) | IV AES (16) | HMAC (32) | cifrado
# El HMAC-SHA256 cubre la cabecera y el cifrado (encrypt-then-MAC). La contraseña
# se convierte en 64 bytes con PBKDF2-SHA256: 32 para AES-256 y 32 para el HMAC.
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

function Protect-Archivo([string]$Origen, [string]$Destino, [string]$Contrasena) {
    $sal = New-Object byte[] 16
    $iv = New-Object byte[] 16
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($sal); $rng.GetBytes($iv) } finally { $rng.Dispose() }
    $claves = Get-ClavesDeContrasena $Contrasena $sal

    $cabecera = New-Object byte[] $script:LargoCabecera
    [Array]::Copy($script:MagiaRespaldo, 0, $cabecera, 0, 8)
    $cabecera[8] = $script:VersionRespaldo
    [Array]::Copy($sal, 0, $cabecera, 9, 16)
    [Array]::Copy($iv, 0, $cabecera, 25, 16)

    # Cifra a un temporal y después escribe cabecera + HMAC + cifrado: el HMAC
    # necesita el cifrado completo, y así el descifrado lee hasta el final.
    $cifradoTemporal = [IO.Path]::GetTempFileName()
    try {
        $salida = [IO.File]::Open($cifradoTemporal, [IO.FileMode]::Create, [IO.FileAccess]::Write)
        try {
            $aes = [Security.Cryptography.Aes]::Create()
            try {
                $aes.KeySize = 256; $aes.Mode = 'CBC'; $aes.Padding = 'PKCS7'
                $aes.Key = $claves.Aes; $aes.IV = $iv
                $cifrado = [Security.Cryptography.CryptoStream]::new($salida, $aes.CreateEncryptor(),
                    [Security.Cryptography.CryptoStreamMode]::Write, $true)
                try {
                    $entrada = [IO.File]::OpenRead($Origen)
                    try { $entrada.CopyTo($cifrado) } finally { $entrada.Dispose() }
                } finally { $cifrado.Dispose() }
            } finally { $aes.Dispose() }
        } finally { $salida.Dispose() }

        $tag = Get-HmacDeCabeceraYCifrado $cabecera $cifradoTemporal 0 $claves.Mac
        $final = [IO.File]::Open($Destino, [IO.FileMode]::Create, [IO.FileAccess]::Write)
        try {
            $final.Write($cabecera, 0, $cabecera.Length)
            $final.Write($tag, 0, $tag.Length)
            $origenCifrado = [IO.File]::OpenRead($cifradoTemporal)
            try { $origenCifrado.CopyTo($final) } finally { $origenCifrado.Dispose() }
        } finally { $final.Dispose() }
    } finally {
        Remove-Item $cifradoTemporal -Force -ErrorAction SilentlyContinue
    }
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
# En Windows PowerShell 5.1, $PSScriptRoot llega vacío a los valores por defecto de
# param(); por eso las rutas se resuelven aquí, a partir de la raíz del repo.
$raiz = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
if (-not $EnvFile) { $EnvFile = [IO.Path]::Combine($raiz, 'infrastructure', 'docker', '.env') }
if (-not $ComposeFile) { $ComposeFile = [IO.Path]::Combine($raiz, 'infrastructure', 'docker', 'compose.yaml') }
if (-not (Test-Path $EnvFile)) { throw "No encuentro $EnvFile. Copia .env.example a .env primero." }
$entorno = @{}
foreach ($linea in Get-Content $EnvFile -Encoding UTF8) {
    if ($linea -match '^\s*([A-Z][A-Z0-9_]*)=(.*)$') { $entorno[$Matches[1]] = $Matches[2].Trim() }
}
$usuarioVetcat = $entorno['VETCAT_DB_USER']; $baseVetcat = $entorno['VETCAT_DB']
$usuarioKc = $entorno['KEYCLOAK_DB_USER']; $baseKc = $entorno['KEYCLOAK_DB']
foreach ($v in @('VETCAT_DB_USER', 'VETCAT_DB', 'KEYCLOAK_DB_USER', 'KEYCLOAK_DB')) {
    if (-not $entorno[$v]) { throw "Falta $v en $EnvFile." }
}
if (-not $KeycloakUrl) {
    if ($entorno['VETCAT_KEYCLOAK_URL']) { $KeycloakUrl = $entorno['VETCAT_KEYCLOAK_URL'] }
    else { $KeycloakUrl = "http://localhost:$(if ($entorno['KEYCLOAK_PORT']) { $entorno['KEYCLOAK_PORT'] } else { '8080' })" }
}
$KeycloakUrl = $KeycloakUrl.TrimEnd('/')
$realm = if ($entorno['VETCAT_KEYCLOAK_REALM']) { $entorno['VETCAT_KEYCLOAK_REALM'] } else { 'vetcat' }

# Destino fuera del repositorio: un respaldo nunca se guarda en el repo.
if (-not $Destino) {
    if ($env:VETCAT_RESPALDO_DESTINO) { $Destino = $env:VETCAT_RESPALDO_DESTINO }
    else { $Destino = [IO.Path]::Combine($env:USERPROFILE, 'VetCat-respaldos') }
}
$Destino = [IO.Path]::GetFullPath($Destino)
$raizNormal = [IO.Path]::GetFullPath($raiz).TrimEnd('\')
if ($Destino.TrimEnd('\') -eq $raizNormal -or
    $Destino.StartsWith($raizNormal + '\', [StringComparison]::OrdinalIgnoreCase)) {
    throw "El destino $Destino está dentro del repositorio. Los respaldos se guardan fuera: usa -Destino o VETCAT_RESPALDO_DESTINO."
}
if (-not (Test-Path $Destino)) { New-Item -ItemType Directory -Path $Destino -Force | Out-Null }

# Contraseña: parámetro, variable de entorno o pregunta (nunca queda en el repo).
if (-not $Clave) { $Clave = $env:VETCAT_RESPALDO_CLAVE }
if (-not $Clave) {
    $segura = Read-Host 'Contraseña del respaldo (no se muestra; mínimo 12 caracteres)' -AsSecureString
    $Clave = (New-Object System.Management.Automation.PSCredential('x', $segura)).GetNetworkCredential().Password
}
if ($Clave.Length -lt 12) { throw 'La contraseña del respaldo debe tener al menos 12 caracteres.' }

# --- Keycloak: lista de usuarios de la clínica, sin credenciales -------------------
function Get-TokenKeycloak {
    if ($entorno['VETCAT_KEYCLOAK_ADMIN_SECRETO'] -and $entorno['VETCAT_KEYCLOAK_ADMIN_CLIENTE']) {
        $token = Invoke-RestMethod -Method Post -Uri "$KeycloakUrl/realms/$realm/protocol/openid-connect/token" -ContentType 'application/x-www-form-urlencoded' -Body @{
            grant_type = 'client_credentials'
            client_id = $entorno['VETCAT_KEYCLOAK_ADMIN_CLIENTE']
            client_secret = $entorno['VETCAT_KEYCLOAK_ADMIN_SECRETO']
        }
    } else {
        if (-not $entorno['KEYCLOAK_ADMIN'] -or -not $entorno['KEYCLOAK_ADMIN_PASSWORD']) {
            throw 'Faltan KEYCLOAK_ADMIN o KEYCLOAK_ADMIN_PASSWORD en el .env para consultar los usuarios.'
        }
        $token = Invoke-RestMethod -Method Post -Uri "$KeycloakUrl/realms/master/protocol/openid-connect/token" -ContentType 'application/x-www-form-urlencoded' -Body @{
            grant_type = 'password'; client_id = 'admin-cli'
            username = $entorno['KEYCLOAK_ADMIN']; password = $entorno['KEYCLOAK_ADMIN_PASSWORD']
        }
    }
    return $token.access_token
}

function Exportar-UsuariosKeycloak([long]$IdClinica, [string]$RutaJson) {
    $ids = Invoke-Psql "SELECT keycloak_id FROM catalogo.usuario_clinica WHERE clinica_id = $IdClinica GROUP BY keycloak_id ORDER BY keycloak_id;" $usuarioVetcat $baseVetcat
    $consultado = $false
    $errorKc = ''
    $usuarios = @()
    if (-not $SinKeycloak) {
        try {
            $token = Get-TokenKeycloak
            $auth = @{ Authorization = "Bearer $token" }
            $consultado = $true
            foreach ($uid in $ids) {
                try {
                    $u = Invoke-RestMethod -Uri "$KeycloakUrl/admin/realms/$realm/users/$uid" -Headers $auth
                    $usuarios += [ordered]@{
                        id = $uid; existe = $true; usuario = $u.username; correo = $u.email
                        nombre = $u.firstName; apellido = $u.lastName; habilitado = [bool]$u.enabled
                    }
                } catch {
                    $codigo = 0
                    if ($_.Exception.Response) {
                        try { $codigo = [int]$_.Exception.Response.StatusCode }
                        catch { $codigo = [int]$_.Exception.Response.StatusCode.value__ }
                    }
                    if ($codigo -eq 404) {
                        $usuarios += [ordered]@{ id = $uid; existe = $false; error = 'no está en Keycloak' }
                    } else {
                        $usuarios += [ordered]@{ id = $uid; existe = $false; error = $_.Exception.Message }
                    }
                }
            }
        } catch {
            $errorKc = $_.Exception.Message
        }
    }
    $datos = [ordered]@{
        consultado = $consultado
        realm = $realm
        sin_consultar = [bool]$SinKeycloak
        error = $errorKc
        usuarios = @($usuarios)
    }
    Escribir-Json $RutaJson $datos
    if (-not $consultado) {
        Aviso "No se pudo consultar Keycloak: la lista de usuarios queda pendiente. $errorKc"
    }
    return $consultado
}

# --- Respaldo -------------------------------------------------------------------
$fecha = Get-Date
$sello = $fecha.ToString('yyyyMMdd-HHmmss')
$temporal = [IO.Path]::Combine([IO.Path]::GetTempPath(), "vetcat-respaldo-$sello-$([guid]::NewGuid().ToString('N').Substring(0, 8))")
$dirContenedor = "/tmp/vetcat-respaldo-$sello-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
New-Item -ItemType Directory -Path $temporal -Force | Out-Null
$cronometro = [Diagnostics.Stopwatch]::StartNew()
$archivoFinal = $null
$dockerTocado = $false

try {
    Invoke-Docker @('compose', '-f', $ComposeFile, '--env-file', $EnvFile, 'exec', '-T', 'postgres', 'mkdir', '-p', $dirContenedor) | Out-Null
    $dockerTocado = $true
    $idContenedor = ((Invoke-Docker @('compose', '-f', $ComposeFile, '--env-file', $EnvFile, 'ps', '-q', 'postgres')) -join '').Trim()
    if (-not $idContenedor) { throw 'El contenedor postgres no está levantado. Corre: docker compose -f infrastructure\docker\compose.yaml up -d postgres' }

    if ($PSCmdlet.ParameterSetName -eq 'Clinica') {
        # --- Una clínica --------------------------------------------------------
        $nombreSql = $Clinica.Replace("'", "''")
        $sqlClinica = @"
SELECT json_build_object('id', id, 'esquema', esquema, 'nombre', nombre, 'estado', estado)
FROM catalogo.clinica
WHERE id::text = '$nombreSql' OR esquema = '$nombreSql' OR nombre = '$nombreSql'
ORDER BY id;
"@
        $filas = @(Invoke-Psql $sqlClinica $usuarioVetcat $baseVetcat)
        if ($filas.Count -eq 0) { throw "No existe la clínica «$Clinica» en el catálogo." }
        if ($filas.Count -gt 1) {
            $lista = ($filas | ForEach-Object { $c = $_ | ConvertFrom-Json; "id $($c.id) ($($c.esquema)) «$($c.nombre)»" }) -join '; '
            throw "«$Clinica» coincide con varias clínicas: $lista. Usa el id o el esquema."
        }
        # No renombrar a $clinica: sería la misma variable que el parámetro
        # [string]$Clinica (PowerShell no distingue mayúsculas) y el objeto se
        # convertiría a texto.
        $datosClinica = $filas[0] | ConvertFrom-Json
        $idClinica = [long]$datosClinica.id
        $esquema = [string]$datosClinica.esquema
        if ($esquema -notmatch '^clinica_\d{3,}$') { throw "Esquema inesperado en el catálogo: $esquema" }

        Invoke-Docker @('compose', '-f', $ComposeFile, '--env-file', $EnvFile, 'exec', '-T', 'postgres',
            'pg_dump', '-U', $usuarioVetcat, '-d', $baseVetcat, '-Fc', '-n', $esquema, '-f', "$dirContenedor/esquema.dump") | Out-Null

        Invoke-Psql "\copy (SELECT * FROM catalogo.clinica WHERE id = $idClinica) TO '$dirContenedor/catalogo-clinica.csv' WITH (FORMAT csv, HEADER true)" $usuarioVetcat $baseVetcat | Out-Null
        Invoke-Psql "\copy (SELECT * FROM catalogo.usuario_clinica WHERE clinica_id = $idClinica ORDER BY id) TO '$dirContenedor/catalogo-usuario-clinica.csv' WITH (FORMAT csv, HEADER true)" $usuarioVetcat $baseVetcat | Out-Null

        $usuarios = [int](@(Invoke-Psql "SELECT count(*) FROM catalogo.usuario_clinica WHERE clinica_id = $idClinica;" $usuarioVetcat $baseVetcat)[0])
        $tablas = [int](@(Invoke-Psql "SELECT count(*) FROM information_schema.tables WHERE table_schema = '$esquema' AND table_type = 'BASE TABLE';" $usuarioVetcat $baseVetcat)[0])

        foreach ($archivo in @('esquema.dump', 'catalogo-clinica.csv', 'catalogo-usuario-clinica.csv')) {
            Invoke-Docker @('cp', "$($idContenedor):$dirContenedor/$archivo", [IO.Path]::Combine($temporal, $archivo)) | Out-Null
        }
        $keycloakConsultado = Exportar-UsuariosKeycloak $idClinica ([IO.Path]::Combine($temporal, 'keycloak-usuarios.json'))

        $manifiesto = [ordered]@{
            tipo = 'clinica'
            version = 1
            fecha = $fecha.ToString('o')
            clinica = [ordered]@{ id = $idClinica; esquema = $esquema; nombre = [string]$datosClinica.nombre; estado = [string]$datosClinica.estado }
            contenido = @('esquema.dump', 'catalogo-clinica.csv', 'catalogo-usuario-clinica.csv', 'keycloak-usuarios.json', 'manifiesto.json')
            cubre = @(
                'esquema de la clínica (pg_dump)',
                'fila de catalogo.clinica',
                'filas de catalogo.usuario_clinica',
                'lista de usuarios de Keycloak, sin credenciales'
            )
            manual = @(
                'crear o invitar en Keycloak los usuarios que falten y restablecer sus contraseñas',
                'catalogo.migracion_tenant: lo vuelve a registrar migrar-esquemas.ps1'
            )
            usuarios_clinica = $usuarios
            tablas_esquema = $tablas
            keycloak_consultado = $keycloakConsultado
            cifrado = 'AES-256-CBC + HMAC-SHA256; PBKDF2-SHA256 (200000 iteraciones)'
            pg_dump = '17 (contenedor postgres)'
        }
        Escribir-Json ([IO.Path]::Combine($temporal, 'manifiesto.json')) $manifiesto
        $nombreBase = "vetcat-$esquema-$sello"
    } else {
        # --- Todo el stack ------------------------------------------------------
        foreach ($par in @(
            @{ Base = $baseVetcat; Usuario = $usuarioVetcat; Archivo = 'vetcat_db.dump' },
            @{ Base = $baseKc; Usuario = $usuarioKc; Archivo = 'keycloak_db.dump' }
        )) {
            Invoke-Docker @('compose', '-f', $ComposeFile, '--env-file', $EnvFile, 'exec', '-T', 'postgres',
                'pg_dump', '-U', $par.Usuario, '-d', $par.Base, '-Fc', '-f', "$dirContenedor/$($par.Archivo)") | Out-Null
            Invoke-Docker @('cp', "$($idContenedor):$dirContenedor/$($par.Archivo)", [IO.Path]::Combine($temporal, $par.Archivo)) | Out-Null
        }
        $manifiesto = [ordered]@{
            tipo = 'completo'
            version = 1
            fecha = $fecha.ToString('o')
            bases = @(
                [ordered]@{ nombre = $baseVetcat; usuario = $usuarioVetcat; archivo = 'vetcat_db.dump' },
                [ordered]@{ nombre = $baseKc; usuario = $usuarioKc; archivo = 'keycloak_db.dump' }
            )
            contenido = @('vetcat_db.dump', 'keycloak_db.dump', 'manifiesto.json')
            cifrado = 'AES-256-CBC + HMAC-SHA256; PBKDF2-SHA256 (200000 iteraciones)'
            pg_dump = '17 (contenedor postgres)'
        }
        Escribir-Json ([IO.Path]::Combine($temporal, 'manifiesto.json')) $manifiesto
        $nombreBase = "vetcat-completo-$sello"
    }

    # Empaqueta y cifra: un solo archivo .vetcatbk fuera del repositorio.
    Add-Type -AssemblyName System.IO.Compression | Out-Null
    Add-Type -AssemblyName System.IO.Compression.FileSystem | Out-Null
    $zip = "$temporal.zip"
    [IO.Compression.ZipFile]::CreateFromDirectory($temporal, $zip, [IO.Compression.CompressionLevel]::Optimal, $false)
    $archivoFinal = [IO.Path]::Combine($Destino, "$nombreBase.vetcatbk")
    Protect-Archivo $zip $archivoFinal $Clave
} finally {
    $cronometro.Stop()
    if ($dockerTocado) {
        try { Invoke-Docker @('compose', '-f', $ComposeFile, '--env-file', $EnvFile, 'exec', '-T', 'postgres', 'rm', '-rf', $dirContenedor) | Out-Null } catch { }
    }
    Remove-Item $temporal -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item "$temporal.zip" -Force -ErrorAction SilentlyContinue
}

$tamano = (Get-Item $archivoFinal).Length
$hash = (Get-FileHash $archivoFinal -Algorithm SHA256).Hash
Paso "Respaldo cifrado: $archivoFinal"
Write-Host ("     {0:N1} MB · {1} s · SHA-256 {2}" -f ($tamano / 1MB), (Formatear-Segundos $cronometro.Elapsed.TotalSeconds), $hash)
if ($PSCmdlet.ParameterSetName -eq 'Clinica') {
    Write-Host "     Cubre: esquema $esquema, catálogo y lista de usuarios de Keycloak."
    Write-Host '     Manual al restaurar: crear los usuarios en Keycloak y restablecer sus contraseñas.'
} else {
    Write-Host '     Para restaurar el stack completo: descifra y usa pg_restore contra vetcat_db y keycloak_db.'
}
