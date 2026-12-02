# Spike 1b build: JS bundles -> build/connect/. Run from anywhere.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).ProviderPath

# Use the npm application, not npm.ps1: the .ps1 shim can fail under strict mode.
$npm = (Get-Command -Name npm -CommandType Application | Select-Object -First 1).Source

function Invoke-Npm {
    & $npm @args
    if ($LASTEXITCODE -ne 0) {
        throw "npm $args failed with exit code $LASTEXITCODE"
    }
}

Push-Location -LiteralPath (Join-Path $root 'js')
try {
    Invoke-Npm ci
    Invoke-Npm run build
    Invoke-Npm run stage:connect
}
finally {
    Pop-Location
}

Write-Host 'Built. Serve the connect page with:'
Write-Host "  cd `"$(Join-Path $root 'build\connect')`""
Write-Host '  python -m http.server 8061 --bind 127.0.0.1'
Write-Host 'Then run the game, from the repo root, with:'
Write-Host "  cd `"$root`""
Write-Host '  godot --path . res://spikes/desktop_handoff/desktop_handoff.tscn'
Write-Host '  (on Windows, "godot" is the Godot 4.7.2 console executable)'
