param(
    [switch]$Install
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$config = Get-Content (Join-Path $root 'dev.config.json') -Raw | ConvertFrom-Json
$backendUrl = "http://localhost:$($config.backendPort)"

$backend = Start-Process -FilePath 'dotnet' `
    -ArgumentList @('run', '--project', ('"{0}"' -f (Join-Path $root 'backend\src\MaimaiTimingAlign.Api\backend.csproj')), '--no-launch-profile', '--', '--urls', $backendUrl) `
    -WorkingDirectory $root -PassThru -NoNewWindow

try {
    $env:MAIMAI_BACKEND_URL = $backendUrl
    $env:MAIMAI_FRONTEND_PORT = [string]$config.frontendPort
    Push-Location (Join-Path $root 'frontend')
    if ($Install) {
        bun install --frozen-lockfile
        if ($LASTEXITCODE -ne 0) { throw 'bun install failed' }
    }
    bun run dev -- --host localhost
    if ($LASTEXITCODE -ne 0) { throw 'Frontend dev server failed' }
}
finally {
    Pop-Location -ErrorAction SilentlyContinue
    if (-not $backend.HasExited) {
        Stop-Process -Id $backend.Id -Force
    }
}
