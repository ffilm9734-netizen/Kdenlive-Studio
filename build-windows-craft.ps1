[CmdletBinding()]
param([string]$Craft = "craft", [switch]$SkipPackage)
$ErrorActionPreference = 'Stop'
function Invoke-Craft([string[]]$CraftArgs) {
  Write-Host "[Kdenlive Studio] craft $($CraftArgs -join ' ')" -ForegroundColor Cyan
  & $Craft @CraftArgs
  if ($LASTEXITCODE -ne 0) { throw "Craft failed ($LASTEXITCODE): $($CraftArgs -join ' ')" }
}
if (-not (Get-Command $Craft -ErrorAction SilentlyContinue)) {
  throw "KDE Craft command '$Craft' was not found. Install and initialize KDE Craft for Windows first: https://community.kde.org/Craft"
}
Invoke-Craft @('--option','kdenlive.version=master','kdenlive')
if (-not $SkipPackage) { Invoke-Craft @('--package','kdenlive') }
Write-Host "Craft build/package commands completed. Check CraftRoot/tmp for the generated package; launch it and test SAM 2 before distribution." -ForegroundColor Green
