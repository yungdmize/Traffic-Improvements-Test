# Builds dist\traffic_driver_styles.zip (the mod) from mod\ with forward-slash entry names
# (Windows PowerShell 5.1's Compress-Archive writes backslashes, which BeamNG does not read).
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$src = Join-Path $root 'mod'
$dist = Join-Path $root 'dist'
$zipPath = Join-Path $dist 'traffic_driver_styles.zip'
New-Item -ItemType Directory -Force $dist | Out-Null
if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::Open($zipPath, 'Create')
try {
  Get-ChildItem $src -Recurse -File | ForEach-Object {
    $rel = $_.FullName.Substring($src.Length + 1) -replace '\\', '/'
    [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $_.FullName, $rel, 'Optimal') | Out-Null
    Write-Output "  + $rel"
  }
} finally { $zip.Dispose() }
Write-Output "built $zipPath ($((Get-Item $zipPath).Length) bytes)"
