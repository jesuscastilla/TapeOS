#Requires -Version 5.1
<#
.SYNOPSIS
    Nucleo del instalador TapeOS: deteccion, seleccion de edicion, imagen y grabacion.
.DESCRIPTION
    Orquesta los modulos HardwareDetector, BaseDownloader, ImagePatcher, BootManager
    y UsbFlasher. Sin dependencias externas; compatible con Windows PowerShell 5.1.
#>

$Script:ModuleDir = if ($PSScriptRoot) { $PSScriptRoot } elseif ($MyInvocation.MyCommand.Path) { Split-Path -Parent $MyInvocation.MyCommand.Path } else { "" }

function Get-TapeOSModule {
    $map = @(
        @{ Name = "HardwareDetector"; Probe = "Get-TapeOSHardwareReport" },
        @{ Name = "BaseDownloader";   Probe = "Start-TapeOSDownload" },
        @{ Name = "ImagePatcher";     Probe = "Find-TapeOSLocalImage" },
        @{ Name = "BootManager";      Probe = "New-TapeOSGrubConfig" },
        @{ Name = "UsbFlasher";       Probe = "Start-TapeOSUsbFlash" }
    )
    foreach ($entry in $map) {
        if (Get-Command $entry.Probe -ErrorAction SilentlyContinue) { continue }
        if ($Script:ModuleDir) {
            $p = Join-Path $Script:ModuleDir "$($entry.Name).psm1"
            if (Test-Path -LiteralPath $p) { Import-Module $p -DisableNameChecking }
        }
    }
}

function Resolve-TapeOSEdition {
    [CmdletBinding()]
    param(
        [ValidateSet("auto", "free", "igpu", "dgpu")]
        [string]$Preference = "auto",
        [object]$Hardware = $null
    )

    if ($Preference -ne "auto") { return $Preference }
    if (-not $Hardware) { $Hardware = Get-TapeOSHardwareReport }
    return $Hardware.Recommendations.Edition
}

function Get-TapeOSEditionLabel {
    param([string]$Edition)
    switch ($Edition) {
        "free" { return "TapeOS Free (sin Google, Bliss OS / Android-x86)" }
        "igpu" { return "TapeOS Integrada (graficos integrados Intel/AMD)" }
        "dgpu" { return "TapeOS Dedicada (NVIDIA NVK / AMD RADV / Intel Arc)" }
    }
    return "TapeOS ($Edition)"
}

function Resolve-TapeOSImagePath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][ValidateSet("free", "igpu", "dgpu")][string]$Edition,
        [string]$RepoRoot = "",
        [string]$BaseUrl = "",
        [string]$CustomImagePath = "",
        [scriptblock]$ProgressCallback = $null
    )

    Get-TapeOSModule

    # 0) Imagen manual elegida por el usuario
    if ($CustomImagePath) {
        if (-not (Test-Path -LiteralPath $CustomImagePath)) {
            throw "El archivo de imagen seleccionado no existe: $CustomImagePath"
        }
        return (Resolve-Path -LiteralPath $CustomImagePath).Path
    }

    # 1) Imagen local (patron exacto de la edicion, sin fallbacks silenciosos)
    $local = Find-TapeOSLocalImage -Edition $Edition -RepoRoot $RepoRoot
    if ($local) {
        Write-Host "[TapeOS] Imagen local: $local"
        return $local
    }

    # 2) Descarga desde el catalogo remoto
    Write-Host "[TapeOS] No hay imagen local '$Edition'; buscando en el catalogo remoto ..."
    return Get-TapeOSRemoteImage -Edition $Edition -BaseUrl $BaseUrl -ProgressCallback $ProgressCallback
}

function Invoke-TapeOSFlashAndConfigure {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$ImagePath,
        [Parameter(Mandatory = $true)][string]$PhysicalDriveId,
        [ValidateSet("free", "igpu", "dgpu")][string]$Edition,
        [string]$OptionsCsv = "",
        [string[]]$Profiles = @(),
        [scriptblock]$ProgressCallback = $null,
        [switch]$SkipBootConfig
    )

    Get-TapeOSModule
    Start-TapeOSUsbFlash -ImageFilePath $ImagePath -PhysicalDriveId $PhysicalDriveId -ProgressCallback $ProgressCallback | Out-Null

    $config = $null
    if (-not $SkipBootConfig) {
        $diskNumber = [int]([regex]::Match($PhysicalDriveId, '\d+$').Value)
        try {
            $config = Write-TapeOSBootConfig -DiskNumber $diskNumber -Edition $Edition -OptionsCsv $OptionsCsv -Profiles $Profiles
        } catch {
            Write-Warning "La imagen se grabo, pero no se pudo ajustar la configuracion de arranque: $_"
        }
    }

    return [PSCustomObject]@{
        ImagePath = $ImagePath
        Target    = $PhysicalDriveId
        Edition   = $Edition
        BootConfig = $config
    }
}

Export-ModuleMember -Function Get-TapeOSModule, Resolve-TapeOSEdition, Get-TapeOSEditionLabel,
    Resolve-TapeOSImagePath, Invoke-TapeOSFlashAndConfigure
