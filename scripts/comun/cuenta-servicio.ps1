<#
.SYNOPSIS
    Comprueba que la cuenta de servicio de la Admin API del .env todavía sirva.

.DESCRIPTION
    No se corre solo: lo cargan arrancar-api.ps1 y sembrar-demo.ps1 con
    `. .\scripts\comun\cuenta-servicio.ps1` y llaman a Test-CuentaServicio.

    Con VETCAT_KEYCLOAK_ADMIN_SECRETO lleno, pide un token client_credentials
    igual que la API (#465, #496). Si Keycloak lo rechaza, la API arrancaría
    sin quejarse y el alta de clínica respondería 503 con solo
    «La Admin API de Keycloak falló en TOKEN: status 401» en el log (#656).
    Pasa sobre todo después de `docker compose down -v`: el realm se recrea sin
    el cliente vetcat-backend-admin y el secreto viejo se queda en el .env.
#>

# El comando que arregla el caso más común, para no repetirlo en cada script.
$script:ComandoCuentaServicio = '.\scripts\cliente-admin-keycloak.ps1 -ActualizarEnv'

function Test-CuentaServicio {
    <#
    .OUTPUTS
        Un objeto con Estado y Detalle. Estado es uno de:
          SIN_SECRETO   el .env no trae secreto: la API usa el usuario admin (solo local)
          OK            Keycloak entregó el token
          RECHAZADO     Keycloak respondió 400 o 401: el secreto o el cliente ya no sirven
          SIN_KEYCLOAK  no hubo respuesta de Keycloak (stack apagado o URL equivocada)
    #>
    param(
        [Parameter(Mandatory)] [hashtable]$Entorno,
        [string]$KeycloakUrl = ''
    )
    $secreto = "$($Entorno['VETCAT_KEYCLOAK_ADMIN_SECRETO'])".Trim()
    if (-not $secreto) {
        return [pscustomobject]@{ Estado = 'SIN_SECRETO'; Detalle = 'sin secreto en el .env: la API usa el usuario admin del realm maestro' }
    }
    if (-not $KeycloakUrl) { $KeycloakUrl = "$($Entorno['VETCAT_KEYCLOAK_URL'])" }
    if (-not $KeycloakUrl) {
        $puerto = if ($Entorno['KEYCLOAK_PORT']) { $Entorno['KEYCLOAK_PORT'] } else { '8080' }
        $KeycloakUrl = "http://localhost:$puerto"
    }
    $realm = if ($Entorno['VETCAT_KEYCLOAK_REALM']) { $Entorno['VETCAT_KEYCLOAK_REALM'] } else { 'vetcat' }
    $cliente = if ($Entorno['VETCAT_KEYCLOAK_ADMIN_CLIENTE']) { $Entorno['VETCAT_KEYCLOAK_ADMIN_CLIENTE'] } else { 'admin-cli' }
    $url = "$($KeycloakUrl.TrimEnd('/'))/realms/$realm/protocol/openid-connect/token"

    try {
        $respuesta = Invoke-RestMethod -Method Post -Uri $url -TimeoutSec 10 `
            -ContentType 'application/x-www-form-urlencoded' -Body @{
                grant_type = 'client_credentials'; client_id = $cliente; client_secret = $secreto
            }
        if (-not $respuesta.access_token) { throw 'Keycloak respondió sin access_token' }
        return [pscustomobject]@{ Estado = 'OK'; Detalle = "token de $cliente en el realm $realm" }
    } catch {
        # En Windows PowerShell 5.1 llega un WebException y en PowerShell 7 un
        # HttpResponseException; los dos traen Response con StatusCode.
        $codigo = 0
        $r = $_.Exception.Response
        if ($r) { try { $codigo = [int]$r.StatusCode } catch { } }
        if ($codigo -in 400, 401) {
            $motivo = if ($cliente -eq 'admin-cli') {
                "el .env trae secreto pero VETCAT_KEYCLOAK_ADMIN_CLIENTE es admin-cli, que es público"
            } else {
                "Keycloak rechazó el secreto de $cliente ($codigo): el cliente no existe en este realm o su secreto cambió (¿hiciste down -v?)"
            }
            return [pscustomobject]@{ Estado = 'RECHAZADO'; Detalle = $motivo }
        }
        return [pscustomobject]@{ Estado = 'SIN_KEYCLOAK'; Detalle = "no pude pedir el token a $url ($($_.Exception.Message))" }
    }
}
