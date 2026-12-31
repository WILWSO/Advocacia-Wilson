<#
.SYNOPSIS
  Genera .env.docker.local con la URL y la clave del Supabase LOCAL (Docker) para "npm run dev:docker".

.DESCRIPTION
  Lee "supabase status -o env"; el stack debe estar levantado (npm run supabase:start).
  El archivo generado esta ignorado por git (*.local) y solo contiene claves del entorno local.

  Usa la clave publicable local (sb_publishable_...), el mismo tipo de clave que debe usar
  produccion: el front nunca necesita la service_role/secret. Las operaciones de administracion
  (crear usuarios, cambiar contrasenas) pasan por la Edge Function admin-users.

.EXAMPLE
  npm run docker:env
#>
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

foreach ($name in 'API_URL', 'PUBLISHABLE_KEY') {
    if (-not $values[$name]) { throw "supabase status no devolvio $name" }
}

$content = @(
    '# Generado por scripts/configure-docker-env.ps1 (Supabase LOCAL; no versionar)',
    "VITE_SUPABASE_URL=$($values['API_URL'])",
    "VITE_SUPABASE_ANON_KEY=$($values['PUBLISHABLE_KEY'])",
    ''
) -join "`n"

# UTF-8 sin BOM para que dotenv lea bien la primera linea
$target = Join-Path (Get-Location) '.env.docker.local'
[System.IO.File]::WriteAllText($target, $content, (New-Object System.Text.UTF8Encoding($false)))

Write-Host "OK  .env.docker.local generado (PUBLISHABLE_KEY, $($values['API_URL']))" -ForegroundColor Green
Write-Host 'Siguiente paso: npm run dev:docker  ->  http://127.0.0.1:5180'
