<#
.SYNOPSIS
    Carga los datos de presentación de la imagen única: planes, tres clínicas,
    su personal y el historial de cada una. Todo es inventado.

.DESCRIPTION
    Lo llama construir.ps1 sobre una base recién creada y desechable; no sirve
    para volver a sembrar encima de datos existentes. No sustituye a
    scripts/sembrar-demo.ps1, que sigue siendo la semilla de desarrollo.
#>
param(
    [Parameter(Mandatory)][string]$EnvFile,
    [Parameter(Mandatory)][string]$ComposeFile
)

$ErrorActionPreference = 'Stop'
$aqui = Split-Path -Parent $MyInvocation.MyCommand.Path
$raiz = (Resolve-Path (Join-Path $aqui '..\..\..\..')).Path
$entorno = @{}
foreach ($linea in Get-Content $EnvFile -Encoding UTF8) {
    if ($linea -match '^\s*([A-Z][A-Z0-9_]*)=(.*)$') { $entorno[$Matches[1]] = $Matches[2].Trim() }
}
$keycloak = "http://localhost:$($entorno['KEYCLOAK_PORT'])"
$temporal = Join-Path $env:TEMP 'vetcat-presentacion.sql'

# Las contraseñas van por rol. El realm exige 10 caracteres como mínimo.
$claves = @{
    super_admin = 'plataforma*1234'; clinica_admin = 'admin*1234'; veterinario = 'doctor*1234'
    recepcionista = 'recepcion*1234'; cliente = 'cliente*1234'
}

$clinicas = @(
    @{ Nombre = 'Clínica Veterinaria Huellitas'; Plan = 'Básico'; Propietarios = 14; Citas = 3; Desfase = 1; Factor = 1.0
       Direccion = 'Av. Hidalgo 214, Col. Centro'; Telefono = '55 5012 3344'; Correo = 'contacto@huellitas.example.com'
       Horario = 'Lunes a domingo de 8:00 a 20:00'; Cliente = 'cliente.huellitas@vetcat.dev'; Pago = 499 },
    @{ Nombre = 'Clínica Veterinaria Familia Canina'; Plan = 'Profesional'; Propietarios = 22; Citas = 3; Desfase = 8; Factor = 1.1
       Direccion = 'Calle Morelos 87, Col. Del Valle'; Telefono = '55 5098 7721'; Correo = 'contacto@familiacanina.example.com'
       Horario = 'Lunes a domingo de 8:00 a 20:00'; Cliente = 'cliente.familiacanina@vetcat.dev'; Pago = 899 },
    @{ Nombre = 'Clínica Veterinaria HuachiVet'; Plan = 'Premium'; Propietarios = 30; Citas = 5; Desfase = 19; Factor = 1.2
       Direccion = 'Av. Reforma 1520, Col. San Ángel'; Telefono = '55 5231 4410'; Correo = 'contacto@huachivet.example.com'
       Horario = 'Lunes a domingo de 8:00 a 20:00'; Cliente = 'cliente.huachivet@vetcat.dev'; Pago = 1499 }
)

# Correo, nombre, apellido, título y pertenencias («clínica:rol», por índice).
$personas = @(
    @('plataforma', 'Alejandra', 'Torres Vega', '', @()),
    @('admin.huellitas', 'Mariana', 'López Herrera', 'Dra. ', @('0:clinica_admin', '0:veterinario')),
    @('recepcion.huellitas', 'Karla', 'Jiménez Soto', '', @('0:recepcionista')),
    @('cliente.huellitas', 'Carlos', 'Hernández Ruiz', '', @('0:cliente')),
    @('admin.familiacanina', 'Roberto', 'Salazar Méndez', '', @('1:clinica_admin')),
    @('vet.familiacanina', 'Andrés', 'Villanueva Cruz', 'Dr. ', @('1:veterinario')),
    @('recepcion.familiacanina', 'Fernanda', 'Ortiz Ramos', '', @('1:recepcionista')),
    @('cliente.familiacanina', 'Lucía', 'Martínez Gómez', '', @('1:cliente')),
    @('admin.huachivet', 'Sofía', 'Ramírez Castillo', 'Dra. ', @('2:clinica_admin', '1:veterinario')),
    @('vet.huachivet', 'Diego', 'Navarro Peña', 'Dr. ', @('2:veterinario')),
    @('recepcion.huachivet', 'Paola', 'Mendoza Ríos', '', @('2:recepcionista')),
    @('cliente.huachivet', 'Jorge', 'Aguilar Flores', '', @('2:cliente'))
)

