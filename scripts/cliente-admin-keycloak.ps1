<#
.SYNOPSIS
    Crea o corrige en Keycloak el cliente confidencial con el que la API da de
    alta a los administradores de clínica (#496), y comprueba que funciona.

.DESCRIPTION
    La API llama a la Admin API de Keycloak en cada alta de clínica (#465). En
    nube debe hacerlo con una cuenta de servicio y no con el administrador del
    realm maestro (docs/Despliegue_y_operacion.md §3). Este script deja ese
    cliente como debe estar y se puede repetir sin duplicar nada:

      1. Cliente `vetcat-backend-admin` en el realm `vetcat`: confidencial, con
         cuenta de servicio y sin ningún flujo de navegador ni de contraseña.
      2. Scope `kc-admin-api` por defecto: desde Keycloak 26.8 la Admin API
         rechaza con 401 un token sin la audiencia de la Admin API.
      3. Roles de `realm-management` de la cuenta de servicio: exactamente
         `manage-users` y `view-realm`. Se quitan los que sobren.
           manage-users  buscar, crear y asignar roles a usuarios, y mandar el
                         correo de acciones (incluye ver y consultar usuarios)
           view-realm    leer el rol `clinica_admin`; sin él, 403
      4. Scope mappings del cliente con esos dos roles, y «Full scope allowed»
         apagado: el token solo lleva lo que la API usa.
      5. Prueba con la cuenta de servicio los pasos de solo lectura del alta
         (token, búsqueda por correo, rol y roles de un usuario). No crea
         usuarios ni manda correos.

    El secreto lo genera Keycloak y nunca se escribe en el repositorio: el
    export del realm sigue sin clientes confidenciales ni secretos (§12).

    En local usa el administrador del .env (KEYCLOAK_ADMIN y
    KEYCLOAK_ADMIN_PASSWORD). Contra un Keycloak que no esté en localhost pide
    el usuario con -AdminUsuario y la contraseña sin mostrarla.

.PARAMETER ActualizarEnv
    Solo local: escribe VETCAT_KEYCLOAK_ADMIN_CLIENTE y
    VETCAT_KEYCLOAK_ADMIN_SECRETO en el .env, para que la API use la cuenta de
    servicio. Sin este switch, el secreto se imprime una vez.

.PARAMETER RegenerarSecreto
    Genera un secreto nuevo. El anterior deja de servir en ese momento: hay que
    actualizar VETCAT_KEYCLOAK_ADMIN_SECRETO donde corra la API.

.EXAMPLE
    .\scripts\cliente-admin-keycloak.ps1 -ActualizarEnv

.EXAMPLE
    .\scripts\cliente-admin-keycloak.ps1 -KeycloakUrl https://auth.ejemplo.com -AdminUsuario admin
#>
[CmdletBinding()]
param(
    [string]$EnvFile = '',
    [string]$KeycloakUrl = '',
    [string]$Realm = '',
    [string]$Cliente = 'vetcat-backend-admin',
    [string]$AdminUsuario = '',
    [switch]$ActualizarEnv,
    [switch]$RegenerarSecreto
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)

$rolesQueUsa = @('manage-users', 'view-realm')

$resultados = New-Object System.Collections.Generic.List[object]
function Add-Resultado([string]$Paso, [string]$Estado, [string]$Detalle) {
    $resultados.Add([pscustomobject]@{ Paso = $Paso; Estado = $Estado; Detalle = $Detalle })
    $color = if ($Estado -eq 'OK') { 'Green' } else { 'Red' }
    Write-Host ("[{0}] {1} — {2}" -f $Estado, $Paso, $Detalle) -ForegroundColor $color
}
function Show-Resumen {
    $fallas = @($resultados | Where-Object { $_.Estado -ne 'OK' }).Count
    $ok = @($resultados | Where-Object { $_.Estado -eq 'OK' }).Count
    Write-Host ''
    Write-Host ("Resumen: {0} OK, {1} fallas." -f $ok, $fallas) -ForegroundColor $(if ($fallas) { 'Red' } else { 'Green' })
    if ($fallas) { exit 1 } else { exit 0 }
}

# --- Configuración ------------------------------------------------------------------
# En Windows PowerShell 5.1, $PSScriptRoot llega vacío a los valores por defecto
# de param(); por eso las rutas se resuelven aquí, a partir de la raíz del repo.
$raiz = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
if (-not $EnvFile) { $EnvFile = [IO.Path]::Combine($raiz, 'infrastructure', 'docker', '.env') }
$entorno = @{}
if (Test-Path $EnvFile) {
    foreach ($linea in Get-Content $EnvFile -Encoding UTF8) {
        if ($linea -match '^\s*([A-Z][A-Z0-9_]*)=(.*)$') { $entorno[$Matches[1]] = $Matches[2].Trim() }
    }
}
if (-not $KeycloakUrl) { $KeycloakUrl = $entorno['VETCAT_KEYCLOAK_URL'] }
if (-not $KeycloakUrl) {
    $puerto = if ($entorno['KEYCLOAK_PORT']) { $entorno['KEYCLOAK_PORT'] } else { '8080' }
    $KeycloakUrl = "http://localhost:$puerto"
}
$KeycloakUrl = $KeycloakUrl.TrimEnd('/')
if (-not $Realm) { $Realm = if ($entorno['VETCAT_KEYCLOAK_REALM']) { $entorno['VETCAT_KEYCLOAK_REALM'] } else { 'vetcat' } }
$esLocal = ([uri]$KeycloakUrl).Host -in @('localhost', '127.0.0.1')

if ($ActualizarEnv -and -not $esLocal) {
    throw "-ActualizarEnv solo vale en local; en nube el secreto va al gestor de secretos. Recibí $KeycloakUrl."
}
if ($ActualizarEnv -and -not (Test-Path $EnvFile)) {
    throw "No encuentro $EnvFile. Copia .env.example a .env primero."
}

# Credenciales del administrador del realm maestro: del .env en local; en otro
# servidor se piden, y la contraseña no se muestra ni queda en el historial.
if ($esLocal) {
    if (-not $AdminUsuario) { $AdminUsuario = $entorno['KEYCLOAK_ADMIN'] }
    $adminClave = $entorno['KEYCLOAK_ADMIN_PASSWORD']
    if (-not $AdminUsuario -or -not $adminClave) {
        throw "Faltan KEYCLOAK_ADMIN o KEYCLOAK_ADMIN_PASSWORD en $EnvFile."
    }
} else {
    if (-not $AdminUsuario) { throw "Contra $KeycloakUrl hace falta -AdminUsuario." }
    $segura = Read-Host "Contraseña de $AdminUsuario en $KeycloakUrl" -AsSecureString
    $adminClave = (New-Object System.Management.Automation.PSCredential('x', $segura)).GetNetworkCredential().Password
}

Write-Host ''
Write-Host "Keycloak: $KeycloakUrl   Realm: $Realm   Cliente: $Cliente" -ForegroundColor Cyan
Write-Host ''

# Status HTTP de una llamada, sin lanzar excepción (Windows PowerShell 5.1 y 7).
function Get-Estado([string]$Metodo, [string]$Uri, [hashtable]$Cabeceras) {
    try {
        $r = Invoke-WebRequest -UseBasicParsing -Method $Metodo -Uri $Uri -Headers $Cabeceras
        return [int]$r.StatusCode
    } catch {
        if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode }
        return 0
    }
}
function ConvertTo-JsonArreglo($Elementos) {
    # -InputObject evita que Windows PowerShell 5.1 convierta un arreglo de un
    # solo elemento en un objeto suelto.
    return (ConvertTo-Json -InputObject @($Elementos) -Depth 5 -Compress)
}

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
    Add-Resultado '1. Administrador' 'FALLA' "¿Keycloak arriba y KEYCLOAK_ADMIN_PASSWORD correcta? $($_.Exception.Message)"
    Show-Resumen
}

