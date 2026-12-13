<#
.SYNOPSIS
    Crea o corrige en Keycloak el cliente confidencial con el que la API hace
    de BFF de login (ADR-0013), y comprueba que puede canjear credenciales.

.DESCRIPTION
    La consola y la app ya no hablan con Keycloak: mandan correo y contrasena a
    la API, y la API los canjea en Keycloak con el cliente 'vetcat-bff'. Este
    script deja ese cliente como debe estar y se puede repetir sin duplicarlo:

      1. Cliente 'vetcat-bff' en el realm 'vetcat': confidencial, con direct
         access grant, sin flujo de navegador y sin cuenta de servicio.
      2. Scope 'roles' por defecto: sin el, el token del usuario no trae sus
         roles de realm (por ejemplo, super_admin).
      3. Mapper de audiencia 'vetcat-api': la API valida esa audiencia.
      4. Secreto: lo genera Keycloak y nunca se escribe en el repositorio.
      5. Prueba real con un usuario de demo: canje de credenciales, refresco,
         cierre y revocacion; y una contrasena mala debe responder 401.

    El usuario de prueba sale de -Usuario y -Clave o, en local, del .env:
    VETCAT_DEMO_CONTRASENA con dos.clinicas@vetcat.dev. Si no existe, se crea
    primero con scripts/sembrar-demo.ps1 (el CI ya lo hace).

.PARAMETER ActualizarEnv
    Solo local: escribe VETCAT_BFF_CLIENTE_SECRETO en el .env. Sin este switch,
    el secreto se imprime una vez.

.PARAMETER RegenerarSecreto
    Genera un secreto nuevo. El anterior deja de servir en ese momento.

.EXAMPLE
    .\scripts\cliente-bff-keycloak.ps1 -ActualizarEnv

.EXAMPLE
    .\scripts\cliente-bff-keycloak.ps1 -KeycloakUrl https://auth.ejemplo.com -AdminUsuario admin
#>
[CmdletBinding()]
param(
    [string]$EnvFile = '',
    [string]$KeycloakUrl = '',
    [string]$Realm = '',
    [string]$Cliente = '',
    [string]$AdminUsuario = '',
    [string]$Usuario = '',
    [string]$Clave = '',
    [switch]$ActualizarEnv,
    [switch]$RegenerarSecreto
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)

$resultados = New-Object System.Collections.Generic.List[object]
function Add-Resultado([string]$Paso, [string]$Estado, [string]$Detalle) {
    $resultados.Add([pscustomobject]@{ Paso = $Paso; Estado = $Estado; Detalle = $Detalle })
    $color = if ($Estado -eq 'OK') { 'Green' } elseif ($Estado -eq 'AVISO') { 'Yellow' } else { 'Red' }
    Write-Host ("[{0}] {1} - {2}" -f $Estado, $Paso, $Detalle) -ForegroundColor $color
}
function Show-Resumen {
    $fallas = @($resultados | Where-Object { $_.Estado -eq 'FALLA' }).Count
    $ok = @($resultados | Where-Object { $_.Estado -eq 'OK' }).Count
    Write-Host ''
    Write-Host ("Resumen: {0} OK, {1} fallas." -f $ok, $fallas) -ForegroundColor $(if ($fallas) { 'Red' } else { 'Green' })
    if ($fallas) { exit 1 } else { exit 0 }
}

