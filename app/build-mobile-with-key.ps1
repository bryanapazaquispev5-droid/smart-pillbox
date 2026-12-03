param(
    [ValidateSet('debug', 'release')]
    [string]$BuildMode = 'release'
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$keyFile = Join-Path $projectRoot 'assistant_server/.env'

if (-not (Test-Path -LiteralPath $keyFile)) {
    throw 'No se encontró assistant_server/.env. Agrega OPENAI_API_KEY=... localmente.'
}

$keyLine = Get-Content -LiteralPath $keyFile |
    Where-Object { $_ -match '^\s*OPENAI_API_KEY\s*=' } |
    Select-Object -First 1
$apiKey = if ($keyLine) { ($keyLine -split '=', 2)[1].Trim().Trim('"').Trim("'") } else { '' }

if ([string]::IsNullOrWhiteSpace($apiKey)) {
    throw 'OPENAI_API_KEY está vacío en assistant_server/.env.'
}

Push-Location $projectRoot
try {
    & flutter build apk --$BuildMode "--dart-define=OPENAI_API_KEY=$apiKey"
    if ($LASTEXITCODE -ne 0) { throw "La compilación Flutter falló (código $LASTEXITCODE)." }
} finally {
    Pop-Location
    $apiKey = $null
    $keyLine = $null
}

Write-Output "APK listo: build/app/outputs/flutter-apk/app-$BuildMode.apk"