# --- 2. Cliente confidencial --------------------------------------------------------
try {
    $deseado = @{
        clientId = $Cliente
        name = 'VetCat · API (Admin API)'
        description = 'Cuenta de servicio de la API para dar de alta administradores de clínica (#465, #496). Sin flujos de navegador. La crea scripts/cliente-admin-keycloak.ps1.'
        enabled = $true; protocol = 'openid-connect'
        publicClient = $false; clientAuthenticatorType = 'client-secret'
        serviceAccountsEnabled = $true; standardFlowEnabled = $false; implicitFlowEnabled = $false
        directAccessGrantsEnabled = $false; frontchannelLogout = $false; fullScopeAllowed = $false
    }
    $existente = @(Invoke-RestMethod -Uri "$base/clients?clientId=$([uri]::EscapeDataString($Cliente))" -Headers $auth | ForEach-Object { $_ })
    if ($existente.Count -eq 0) {
        Invoke-RestMethod -Method Post -Uri "$base/clients" -Headers $auth -ContentType 'application/json; charset=utf-8' `
            -Body ([Text.Encoding]::UTF8.GetBytes(($deseado | ConvertTo-Json))) | Out-Null
        $existente = @(Invoke-RestMethod -Uri "$base/clients?clientId=$([uri]::EscapeDataString($Cliente))" -Headers $auth | ForEach-Object { $_ })
        $accion = 'creado'
    } else {
        # Se corrige sobre la representación completa: un PUT parcial dejaría el
        # resto de campos con sus valores por defecto.
        $actual = Invoke-RestMethod -Uri "$base/clients/$($existente[0].id)" -Headers $auth
        foreach ($campo in $deseado.Keys) {
            if ($actual.PSObject.Properties[$campo]) { $actual.$campo = $deseado[$campo] }
            else { $actual | Add-Member -NotePropertyName $campo -NotePropertyValue $deseado[$campo] }
        }
        Invoke-RestMethod -Method Put -Uri "$base/clients/$($existente[0].id)" -Headers $auth -ContentType 'application/json; charset=utf-8' `
            -Body ([Text.Encoding]::UTF8.GetBytes(($actual | ConvertTo-Json -Depth 10))) | Out-Null
        $accion = 'ya existía; configuración corregida'
    }
    $clienteId = $existente[0].id
    Add-Resultado '2. Cliente' 'OK' "$Cliente $accion"
} catch {
    Add-Resultado '2. Cliente' 'FALLA' $_.Exception.Message
    Show-Resumen
}

