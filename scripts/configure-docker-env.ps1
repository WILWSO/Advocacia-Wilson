<#
.SYNOPSIS
  Genera .env.docker.local con la URL y la clave del Supabase LOCAL (Docker) para "npm run dev:docker".

.DESCRIPTION
  Lee "supabase status -o env"; el stack debe estar levantado (npm run supabase:start).
  El archivo generado esta ignorado por git (*.local) y solo contiene claves del entorno local.

  Por defecto usa la clave anon local. El front actual llama a supabase.auth.admin.* desde el
  navegador (pagina Usuarios) y la pagina publica de Equipe lee "usuarios" sin sesion; ambas solo
  funcionan con la service_role, que es lo que hace produccion (y es un riesgo de seguridad).
  Use -ServiceRole para reproducir eso UNICAMENTE en el entorno local.

.EXAMPLE
  npm run docker:env
  npm run docker:env -- -ServiceRole
#>
param(
    [switch]$ServiceRole
)

$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

# "supabase status" avisa por stderr de los servicios desactivados a proposito; no es un error,
# asi que el codigo de salida es lo unico que se valida
$ErrorActionPreference = 'Continue'
$status = supabase status -o env 2>$null
$statusExitCode = $LASTEXITCODE
$ErrorActionPreference = 'Stop'

if ($statusExitCode -ne 0 -or -not $status) {
    throw 'El Supabase local no esta levantado. Ejecute primero: npm run supabase:start'
}

$values = @{}
foreach ($line in $status) {
    if ($line -match '^([A-Z0-9_]+)="?(.*?)"?$') { $values[$Matches[1]] = $Matches[2] }
}

$keyName = if ($ServiceRole) { 'SERVICE_ROLE_KEY' } else { 'ANON_KEY' }
foreach ($name in 'API_URL', $keyName) {
    if (-not $values[$name]) { throw "supabase status no devolvio $name" }
}

$content = @(
    '# Generado por scripts/configure-docker-env.ps1 (Supabase LOCAL; no versionar)',
    "VITE_SUPABASE_URL=$($values['API_URL'])",
    "VITE_SUPABASE_ANON_KEY=$($values[$keyName])",
    ''
) -join "`n"

# UTF-8 sin BOM para que dotenv lea bien la primera linea
$target = Join-Path (Get-Location) '.env.docker.local'
[System.IO.File]::WriteAllText($target, $content, (New-Object System.Text.UTF8Encoding($false)))

Write-Host "OK  .env.docker.local generado ($keyName, $($values['API_URL']))" -ForegroundColor Green
if ($ServiceRole) {
    Write-Host 'AVISO  Usando la service_role LOCAL en el front: solo para este entorno local.' -ForegroundColor Yellow
}
Write-Host 'Siguiente paso: npm run dev:docker  ->  http://127.0.0.1:5180'
