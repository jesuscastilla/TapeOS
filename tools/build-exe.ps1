#Requires -Version 5.1
<#
.SYNOPSIS
    Empaqueta el instalador de TapeOS en un ejecutable autocontenido (ps2exe).
.DESCRIPTION
    Genera TapeOS-Installer-<version>.exe con el icono de TapeOS y un ZIP con el
    instalador completo (GUI + CLI + modulos + assets). Lo usa el workflow de
    releases (en cada commit a main se publica el ejecutable en GitHub Releases).
#>
param(
    [string]$Version = "2.0.0-alpha.3",
    [string]$OutputDir = "",
    [string]$IconPath = ""
)

$ErrorActionPreference = "Stop"
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$InstallerDir = Join-Path $Here "installer\windows"
$AssetsDir = Join-Path $InstallerDir "..\assets"

if (-not $OutputDir) { $OutputDir = Join-Path $Here "dist" }
New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null

if (-not $IconPath) { $IconPath = Join-Path $AssetsDir "tapeos.ico" }
if (-not (Test-Path -LiteralPath $IconPath)) {
    Write-Warning "No se encontro $IconPath; el EXE se generara sin icono"
    $IconPath = ""
}

# 1) Preparar ps2exe (se instala desde PSGallery si no esta)
if (-not (Get-Command ps2exe -ErrorAction SilentlyContinue)) {
    Write-Host "[TapeOS] Instalando modulo ps2exe ..."
    Set-PSRepository -Name PSGallery -InstallationPolicy Trusted -ErrorAction SilentlyContinue
    Install-Module -Name ps2exe -Scope CurrentUser -Force -SkipPublisherCheck
}
$ps2exeScript = Join-Path (Split-Path -Parent (Get-Command ps2exe).Source) "ps2exe.ps1"
if (-not (Test-Path -LiteralPath $ps2exeScript)) { throw "No se encontro ps2exe.ps1" }

# 2) Compilar el EXE
$exeOut = Join-Path $OutputDir "TapeOS-Installer-$Version.exe"
Write-Host "[TapeOS] Compilando $exeOut ..."
$ps2exeArgs = @{
    inputFile   = (Join-Path $InstallerDir "TapeOS-Installer.ps1")
    outputFile  = $exeOut
    noConsole   = $false
    title       = "Instalador de TapeOS $Version"
    description = "Instalador y grabador de TapeOS: Android de escritorio en tu PC."
    product     = "TapeOS"
    company     = "DiploTech"
    copyright   = "TapeOS - GNU GPLv3"
    version     = ($Version.TrimStart("v"))
}
if ($IconPath) { $ps2exeArgs["iconFile"] = $IconPath }
& $ps2exeScript @ps2exeArgs
if (-not (Test-Path -LiteralPath $exeOut)) { throw "ps2exe no genero el ejecutable" }
Write-Host "[TapeOS] EXE generado: $exeOut"

# 3) ZIP con el instalador completo
$zipOut = Join-Path $OutputDir "TapeOS-Windows-Installer-$Version.zip"
if (Test-Path -LiteralPath $zipOut) { Remove-Item -LiteralPath $zipOut -Force }
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::Open($zipOut, "Create")
try {
    foreach ($item in (Get-ChildItem -LiteralPath $InstallerDir -Recurse -File)) {
        $rel = $item.FullName.Substring($InstallerDir.Length + 1)
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $item.FullName, "installer/windows/$rel", [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
    }
    foreach ($asset in (Get-ChildItem -LiteralPath $AssetsDir -File)) {
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $asset.FullName, "installer/assets/$($asset.Name)", [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
    }
    foreach ($doc in @("README.es.md", "CHANGELOG.md", "LICENSE")) {
        $dp = Join-Path $Here $doc
        if (Test-Path -LiteralPath $dp) {
            [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $dp, $doc, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
        }
    }
} finally {
    $zip.Dispose()
}
Write-Host "[TapeOS] ZIP generado: $zipOut"
Write-Host "[TapeOS] Listo."
