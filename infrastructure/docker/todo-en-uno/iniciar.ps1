<#
.SYNOPSIS
    Arranca VetCat en Windows. Con doble clic en iniciar.cmd, o indicando la
    dirección de esta computadora:  .\iniciar.ps1 -Ip 192.168.137.1
#>
param([string]$Ip)

$ErrorActionPreference = 'Continue'
Set-Location (Split-Path -Parent $MyInvocation.MyCommand.Path)

$arquitectura = docker info --format '{{.Architecture}}' 2>$null
if ($LASTEXITCODE -ne 0) {
    Write-Host 'Abre Docker Desktop, espera a que termine de arrancar y repite.' -ForegroundColor Red
    exit 1
}
$arq = if ($arquitectura -in 'aarch64', 'arm64') { 'arm64' } else { 'amd64' }

if (-not $Ip) {
    # La zona wifi de Windows usa siempre 192.168.137.1; si está encendida, es
    # la red en la que están los teléfonos.
    $direcciones = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue
    if ($direcciones.IPAddress -contains '192.168.137.1') {
        $Ip = '192.168.137.1'
    } else {
        $ruta = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
            Sort-Object RouteMetric | Select-Object -First 1
        if ($ruta) {
            $Ip = ($direcciones | Where-Object { $_.InterfaceIndex -eq $ruta.InterfaceIndex } |
                Select-Object -First 1).IPAddress
        }
    }
    if (-not $Ip) { $Ip = 'localhost' }
}

docker image inspect "vetcat:1.0-$arq" *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host 'Cargando la imagen (unos minutos, solo la primera vez)...'
    docker load -i "vetcat-$arq.tar"
    if ($LASTEXITCODE -ne 0) { exit 1 }
}

docker rm -f vetcat *> $null
docker run -d --name vetcat -e "VETCAT_HOST=$Ip" `
    -p 8080:8080 -p 8081:8081 -p 8090:8090 -p 8025:8025 `
    -v vetcat-datos:/var/lib/vetcat "vetcat:1.0-$arq" | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Host 'No arrancó. ¿Hay otro programa usando los puertos 8080, 8081, 8090 u 8025?' -ForegroundColor Red
    exit 1
}

Write-Host 'Arrancando VetCat (1 a 3 minutos)...'
while ($true) {
    docker exec vetcat test -f /tmp/listo *> $null
    if ($LASTEXITCODE -eq 0) { break }
    if ((docker inspect -f '{{.State.Running}}' vetcat) -ne 'true') {
        docker logs --tail 40 vetcat
        exit 1
    }
    Start-Sleep -Seconds 3
}

Write-Host ''
Write-Host 'VetCat listo' -ForegroundColor Green
Write-Host '  Consola web:                     http://localhost:8081'
Write-Host "  En la app del teléfono escribe:  $Ip"
Start-Process 'http://localhost:8081'