# --- Configuracion ------------------------------------------------------------------
# En Windows PowerShell 5.1, $PSScriptRoot llega vacio a los valores por defecto
# de param(); por eso las rutas se resuelven aqui, a partir de la raiz del repo.
$raiz = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
if (-not $EnvFile) { $EnvFile = [IO.Path]::Combine($raiz, 'infrastructure', 'docker', '.env') }
$entorno = @{}
if (Test-Path $EnvFile) {
    foreach ($linea in Get-Content $EnvFile -Encoding UTF8) {
        if ($linea -match '^\s*([A-Z][A-Z0-9_]*)=(.*)$') { $entorno[$Matches[1]] = $Matches[2].Trim() }
    }
}
if (-not $Cliente) { $Cliente = if ($entorno['VETCAT_BFF_CLIENTE']) { $entorno['VETCAT_BFF_CLIENTE'] } else { 'vetcat-bff' } }
if (-not $KeycloakUrl) { $KeycloakUrl = $entorno['VETCAT_KEYCLOAK_URL'] }
if (-not $KeycloakUrl) {
    $puerto = if ($entorno['KEYCLOAK_PORT']) { $entorno['KEYCLOAK_PORT'] } else { '8080' }
    $KeycloakUrl = "http://localhost:$puerto"
}
$KeycloakUrl = $KeycloakUrl.TrimEnd('/')
if (-not $Realm) { $Realm = if ($entorno['VETCAT_KEYCLOAK_REALM']) { $entorno['VETCAT_KEYCLOAK_REALM'] } else { 'vetcat' } }
$esLocal = ([uri]$KeycloakUrl).Host -in @('localhost', '127.0.0.1')

if ($ActualizarEnv -and -not $esLocal) {
    throw "-ActualizarEnv solo vale en local; en nube el secreto va al gestor de secretos. Recibi $KeycloakUrl."
}
if ($ActualizarEnv -and -not (Test-Path $EnvFile)) {
    throw "No encuentro $EnvFile. Copia .env.example a .env primero."
}

if ($esLocal) {
    if (-not $AdminUsuario) { $AdminUsuario = $entorno['KEYCLOAK_ADMIN'] }
    $adminClave = $entorno['KEYCLOAK_ADMIN_PASSWORD']
    if (-not $AdminUsuario -or -not $adminClave) {
        throw "Faltan KEYCLOAK_ADMIN o KEYCLOAK_ADMIN_PASSWORD en $EnvFile."
    }
} else {
    if (-not $AdminUsuario) { throw "Contra $KeycloakUrl hace falta -AdminUsuario." }
    $segura = Read-Host "Contrasena de $AdminUsuario en $KeycloakUrl" -AsSecureString
    $adminClave = (New-Object System.Management.Automation.PSCredential('x', $segura)).GetNetworkCredential().Password
}
if (-not $Usuario) { $Usuario = 'dos.clinicas@vetcat.dev' }
if (-not $Clave) { $Clave = $entorno['VETCAT_DEMO_CONTRASENA'] }

Write-Host ''
Write-Host "Keycloak: $KeycloakUrl   Realm: $Realm   Cliente: $Cliente" -ForegroundColor Cyan
Write-Host ''

$base = "$KeycloakUrl/admin/realms/$Realm"