# --- 3. Scope kc-admin-api ----------------------------------------------------------
try {
    $scope = @(Invoke-RestMethod -Uri "$base/client-scopes" -Headers $auth | ForEach-Object { $_ } |
        Where-Object { $_.name -eq 'kc-admin-api' })
    if ($scope.Count -eq 0) {
        Add-Resultado '3. Scope kc-admin-api' 'OK' 'este Keycloak no lo tiene (anterior a 26.8): no hace falta'
    } else {
        Invoke-RestMethod -Method Put -Uri "$base/clients/$clienteId/default-client-scopes/$($scope[0].id)" -Headers $auth | Out-Null
        Add-Resultado '3. Scope kc-admin-api' 'OK' 'por defecto en el cliente'
    }
} catch {
    Add-Resultado '3. Scope kc-admin-api' 'FALLA' $_.Exception.Message
}

# --- 4. Roles de la cuenta de servicio y scope mappings -----------------------------
try {
    $cuenta = Invoke-RestMethod -Uri "$base/clients/$clienteId/service-account-user" -Headers $auth
    $rm = @(Invoke-RestMethod -Uri "$base/clients?clientId=realm-management" -Headers $auth | ForEach-Object { $_ })[0]
    $deseados = @($rolesQueUsa | ForEach-Object { Invoke-RestMethod -Uri "$base/clients/$($rm.id)/roles/$_" -Headers $auth })

    $destinos = @(
        @{ Nombre = 'cuenta de servicio'; Uri = "$base/users/$($cuenta.id)/role-mappings/clients/$($rm.id)" },
        @{ Nombre = 'scope mappings'; Uri = "$base/clients/$clienteId/scope-mappings/clients/$($rm.id)" }
    )
    foreach ($d in $destinos) {
        $actuales = @(Invoke-RestMethod -Uri $d.Uri -Headers $auth | ForEach-Object { $_ })
        $sobran = @($actuales | Where-Object { $_.name -notin $rolesQueUsa })
        $faltan = @($deseados | Where-Object { $_.name -notin @($actuales | ForEach-Object { $_.name }) })
        if ($sobran.Count) {
            Invoke-RestMethod -Method Delete -Uri $d.Uri -Headers $auth -ContentType 'application/json' `
                -Body (ConvertTo-JsonArreglo $sobran) | Out-Null
        }
        if ($faltan.Count) {
            Invoke-RestMethod -Method Post -Uri $d.Uri -Headers $auth -ContentType 'application/json' `
                -Body (ConvertTo-JsonArreglo $faltan) | Out-Null
        }
        $detalle = ($rolesQueUsa -join ', ')
        if ($sobran.Count) { $detalle += " (quité: $(($sobran | ForEach-Object { $_.name }) -join ', '))" }
        Add-Resultado "4. Roles ($($d.Nombre))" 'OK' $detalle
    }
} catch {
    Add-Resultado '4. Roles' 'FALLA' $_.Exception.Message
    Show-Resumen
}

