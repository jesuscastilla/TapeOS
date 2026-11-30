#Requires -Version 5.1
<#
.SYNOPSIS
    Empaqueta los paquetes ligeros del Framework de TapeOS (sin bases propietarias)
    para que el instalador autonomo pueda descargarlos bajo demanda desde Releases.
.DESCRIPTION
    Genera en dist/:
      - TapeOS-Framework-free.zip, TapeOS-Framework-igpu.zip, TapeOS-Framework-dgpu.zip
      - TapeOS-Runtime.zip (stage0, perfiles, firmware, Vulkan NVK/RADV, instalador a disco)
      - framework-manifest.json (tamanos y SHA-256)
#>
param(
    [string]$OutputDir = "",
    [switch]$Upload,
    [string]$ReleaseTag = "latest-build",
    [string]$Repo = "jesuscastilla/TapeOS"
)

$ErrorActionPreference = "Stop"
$Here = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$RepoRoot = Split-Path -Parent $Here
$FwRoot = Join-Path $RepoRoot "framework"
if (-not $OutputDir) { $OutputDir = Join-Path $RepoRoot "dist" }
New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null

Add-Type -AssemblyName System.IO.Compression.FileSystem

function New-TapeOSZipFromSubdirs {
    param(
        [string]$BaseDir,
        [string[]]$RelSubdirs,
        [string]$ZipPath
    )
    if (Test-Path -LiteralPath $ZipPath) { Remove-Item -LiteralPath $ZipPath -Force }
    $zip = [System.IO.Compression.ZipFile]::Open($ZipPath, "Create")
    try {
        foreach ($sub in $RelSubdirs) {
            $fullSub = Join-Path $BaseDir $sub
            if (-not (Test-Path -LiteralPath $fullSub)) { continue }
            if ((Get-Item -LiteralPath $fullSub).PSIsContainer) {
                foreach ($f in (Get-ChildItem -LiteralPath $fullSub -Recurse -File)) {
                    $rel = $f.FullName.Substring($BaseDir.Length + 1).Replace('\', '/')
                    [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $f.FullName, $rel, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
                }
            } else {
                $rel = $sub.Replace('\', '/')
                [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $fullSub, $rel, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
            }
        }
    } finally {
        $zip.Dispose()
    }
}

$manifest = @{
    generated = (Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ")
    packages  = @()
}

foreach ($ed in @("free", "igpu", "dgpu")) {
    $edDir = Join-Path $FwRoot "editions\$ed"
    if (-not (Test-Path -LiteralPath (Join-Path $edDir "BOOTX64.EFI"))) {
        Write-Warning "Omitiendo $ed (no esta compilado BOOTX64.EFI localmente)"
        continue
    }
    $zOut = Join-Path $OutputDir "TapeOS-Framework-$ed.zip"
    Write-Host "[TapeOS] Empaquetando $zOut ..."
    New-TapeOSZipFromSubdirs -BaseDir $FwRoot -RelSubdirs @("editions\$ed") -ZipPath $zOut
    $fi = Get-Item -LiteralPath $zOut
    $sha = (Get-FileHash -LiteralPath $zOut -Algorithm SHA256).Hash.ToLower()
    $manifest.packages += @{ name = $fi.Name; bytes = $fi.Length; sha256 = $sha }
}

$rtZip = Join-Path $OutputDir "TapeOS-Runtime.zip"
Write-Host "[TapeOS] Empaquetando $rtZip ..."
New-TapeOSZipFromSubdirs -BaseDir $FwRoot -RelSubdirs @("runtime", "profiles", "bases") -ZipPath $rtZip
$rtFi = Get-Item -LiteralPath $rtZip
$rtSha = (Get-FileHash -LiteralPath $rtZip -Algorithm SHA256).Hash.ToLower()
$manifest.packages += @{ name = $rtFi.Name; bytes = $rtFi.Length; sha256 = $rtSha }

$manPath = Join-Path $OutputDir "framework-manifest.json"
[System.IO.File]::WriteAllText($manPath, ($manifest | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding($false)))
Write-Host "[TapeOS] Manifiesto escrito en $manPath"

if ($Upload) {
    $gh = Get-Command gh.exe -ErrorAction SilentlyContinue
    if (-not $gh) { throw "Se requiere GitHub CLI (gh) autenticado para subir paquetes con -Upload." }
    $uploadFiles = @($manPath)
    foreach ($pkg in $manifest.packages) {
        $uploadFiles += (Join-Path $OutputDir $pkg.name)
    }
    Write-Host "[TapeOS] Subiendo $($uploadFiles.Count) artefactos del Framework al release '$ReleaseTag' ($Repo) ..."
    & $gh.Source release upload $ReleaseTag @uploadFiles --repo $Repo --clobber
    if ($LASTEXITCODE -ne 0) {
        throw "Fallo al subir los paquetes del Framework a GitHub Releases (gh exit $LASTEXITCODE)."
    }
    Write-Host "[TapeOS] Paquetes del Framework publicados en https://github.com/$Repo/releases/tag/$ReleaseTag"
}
