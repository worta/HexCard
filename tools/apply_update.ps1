param(
  [int]$OldPid,
  [string]$ZipPath,
  [string]$InstallDir,
  [string]$ExePath
)

$ErrorActionPreference = 'Stop'

# Wait for the running HexCard.exe process to exit cleanly
for ($i = 0; $i -lt 60; $i++) {
  if (-not (Get-Process -Id $OldPid -ErrorAction SilentlyContinue)) { break }
  Start-Sleep -Milliseconds 250
}

$stage = Join-Path ([System.IO.Path]::GetDirectoryName($ZipPath)) 'staging'
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }

Expand-Archive -Path $ZipPath -DestinationPath $stage -Force
Copy-Item -Path (Join-Path $stage '*') -Destination $InstallDir -Recurse -Force

Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item $ZipPath -Force -ErrorAction SilentlyContinue

Start-Process -FilePath $ExePath -WorkingDirectory $InstallDir