# El SQL se copia al contenedor: pasarlo por una tubería de PowerShell 5.1
# cambiaría la codificación de los acentos.
function Invoke-Sql([string]$Sql) {
    [IO.File]::WriteAllText($temporal, $Sql, (New-Object Text.UTF8Encoding($false)))
    docker compose -f $ComposeFile --env-file $EnvFile cp $temporal postgres:/tmp/presentacion.sql
    if ($LASTEXITCODE -ne 0) { throw 'No pude copiar el SQL al contenedor' }
    $salida = docker compose -f $ComposeFile --env-file $EnvFile exec -T postgres `
        psql -U $entorno['VETCAT_DB_USER'] -d $entorno['VETCAT_DB'] -v ON_ERROR_STOP=1 -tA -q -1 -f /tmp/presentacion.sql
    if ($LASTEXITCODE -ne 0) { throw 'psql falló (detalle arriba)' }
    return @($salida | ForEach-Object { "$_".Trim() } | Where-Object { $_ -ne '' })
}
function ConvertTo-Literal([string]$Texto) { "'" + $Texto.Replace("'", "''") + "'" }

Write-Host 'Planes y clínicas'
$sql = @"
INSERT INTO catalogo.plan (nombre, descripcion) VALUES
  ('Básico', 'Agenda, expediente, vacunas y portal del cliente'),
  ('Profesional', 'Lo del Básico más ventas, caja e inventario'),
  ('Premium', 'Todas las funciones, con reportes y visitas a domicilio');
INSERT INTO catalogo.plan_funcion (plan_id, funcion)
SELECT p.id, f.funcion FROM catalogo.plan p
JOIN (VALUES ('Básico','portal_cliente'), ('Básico','recordatorios'),
  ('Profesional','portal_cliente'), ('Profesional','recordatorios'), ('Profesional','ventas'),
  ('Profesional','turno_caja'), ('Profesional','inventario'),
  ('Premium','portal_cliente'), ('Premium','recordatorios'), ('Premium','ventas'),
  ('Premium','turno_caja'), ('Premium','inventario'), ('Premium','visitas_domicilio'),
  ('Premium','reportes')) AS f (plan, funcion) ON f.plan = p.nombre;
INSERT INTO catalogo.plan_limite (plan_id, recurso, maximo)
SELECT p.id, l.recurso, l.maximo FROM catalogo.plan p
JOIN (VALUES ('Básico','usuarios',10), ('Básico','veterinarios',3), ('Básico','mascotas',300),
  ('Profesional','usuarios',25), ('Profesional','veterinarios',8), ('Profesional','mascotas',1500))
  AS l (plan, recurso, maximo) ON l.plan = p.nombre;

"@
foreach ($c in $clinicas) {
    $sql += @"
INSERT INTO catalogo.clinica (nombre, zona_horaria, correo_contacto, telefono_contacto, direccion, horario_atencion, plan_id)
SELECT $(ConvertTo-Literal $c.Nombre), 'America/Mexico_City', '$($c.Correo)', '$($c.Telefono)',
       $(ConvertTo-Literal $c.Direccion), $(ConvertTo-Literal $c.Horario), id
FROM catalogo.plan WHERE nombre = $(ConvertTo-Literal $c.Plan);
INSERT INTO catalogo.pago_plan (clinica_id, monto, periodo_desde, periodo_hasta, autor)
SELECT max(id), $($c.Pago), CURRENT_DATE - 15, CURRENT_DATE + 350, 'plataforma@vetcat.dev' FROM catalogo.clinica;

"@
}
$sql += 'SELECT id FROM catalogo.clinica ORDER BY id;'
$ids = @(Invoke-Sql $sql)
if ($ids.Count -ne $clinicas.Count) { throw "Esperaba $($clinicas.Count) clínicas y hay $($ids.Count): la base no estaba vacía" }

Write-Host 'Esquema de cada clínica'
powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $raiz 'scripts\migrar-esquemas.ps1') -EnvFile $EnvFile -ComposeFile $ComposeFile
if ($LASTEXITCODE -ne 0) { throw 'migrar-esquemas.ps1 reportó fallas' }

Write-Host 'Cuentas'
$limite = (Get-Date).AddSeconds(180)
while ($true) {
    try {
        Invoke-WebRequest -UseBasicParsing -TimeoutSec 5 -Uri "$keycloak/realms/vetcat/.well-known/openid-configuration" | Out-Null
        break
    } catch {
        if ((Get-Date) -gt $limite) { throw 'Keycloak no respondió en 3 minutos' }
        Start-Sleep -Seconds 5
    }
}
$token = Invoke-RestMethod -Method Post -Uri "$keycloak/realms/master/protocol/openid-connect/token" `
    -ContentType 'application/x-www-form-urlencoded' -Body @{
        grant_type = 'password'; client_id = 'admin-cli'
        username = $entorno['KEYCLOAK_ADMIN']; password = $entorno['KEYCLOAK_ADMIN_PASSWORD']
    }
$auth = @{ Authorization = "Bearer $($token.access_token)" }
$base = "$keycloak/admin/realms/vetcat"

# En bytes: PowerShell 5.1 envía mal los acentos de un cuerpo de texto.
function Send-Json([string]$Metodo, [string]$Url, [string]$Json) {
    Invoke-RestMethod -Method $Metodo -Uri $Url -Headers $auth -ContentType 'application/json; charset=utf-8' `
        -Body ([Text.Encoding]::UTF8.GetBytes($Json)) | Out-Null
}

$filas = @()
foreach ($p in $personas) {
    $usuario, $nombre, $apellido, $titulo, $pertenencias = $p
    $correo = "$usuario@vetcat.dev"
    $roles = @($pertenencias | ForEach-Object { $_.Split(':')[1] })
    $rolDeClave = if ($roles.Count -eq 0) { 'super_admin' } else { $roles[0] }
    $cuerpo = @{
        username = $correo; email = $correo; firstName = $nombre; lastName = $apellido
        enabled = $true; emailVerified = $true; requiredActions = @()
        credentials = @(@{ type = 'password'; value = $claves[$rolDeClave]; temporary = $false })
    } | ConvertTo-Json -Depth 4
    Send-Json Post "$base/users" $cuerpo
    $sub = (Invoke-RestMethod -Uri "$base/users?email=$([uri]::EscapeDataString($correo))&exact=true" -Headers $auth |
        ForEach-Object { $_ } | Select-Object -First 1).id
    if (-not $sub) { throw "No se creó $correo" }
    if ($rolDeClave -eq 'super_admin') {
        $rol = Invoke-RestMethod -Uri "$base/roles/super_admin" -Headers $auth
        Send-Json Post "$base/users/$sub/role-mappings/realm" (ConvertTo-Json -InputObject @(@{ id = $rol.id; name = $rol.name }))
    }
    foreach ($pertenencia in $pertenencias) {
        $indice, $rolClinica = $pertenencia.Split(':')
        $filas += "('$sub', $($ids[[int]$indice]), '$rolClinica', $(ConvertTo-Literal "$titulo$nombre $apellido"))"
    }
    Write-Host "  $correo"
}
$null = Invoke-Sql ("INSERT INTO catalogo.usuario_clinica (keycloak_id, clinica_id, rol, nombre) VALUES`n" +
    ($filas -join ",`n") + ';')

$historial = [IO.File]::ReadAllText((Join-Path $aqui 'clinica.sql'), [Text.Encoding]::UTF8)
for ($i = 0; $i -lt $clinicas.Count; $i++) {
    $c = $clinicas[$i]
    $id = $ids[$i]
    $esquema = 'clinica_{0:D3}' -f [int]$id
    $ventas = if ($c.Plan -ne 'Básico') { 'true' } else { 'false' }
    $domicilio = if ($c.Plan -eq 'Premium') { 'true' } else { 'false' }
    $factor = $c.Factor.ToString([Globalization.CultureInfo]::InvariantCulture)
    Write-Host "Historial de $($c.Nombre)"
    $null = Invoke-Sql (@"
SET search_path = $esquema, ext, public;
CREATE TEMP TABLE cfg AS SELECT $id::bigint AS clinica_id, $($c.Propietarios) AS propietarios,
  $($c.Citas) AS citas_dia, $($c.Desfase) AS desfase, $ventas AS ventas, $domicilio AS domicilio,
  $factor::numeric AS factor, '$($c.Cliente)'::text AS cliente_correo;

"@ + $historial)
}
Remove-Item $temporal -ErrorAction SilentlyContinue
Write-Host 'Datos de presentación cargados.'