# --- 1. Token de administrador ------------------------------------------------------
try {
    $admin = Invoke-RestMethod -Method Post -Uri "$KeycloakUrl/realms/master/protocol/openid-connect/token" `
        -ContentType 'application/x-www-form-urlencoded' -Body @{
            grant_type = 'password'; client_id = 'admin-cli'; username = $AdminUsuario; password = $adminClave
        }
    $auth = @{ Authorization = "Bearer $($admin.access_token)" }
    Add-Resultado '1. Administrador' 'OK' "token de $AdminUsuario en master"
} catch {
    Add-Resultado '1. Administrador' 'FALLA' "Keycloak arriba y KEYCLOAK_ADMIN_PASSWORD correcta? $($_.Exception.Message)"
    Show-Resumen
}

# --- 2. Cliente confidencial --------------------------------------------------------
try {
    $deseado = @{
        clientId = $Cliente
        name = 'VetCat - BFF de login'
        description = 'Cliente confidencial de la API para canjear credenciales y renovar sesiones (ADR-0013). Sin flujos de navegador ni cuenta de servicio. Lo crea scripts/cliente-bff-keycloak.ps1.'
        enabled = $true; protocol = 'openid-connect'
        publicClient = $false; clientAuthenticatorType = 'client-secret'
        serviceAccountsEnabled = $false; standardFlowEnabled = $false; implicitFlowEnabled = $false
        directAccessGrantsEnabled = $true; frontchannelLogout = $false
        # Los roles de realm del usuario viajan en el token por el scope roles;
        # sin full scope, el token solo lleva lo que ese scope mapea (ADR-0013).
        fullScopeAllowed = $false
        rootUrl = ''
        redirectUris = @()
        webOrigins = @()
    }
    $existente = @(Invoke-RestMethod -Uri "$base/clients?clientId=$([uri]::EscapeDataString($Cliente))" -Headers $auth | ForEach-Object { $_ })
    if ($existente.Count -eq 0) {
        Invoke-RestMethod -Method Post -Uri "$base/clients" -Headers $auth -ContentType 'application/json; charset=utf-8' `
            -Body ([Text.Encoding]::UTF8.GetBytes(($deseado | ConvertTo-Json))) | Out-Null
        $existente = @(Invoke-RestMethod -Uri "$base/clients?clientId=$([uri]::EscapeDataString($Cliente))" -Headers $auth | ForEach-Object { $_ })
        $accion = 'creado'
    } else {
        $actual = Invoke-RestMethod -Uri "$base/clients/$($existente[0].id)" -Headers $auth
        foreach ($campo in $deseado.Keys) {
            if ($actual.PSObject.Properties[$campo]) { $actual.$campo = $deseado[$campo] }
            else { $actual | Add-Member -NotePropertyName $campo -NotePropertyValue $deseado[$campo] }
        }
        Invoke-RestMethod -Method Put -Uri "$base/clients/$($existente[0].id)" -Headers $auth -ContentType 'application/json; charset=utf-8' `
            -Body ([Text.Encoding]::UTF8.GetBytes(($actual | ConvertTo-Json -Depth 10))) | Out-Null
        $accion = 'ya existia; configuracion corregida'
    }
    $clienteId = $existente[0].id
    Add-Resultado '2. Cliente' 'OK' "$Cliente $accion"
} catch {
    Add-Resultado '2. Cliente' 'FALLA' $_.Exception.Message
    Show-Resumen
}

# --- 3. Scope roles ----------------------------------------------------------------
try {
    $scope = @(Invoke-RestMethod -Uri "$base/client-scopes" -Headers $auth | ForEach-Object { $_ } |
        Where-Object { $_.name -eq 'roles' })
    if ($scope.Count -eq 0) {
        Add-Resultado '3. Scope roles' 'FALLA' 'el realm no tiene el client scope roles'
    } else {
        $asignados = @(Invoke-RestMethod -Uri "$base/clients/$clienteId/default-client-scopes" -Headers $auth | ForEach-Object { $_ } |
            Where-Object { $_.name -eq 'roles' })
        if ($asignados.Count -eq 0) {
            Invoke-RestMethod -Method Put -Uri "$base/clients/$clienteId/default-client-scopes/$($scope[0].id)" -Headers $auth | Out-Null
            Add-Resultado '3. Scope roles' 'OK' 'agregado por defecto'
        } else {
            Add-Resultado '3. Scope roles' 'OK' 'ya estaba por defecto'
        }
    }
} catch {
    Add-Resultado '3. Scope roles' 'FALLA' $_.Exception.Message
}

# --- 4. Audiencia vetcat-api --------------------------------------------------------
try {
    $nombre = 'audiencia vetcat-api'
    $mappers = @(Invoke-RestMethod -Uri "$base/clients/$clienteId/protocol-mappers/models" -Headers $auth | ForEach-Object { $_ })
    $mapper = $mappers | Where-Object { $_.name -eq $nombre } | Select-Object -First 1
    if (-not $mapper) {
        $nuevo = @{
            name = $nombre; protocol = 'openid-connect'; protocolMapper = 'oidc-audience-mapper'; consentRequired = $false
            config = @{
                'included.custom.audience' = 'vetcat-api'
                'id.token.claim' = 'false'
                'access.token.claim' = 'true'
                'introspection.token.claim' = 'true'
                'lightweight.claim' = 'false'
            }
        }
        Invoke-RestMethod -Method Post -Uri "$base/clients/$clienteId/protocol-mappers/models" -Headers $auth -ContentType 'application/json; charset=utf-8' `
            -Body ([Text.Encoding]::UTF8.GetBytes(($nuevo | ConvertTo-Json -Depth 5))) | Out-Null
        Add-Resultado '4. Audiencia' 'OK' 'mapper vetcat-api creado'
    } else {
        Add-Resultado '4. Audiencia' 'OK' 'mapper vetcat-api ya existia'
    }
} catch {
    Add-Resultado '4. Audiencia' 'FALLA' $_.Exception.Message
}

