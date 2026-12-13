<#
.SYNOPSIS
    Arma la carpeta de entrega: imagen única de Docker (PC/Mac Intel y Mac con
    chip Apple), APK y los scripts para arrancar.

.DESCRIPTION
    Hace falta Docker Desktop encendido, Flutter y los puertos 5432, 8080, 9002,
    8025 y 1025 libres (apaga el stack de desarrollo con `docker compose down`,
    sin -v). Los datos de demo se generan en un proyecto de compose aparte
    (`vetcatentrega`), que se borra al terminar; los volúmenes del equipo no se
    tocan.

.PARAMETER Salida
    Carpeta donde queda la entrega. Por defecto, `Entrega-VetCat` junto al repo.

.PARAMETER SinApk
    No compila el APK (por ejemplo, si ya está en la carpeta de salida).
#>
param(
    [string]$Salida,
    [switch]$SinApk
)

$ErrorActionPreference = 'Stop'
$aqui = Split-Path -Parent $MyInvocation.MyCommand.Path
$raiz = (Resolve-Path (Join-Path $aqui '..\..\..')).Path
if (-not $Salida) { $Salida = Join-Path (Split-Path -Parent $raiz) 'Entrega-VetCat' }
$trabajo = Join-Path $env:TEMP 'vetcat-entrega'
$contexto = Join-Path $trabajo 'contexto'
$compose = Join-Path $raiz 'infrastructure\docker\compose.yaml'
$envDemo = Join-Path $trabajo 'demo.env'
$proyecto = 'vetcatentrega'

function Assert-Ok([string]$Paso) {
    if ($LASTEXITCODE -ne 0) { throw "Falló: $Paso (código $LASTEXITCODE)" }
}
function Invoke-Compose { docker compose -f $compose --env-file $envDemo @args }
function Remove-ProyectoDeDemo {
    Invoke-Compose down
    # Solo el volumen de este proyecto desechable.
    if (docker volume ls -q --filter "name=^${proyecto}_pgdata$") { docker volume rm "${proyecto}_pgdata" | Out-Null }
}
function Copy-Carpeta([string]$De, [string]$A) {
    robocopy $De $A /E /XD build .dart_tool .gradle .kotlin /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "No pude copiar $De" }
}

if (Test-Path $trabajo) { Remove-Item -Recurse -Force $trabajo }
New-Item -ItemType Directory -Force $contexto, (Join-Path $contexto 'datos'), $Salida | Out-Null
Copy-Item (Join-Path $raiz 'infrastructure\docker\.env.example') $envDemo

Write-Host '1/5 Datos de demo en un stack aparte' -ForegroundColor Cyan
$anterior = $env:COMPOSE_PROJECT_NAME
$env:COMPOSE_PROJECT_NAME = $proyecto
try {
    Remove-ProyectoDeDemo
    Invoke-Compose up -d keycloak; Assert-Ok 'levantar Keycloak y PostgreSQL'
    Invoke-Compose run --rm migraciones; Assert-Ok 'migrar el catálogo'
    foreach ($script in 'sembrar-demo.ps1', 'cliente-bff-keycloak.ps1') {
        powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $raiz "scripts\$script") -EnvFile $envDemo
        Assert-Ok $script
    }
    Invoke-Compose stop keycloak
    # pg_dump escribe dentro del contenedor: pasar el volcado por PowerShell 5.1
    # cambiaría la codificación de los acentos.
    foreach ($base in @{ Nombre = 'vetcat_db'; Archivo = 'vetcat.sql' }, @{ Nombre = 'keycloak_db'; Archivo = 'keycloak.sql' }) {
        Invoke-Compose exec -T postgres pg_dump -U postgres --exclude-table-data=public.jgroups_ping -f "/tmp/$($base.Archivo)" $base.Nombre
        Assert-Ok "volcar $($base.Nombre)"
        Invoke-Compose cp "postgres:/tmp/$($base.Archivo)" (Join-Path $contexto "datos\$($base.Archivo)")
        Assert-Ok "copiar $($base.Archivo)"
    }
    Remove-ProyectoDeDemo
} finally {
    $env:COMPOSE_PROJECT_NAME = $anterior
}

Write-Host '2/5 Consola web' -ForegroundColor Cyan
# Se compila fuera de OneDrive, donde Flutter falla.
$front = Join-Path $trabajo 'frontend'
Copy-Carpeta (Join-Path $raiz 'frontend') $front
Push-Location (Join-Path $front 'apps\vetcat_admin')
try {
    flutter pub get; Assert-Ok 'dependencias de la consola'
    flutter build web --release --dart-define=KEYCLOAK_EMISOR=http://localhost:8080/realms/vetcat --dart-define=API_BASE_URL=http://localhost:8090/api/v1
    Assert-Ok 'compilar la consola'
} finally { Pop-Location }
Copy-Item -Recurse (Join-Path $front 'apps\vetcat_admin\build\web') (Join-Path $contexto 'consola')

Write-Host '3/5 APK' -ForegroundColor Cyan
if (-not $SinApk) {
    Push-Location (Join-Path $front 'apps\vetcat_app')
    try {
        flutter pub get; Assert-Ok 'dependencias de la app'
        flutter build apk --debug --dart-define=KEYCLOAK_EMISOR=http://localhost:8080/realms/vetcat --dart-define=API_BASE_URL=http://localhost:8090/api/v1
        Assert-Ok 'compilar el APK'
    } finally { Pop-Location }
    Copy-Item (Join-Path $front 'apps\vetcat_app\build\app\outputs\flutter-apk\app-debug.apk') (Join-Path $Salida 'VetCat.apk')
}

Write-Host '4/5 Imágenes' -ForegroundColor Cyan
Copy-Carpeta (Join-Path $raiz 'backend') (Join-Path $contexto 'backend')
Copy-Carpeta (Join-Path $raiz 'database\migrations\tenant') (Join-Path $contexto 'database\migrations\tenant')
Copy-Carpeta (Join-Path $raiz 'infrastructure\keycloak\themes') (Join-Path $contexto 'keycloak-themes')
Copy-Item (Join-Path $raiz 'infrastructure\docker\postgres\init.sql') $contexto
Copy-Item (Join-Path $raiz 'infrastructure\docker\.env.example') (Join-Path $contexto 'base.env')
Copy-Item (Join-Path $aqui 'nginx.conf'), (Join-Path $aqui 'arranque.sh') $contexto
foreach ($arq in 'amd64', 'arm64') {
    docker buildx build --platform "linux/$arq" --load -t "vetcat:1.0-$arq" -f (Join-Path $aqui 'Dockerfile') $contexto
    Assert-Ok "construir la imagen $arq"
    docker save -o (Join-Path $Salida "vetcat-$arq.tar") "vetcat:1.0-$arq"
    Assert-Ok "guardar la imagen $arq"
}

Write-Host '5/5 Scripts y guía' -ForegroundColor Cyan
Copy-Item (Join-Path $aqui 'iniciar.sh'), (Join-Path $aqui 'iniciar.ps1'), (Join-Path $aqui 'iniciar.cmd'), (Join-Path $aqui 'LEEME.md') $Salida -Force
Write-Host "Entrega lista en $Salida" -ForegroundColor Green
