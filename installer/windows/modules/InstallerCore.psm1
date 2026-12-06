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
        @{ Name = "UsbFlasher";       Probe = "Start-TapeOSUsbFlash" },
        @{ Name = "FrameworkBuilder"; Probe = "Invoke-TapeOSBuildUsbFromUpstream" }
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
        [ValidateSet("auto", "free", "full", "igpu", "dgpu")]
        [string]$Preference = "auto",
        [object]$Hardware = $null
    )

    if ($Preference -in @("igpu", "dgpu")) { return "full" }
    if ($Preference -ne "auto") { return $Preference }
    if (-not $Hardware) { $Hardware = Get-TapeOSHardwareReport }
    $rec = [string]$Hardware.Recommendations.Edition
    if ($rec -in @("igpu", "dgpu")) { return "full" }
    return $rec
}

function Get-TapeOSEditionLabel {
    param([string]$Edition)
    if ($Edition -in @("igpu", "dgpu")) { $Edition = "full" }
    switch ($Edition) {
        "free" { return "TapeOS Free (sin servicios de Google - GPU integrada o dedicada)" }
        "full" { return "TapeOS Completa (con servicios de Google - GPU integrada o dedicada)" }
    }
    return "TapeOS ($Edition)"
}

function Resolve-TapeOSImagePath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][ValidateSet("free", "full", "igpu", "dgpu")][string]$Edition,
        [string]$RepoRoot = "",
        [string]$BaseUrl = "",
        [string]$CustomImagePath = "",
        [scriptblock]$ProgressCallback = $null
    )
    if ($Edition -in @("igpu", "dgpu")) { $Edition = "full" }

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
        [ValidateSet("free", "full", "igpu", "dgpu")][string]$Edition,
        [string]$OptionsCsv = "",
        [string[]]$Profiles = @(),
        [string[]]$BlockedModules = @(),
        [scriptblock]$ProgressCallback = $null,
        [switch]$SkipBootConfig
    )
    if ($Edition -in @("igpu", "dgpu")) { $Edition = "full" }

    Get-TapeOSModule
    Start-TapeOSUsbFlash -ImageFilePath $ImagePath -PhysicalDriveId $PhysicalDriveId -ProgressCallback $ProgressCallback | Out-Null

    $config = $null
    if (-not $SkipBootConfig) {
        $diskNumber = [int]([regex]::Match($PhysicalDriveId, '\d+$').Value)
        try {
            $config = Write-TapeOSBootConfig -DiskNumber $diskNumber -Edition $Edition -OptionsCsv $OptionsCsv -Profiles $Profiles -BlockedModules $BlockedModules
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

function Invoke-TapeOSFullSetup {
    [CmdletBinding()]
    param(
        [ValidateSet("free", "full", "igpu", "dgpu")][string]$Edition = "full",
        [ValidateSet("auto", "google", "crostech", "fydeos", "androidx86")][string]$Provider = "auto",
        [string]$Target = "auto",
        [object]$Hardware = $null,
        [string]$PhysicalDriveId = "",
        [switch]$BuildImageOnly,
        [string]$CustomImagePath = "",
        [string]$CustomBaseArchivePath = "",
        [string]$RepoRoot = "",
        [string]$OutputDir = "",
        [scriptblock]$StageProgress = $null
    )
    if ($Edition -in @("igpu", "dgpu")) { $Edition = "full" }

    Get-TapeOSModule
    if (-not $Hardware) { $Hardware = Get-TapeOSHardwareReport }

    # Caso 1: el usuario eligio una imagen .img ya ensamblada
    if ($CustomImagePath) {
        if (-not (Test-Path -LiteralPath $CustomImagePath)) {
            throw "El archivo .img seleccionado no existe: $CustomImagePath"
        }
        $resolvedImg = (Resolve-Path -LiteralPath $CustomImagePath).Path
        if ($BuildImageOnly) {
            if ($StageProgress) { & $StageProgress 100 "Imagen existente verificada: $resolvedImg" }
            return [PSCustomObject]@{
                Mode      = "image-existing"
                ImagePath = $resolvedImg
                Edition   = $Edition
                Provider  = "local"
                BaseId    = "custom-img"
                Profiles  = ($Hardware.Profiles -join " ")
            }
        }
        if (-not $PhysicalDriveId) { throw "Indica un pendrive USB de destino para grabar $resolvedImg" }
        $blockedMods = if ($Hardware.PSObject.Properties["BlockedModules"] -and $Hardware.BlockedModules) { @($Hardware.BlockedModules) } else { @() }
        $flashRes = Invoke-TapeOSFlashAndConfigure -ImagePath $resolvedImg -PhysicalDriveId $PhysicalDriveId `
            -Edition $Edition -OptionsCsv $Hardware.OptionsCsv -Profiles $Hardware.Profiles -BlockedModules $blockedMods `
            -ProgressCallback {
                param($pct, $speed, $recv, $tot)
                if ($StageProgress) { & $StageProgress ([int](10 + $pct * 0.9)) "Grabando imagen .img: $pct % ($speed MB/s)" }
            }
        if ($StageProgress) { & $StageProgress 100 "Imagen grabada y configurada en $PhysicalDriveId" }
        return [PSCustomObject]@{
            Mode      = "usb-from-img"
            ImagePath = $resolvedImg
            Target    = $PhysicalDriveId
            Edition   = $Edition
            Provider  = "local"
            BaseId    = "custom-img"
            Profiles  = ($Hardware.Profiles -join " ")
            BootConfig = $flashRes.BootConfig
        }
    }

    # Caso 2: Descarga automatica desde Google / cros.tech / FydeOS / Android-x86 + construccion del Framework
    if ($StageProgress) { & $StageProgress 1 "Consultando servidor oficial de imagenes ($Provider) ..." }
    $baseInfo = Resolve-TapeOSUpstreamBase -Provider $Provider -Target $Target -Edition $Edition -Hardware $Hardware

    $blockedMods = if ($Hardware.PSObject.Properties["BlockedModules"] -and $Hardware.BlockedModules) { @($Hardware.BlockedModules) } else { @() }

    if ($BuildImageOnly) {
        $builtImg = New-TapeOSImageFromUpstream -Edition $Edition -BaseInfo $baseInfo `
            -OutputDir $OutputDir -RepoRoot $RepoRoot -LocalArchiveOverride $CustomBaseArchivePath `
            -OptionsCsv $Hardware.OptionsCsv -Profiles $Hardware.Profiles -BlockedModules $blockedMods -StageProgress $StageProgress
        return [PSCustomObject]@{
            Mode      = "image-built"
            ImagePath = $builtImg
            Edition   = $Edition
            Provider  = $baseInfo.Provider
            BaseId    = $baseInfo.Id
            BaseUrl   = $baseInfo.Url
            Profiles  = ($Hardware.Profiles -join " ")
        }
    }

    if (-not $PhysicalDriveId) {
        throw "Selecciona un pendrive USB de destino o activa el modo de generacion de archivo .img."
    }

    $usbRes = Invoke-TapeOSBuildUsbFromUpstream -PhysicalDriveId $PhysicalDriveId -Edition $Edition -BaseInfo $baseInfo `
        -RepoRoot $RepoRoot -LocalArchiveOverride $CustomBaseArchivePath `
        -OptionsCsv $Hardware.OptionsCsv -Profiles $Hardware.Profiles -BlockedModules $blockedMods -StageProgress $StageProgress
    return [PSCustomObject]@{
        Mode     = "usb-built"
        Target   = $PhysicalDriveId
        Edition  = $Edition
        Provider = $baseInfo.Provider
        BaseId   = $baseInfo.Id
        BaseUrl  = $baseInfo.Url
        Profiles = $usbRes.Profiles
    }
}

Export-ModuleMember -Function Get-TapeOSModule, Resolve-TapeOSEdition, Get-TapeOSEditionLabel,
    Resolve-TapeOSImagePath, Invoke-TapeOSFlashAndConfigure, Invoke-TapeOSFullSetup