# --- 4b. Rol de realm que la API lee del token de identidad --------------------------
# Con fullScopeAllowed=false el token solo lleva los roles declarados en los scope
# mappings del cliente. La API solo usa super_admin del token de identidad
# (plataforma); los roles de clínica vienen del token de tenant (ADR-0003).
function ConvertTo-JsonArreglo($Elementos) {
    # -InputObject evita que Windows PowerShell 5.1 convierta un arreglo de un
    # solo elemento en un objeto suelto.
    return (ConvertTo-Json -InputObject @($Elementos) -Depth 5 -Compress)
}
try {
    $rol = Invoke-RestMethod -Uri "$base/roles/super_admin" -Headers $auth
    $destino = "$base/clients/$clienteId/scope-mappings/realm"
    $actuales = @(Invoke-RestMethod -Uri $destino -Headers $auth | ForEach-Object { $_ })
    $sobran = @($actuales | Where-Object { $_.name -ne 'super_admin' })
    # @() por fuera: en Windows PowerShell 5.1 un solo objeto no tiene .Count.
    # Solo id y name: 5.1 codifica mal los acentos de la descripcion y Keycloak responde 400.
    $faltan = @(if (-not @($actuales | Where-Object { $_.name -eq 'super_admin' }).Count) { @{ id = $rol.id; name = $rol.name } })
    if ($sobran.Count) {
        Invoke-RestMethod -Method Delete -Uri $destino -Headers $auth -ContentType 'application/json' `
            -Body (ConvertTo-JsonArreglo $sobran) | Out-Null
    }
    if ($faltan.Count) {
        Invoke-RestMethod -Method Post -Uri $destino -Headers $auth -ContentType 'application/json' `
            -Body (ConvertTo-JsonArreglo $faltan) | Out-Null
    }
    Add-Resultado '4b. Rol de realm' 'OK' 'super_admin en el scope del cliente'
} catch {
    Add-Resultado '4b. Rol de realm' 'FALLA' $_.Exception.Message
}

# --- 5. Secreto ---------------------------------------------------------------------
try {
    if ($RegenerarSecreto) {
        $secreto = (Invoke-RestMethod -Method Post -Uri "$base/clients/$clienteId/client-secret" -Headers $auth).value
        Add-Resultado '5. Secreto' 'OK' 'regenerado: el anterior ya no sirve'
    } else {
        $secreto = (Invoke-RestMethod -Uri "$base/clients/$clienteId/client-secret" -Headers $auth).value
        Add-Resultado '5. Secreto' 'OK' 'leido (lo genero Keycloak)'
    }
} catch {
    Add-Resultado '5. Secreto' 'FALLA' $_.Exception.Message
    Show-Resumen
}

