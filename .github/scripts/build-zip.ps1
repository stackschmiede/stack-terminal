# Packt das ZIP für die manuelle Installation (Option B der Release-Notes).
# Gemeinsam für release.yml und pr-build.yml, damit beide dasselbe Paket bauen.
# Nimmt nur versionierte Dateien: Build-Ausgabe (install/Output) und lokale,
# ignorierte Dateien (z. B. config/wezterm.personal.lua) bleiben draußen.
#
#   pwsh ./.github/scripts/build-zip.ps1 -Name TerminalStack-v1.2.3.zip
#
# Nur PowerShell 7: Compress-Archive in Windows PowerShell 5.1 schreibt die Pfade
# im ZIP mit Backslash (config\wezterm.lua), unter Linux/macOS kaputt.
#Requires -Version 7.0
param(
    [Parameter(Mandatory = $true)]
    [string] $Name
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
Set-Location $root

$include = @('config', 'install', 'docs', 'README.md', 'CHANGELOG.md', 'LICENSE')
$files = @(git -c core.quotepath=off ls-files -- $include)
if ($LASTEXITCODE -ne 0) { throw "git ls-files fehlgeschlagen (exit $LASTEXITCODE)" }
if ($files.Count -eq 0) { throw 'keine versionierten Dateien gefunden' }

$zip = Join-Path $root $Name
$stage = Join-Path ([IO.Path]::GetTempPath()) ('terminalstack-zip-' + [guid]::NewGuid())
try {
    foreach ($f in $files) {
        $dest = Join-Path $stage $f
        New-Item -ItemType Directory -Force -Path (Split-Path $dest) | Out-Null
        Copy-Item -LiteralPath $f -Destination $dest
    }
    Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip -Force
} finally {
    if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
}

# Gegenprobe: das ZIP enthält genau die versionierten Dateien, nicht mehr, nicht weniger.
# Namen roh vergleichen (nicht normalisieren), damit Backslash-Pfade auffallen.
Add-Type -AssemblyName System.IO.Compression.FileSystem
$z = [IO.Compression.ZipFile]::OpenRead($zip)
try {
    $entries = @($z.Entries | Where-Object { $_.Name } | ForEach-Object { $_.FullName })
} finally {
    $z.Dispose()
}
$missing = @($files | Where-Object { $_ -notin $entries })
$extra = @($entries | Where-Object { $_ -notin $files })
if ($missing.Count -or $extra.Count) {
    throw "ZIP weicht ab. fehlt: $($missing -join ', ') | zu viel: $($extra -join ', ')"
}
Write-Output "${Name}: $($entries.Count) Dateien"