# --- 5. Secreto ---------------------------------------------------------------------
try {
    if ($RegenerarSecreto) {
        $secreto = (Invoke-RestMethod -Method Post -Uri "$base/clients/$clienteId/client-secret" -Headers $auth).value
        Add-Resultado '5. Secreto' 'OK' 'regenerado: el anterior ya no sirve'
    } else {
        $secreto = (Invoke-RestMethod -Uri "$base/clients/$clienteId/client-secret" -Headers $auth).value
        Add-Resultado '5. Secreto' 'OK' 'leído (lo generó Keycloak)'
    }
} catch {
    Add-Resultado '5. Secreto' 'FALLA' $_.Exception.Message
    Show-Resumen
}

# --- 6. Prueba con la cuenta de servicio --------------------------------------------
# Los mismos pasos que RegistroAdministradorKeycloak, salvo los que escriben.
try {
    $token = Invoke-RestMethod -Method Post -Uri "$KeycloakUrl/realms/$Realm/protocol/openid-connect/token" `
        -ContentType 'application/x-www-form-urlencoded' -Body @{
            grant_type = 'client_credentials'; client_id = $Cliente; client_secret = $secreto
        }
    $servicio = @{ Authorization = "Bearer $($token.access_token)" }
    Add-Resultado '6. Token de servicio' 'OK' 'client_credentials'

    $pruebas = @(
        @{ Paso = 'búsqueda por correo'; Uri = "$base/users?email=$([uri]::EscapeDataString('nadie@vetcat.invalid'))&exact=true" },
        @{ Paso = 'leer el rol clinica_admin'; Uri = "$base/roles/clinica_admin" },
        @{ Paso = 'leer roles de un usuario'; Uri = "$base/users/$($cuenta.id)/role-mappings/realm" }
    )
    foreach ($p in $pruebas) {
        $estado = Get-Estado 'Get' $p.Uri $servicio
        if ($estado -eq 200) { Add-Resultado "6. $($p.Paso)" 'OK' '200' }
        else { Add-Resultado "6. $($p.Paso)" 'FALLA' "status $estado (401: falta el scope kc-admin-api; 403: faltan roles)" }
    }
} catch {
    Add-Resultado '6. Token de servicio' 'FALLA' $_.Exception.Message
}

# --- 7. Configuración de la API -----------------------------------------------------
if ($ActualizarEnv) {
    try {
        $lineas = New-Object System.Collections.Generic.List[string]
        $lineas.AddRange([string[]][IO.File]::ReadAllLines($EnvFile, [Text.Encoding]::UTF8))
        $valores = [ordered]@{ VETCAT_KEYCLOAK_ADMIN_CLIENTE = $Cliente; VETCAT_KEYCLOAK_ADMIN_SECRETO = $secreto }
        foreach ($nombre in $valores.Keys) {
            $i = -1
            for ($n = 0; $n -lt $lineas.Count; $n++) { if ($lineas[$n] -match "^\s*$nombre=") { $i = $n; break } }
            if ($i -ge 0) { $lineas[$i] = "$nombre=$($valores[$nombre])" } else { $lineas.Add("$nombre=$($valores[$nombre])") }
        }
        [IO.File]::WriteAllLines($EnvFile, $lineas, (New-Object System.Text.UTF8Encoding($false)))
        Add-Resultado '7. .env' 'OK' "VETCAT_KEYCLOAK_ADMIN_CLIENTE y VETCAT_KEYCLOAK_ADMIN_SECRETO escritos; reinicia la API"
    } catch {
        Add-Resultado '7. .env' 'FALLA' $_.Exception.Message
    }
} else {
    Write-Host ''
    Write-Host 'Para que la API use la cuenta de servicio (en nube, en el gestor de secretos):' -ForegroundColor Yellow
    Write-Host "   VETCAT_KEYCLOAK_ADMIN_CLIENTE=$Cliente"
    Write-Host "   VETCAT_KEYCLOAK_ADMIN_SECRETO=$secreto"
    Write-Host '   VETCAT_KEYCLOAK_ADMIN_USUARIO y VETCAT_KEYCLOAK_ADMIN_CLAVE vacíos en nube.'
    Write-Host 'No pegues el secreto en un issue, un PR ni un chat.' -ForegroundColor Yellow
}

Show-Resumen