# --- 6. Prueba de canje, refresco, cierre y revocacion -------------------------------
$tokenUrl = "$KeycloakUrl/realms/$Realm/protocol/openid-connect/token"
$cierreUrl = "$KeycloakUrl/realms/$Realm/protocol/openid-connect/logout"
function Invoke-Token($Formulario) {
    return Invoke-RestMethod -Method Post -Uri $tokenUrl -ContentType 'application/x-www-form-urlencoded' -Body $Formulario
}
function ConvertFrom-Base64Url([string]$Texto) {
    $p = $Texto.Replace('-', '+').Replace('_', '/')
    switch ($p.Length % 4) { 2 { $p += '==' } 3 { $p += '=' } }
    return [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($p))
}
if (-not $Clave) {
    Add-Resultado '6. Canje' 'AVISO' 'sin VETCAT_DEMO_CONTRASENA: no se prueba el login (corre sembrar-demo.ps1 o pasa -Clave)'
} else {
    try {
        $token = Invoke-Token @{
            grant_type = 'password'; client_id = $Cliente; client_secret = $secreto
            username = $Usuario; password = $Clave; scope = 'openid'
        }
        $carga = ConvertFrom-Base64Url ($token.access_token.Split('.')[1]) | ConvertFrom-Json
        $audiencias = @($carga.aud)
        if ($audiencias -notcontains 'vetcat-api') { throw "el token no trae la audiencia vetcat-api (trae: $($audiencias -join ', '))" }
        $roles = @($carga.realm_access.roles | Where-Object { $_ })
        $detalleRoles = if ($roles.Count) { $roles -join ', ' } else { 'ninguno de realm' }
        Add-Resultado '6. Canje' 'OK' "$Usuario entra con vetcat-bff (aud vetcat-api; roles: $detalleRoles)"

        $renovado = Invoke-Token @{
            grant_type = 'refresh_token'; client_id = $Cliente; client_secret = $secreto; refresh_token = $token.refresh_token
        }
        if (-not $renovado.access_token) { throw 'el refresco no devolvio access_token' }
        Add-Resultado '6. Refresco' 'OK' 'refresh_token canjeado'

        Invoke-RestMethod -Method Post -Uri $cierreUrl -ContentType 'application/x-www-form-urlencoded' -Body @{
            client_id = $Cliente; client_secret = $secreto; refresh_token = $renovado.refresh_token
        } | Out-Null
        Add-Resultado '6. Cierre' 'OK' 'la sesion se cerro en Keycloak'

        $revocado = $false
        try {
            Invoke-Token @{
                grant_type = 'refresh_token'; client_id = $Cliente; client_secret = $secreto; refresh_token = $renovado.refresh_token
            } | Out-Null
        } catch {
            $revocado = $true
        }
        if (-not $revocado) { throw 'el refresh_token cerrado todavia se puede canjear' }
        Add-Resultado '6. Revocacion' 'OK' 'el refresh_token cerrado ya no sirve'

        $mala = $false
        try {
            Invoke-Token @{
                grant_type = 'password'; client_id = $Cliente; client_secret = $secreto
                username = $Usuario; password = 'contrasena-que-no-es'
            } | Out-Null
        } catch {
            $mala = $true
        }
        if (-not $mala) { throw 'una contrasena mala fue aceptada' }
        Add-Resultado '6. Credenciales malas' 'OK' 'rechazadas (401)'
    } catch {
        Add-Resultado '6. Canje' 'FALLA' $_.Exception.Message
    }
}

# --- 7. Configuracion de la API -----------------------------------------------------
if ($ActualizarEnv) {
    try {
        $lineas = New-Object System.Collections.Generic.List[string]
        $lineas.AddRange([string[]][IO.File]::ReadAllLines($EnvFile, [Text.Encoding]::UTF8))
        $nombreVariable = 'VETCAT_BFF_CLIENTE_SECRETO'
        $i = -1
        for ($n = 0; $n -lt $lineas.Count; $n++) { if ($lineas[$n] -match "^\s*$nombreVariable=") { $i = $n; break } }
        if ($i -ge 0) { $lineas[$i] = "$nombreVariable=$secreto" } else { $lineas.Add("$nombreVariable=$secreto") }
        [IO.File]::WriteAllLines($EnvFile, $lineas, (New-Object System.Text.UTF8Encoding($false)))
        Add-Resultado '7. .env' 'OK' "VETCAT_BFF_CLIENTE_SECRETO escrito; reinicia la API con 'docker compose ... up -d api' (restart no recarga el .env)"
    } catch {
        Add-Resultado '7. .env' 'FALLA' $_.Exception.Message
    }
} else {
    Write-Host ''
    Write-Host 'Para que la API use este cliente (en nube, en el gestor de secretos):' -ForegroundColor Yellow
    Write-Host "   VETCAT_BFF_CLIENTE_SECRETO=$secreto"
    Write-Host 'No pegues el secreto en un issue, un PR ni un chat.' -ForegroundColor Yellow
}

Show-Resumen
