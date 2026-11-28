#Requires -Version 5.1
# TapeOS-CLI.ps1 - Instalador / grabador de TapeOS por consola (solo espanol, sin WSL).
# Uso: .\TapeOS-CLI.ps1 [-ImagePath ruta.img] [-DownloadOnly]   (ejecutar como administrador)
param(
    [string]$ImagePath = "",
    [switch]$DownloadOnly
)

$ErrorActionPreference = "Stop"
$Here = if ($PSScriptRoot) {
    $PSScriptRoot
} elseif ($MyInvocation.MyCommand.Path) {
    Split-Path -Parent $MyInvocation.MyCommand.Path
} else {
    [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\')
}
$Root = try { [System.IO.Path]::GetFullPath((Join-Path $Here "..\..")) } catch { $Here }
$ModuleDir = Join-Path $Here "modules"

function Write-TapeOSHeader {
    Write-Host ""
    Write-Host "==============================================" -ForegroundColor Cyan
    Write-Host "  TapeOS - Instalador / Grabador (v2)" -ForegroundColor Cyan
    Write-Host "  Android de escritorio en tu PC" -ForegroundColor DarkCyan
    Write-Host "==============================================" -ForegroundColor Cyan
    Write-Host ""
}

function Test-TapeOSAdmin {
    $isAdmin = $false
    try {
        $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { }
    return $isAdmin
}

$moduleProbes = @(
    @{ Name = "HardwareDetector"; Probe = "Get-TapeOSHardwareReport" },
    @{ Name = "BaseDownloader";   Probe = "Start-TapeOSDownload" },
    @{ Name = "ImagePatcher";     Probe = "Find-TapeOSLocalImage" },
    @{ Name = "BootManager";      Probe = "New-TapeOSGrubConfig" },
    @{ Name = "UsbFlasher";       Probe = "Start-TapeOSUsbFlash" },
    @{ Name = "InstallerCore";    Probe = "Resolve-TapeOSEdition" }
)
foreach ($entry in $moduleProbes) {
    if (Get-Command $entry.Probe -ErrorAction SilentlyContinue) { continue }
    $p = Join-Path $ModuleDir "$($entry.Name).psm1"
    if (Test-Path -LiteralPath $p) { Import-Module $p -DisableNameChecking }
}

Write-TapeOSHeader

if (-not (Test-TapeOSAdmin)) {
    Write-Host "Este asistente necesita permisos de administrador (grabacion de discos)." -ForegroundColor Yellow
    Write-Host "Vuelve a ejecutarlo desde una consola elevada." -ForegroundColor Yellow
    exit 1
}

# --- 1. Deteccion de hardware ---
Write-Host "[1/5] Analizando el hardware de este equipo ..." -ForegroundColor Green
$Hw = Get-TapeOSHardwareReport
if (-not $Hw) { Write-Host "No se pudo detectar el hardware. Saliendo." -ForegroundColor Red; exit 1 }
Write-Host ""
Write-Host "  Equipo:      $($Hw.DMI.Vendor) $($Hw.DMI.Model)" 
Write-Host "  CPU:         $($Hw.CPU.Name)"
Write-Host "  AVX2:        $($Hw.CPU.HasAVX2)   SSE4.2: $($Hw.CPU.HasSSE42)"
Write-Host "  Firmware:    $($Hw.Firmware.Type)   SecureBoot: $($Hw.Firmware.SecureBoot)"
Write-Host "  GPUs:        $(($Hw.GPU | ForEach-Object { "$($_.Name) [$($_.VendorId):$($_.DeviceId)]" }) -join ', ')"
Write-Host "  Sobremesa:   $($Hw.DMI.IsDesktop)"
Write-Host "  Recomendacion: $($Hw.Recommendations.Edition) (recovery: $($Hw.Recommendations.RecoveryCodename))"
Write-Host ""

if (-not $Hw.CPU.HasAVX2) {
    Write-Host "  AVISO: esta CPU no tiene AVX2. Las ediciones Integrada y Dedicada no arrancaran;" -ForegroundColor Yellow
    Write-Host "  se recomienda TapeOS Free." -ForegroundColor Yellow
    Write-Host ""
}

# --- 2. Seleccion de edicion ---
Write-Host "[2/5] Elige la edicion:" -ForegroundColor Green
Write-Host "  A) Automatica (recomendada): $($Hw.Recommendations.Edition)"
Write-Host "  1) TapeOS Free (sin Google: Bliss OS / Android-x86)"
Write-Host "  2) TapeOS Integrada (graficos integrados Intel/AMD)"
Write-Host "  3) TapeOS Dedicada (NVIDIA NVK / AMD RADV / Intel Arc)"
$sel = (Read-Host "Opcion (A/1/2/3)").Trim().ToLower()
$Edition = "auto"
switch ($sel) {
    "1" { $Edition = "free" }
    "2" { $Edition = "igpu" }
    "3" { $Edition = "dgpu" }
    default { $Edition = "auto" }
}
$Edition = Resolve-TapeOSEdition -Preference $Edition -Hardware $Hw
Write-Host ""
Write-Host "  Edicion elegida: $(Get-TapeOSEditionLabel -Edition $Edition)" -ForegroundColor Cyan
Write-Host ""

# --- 3. Imagen (local o descarga) ---
Write-Host "[3/5] Localizando la imagen $Edition ..." -ForegroundColor Green
$ImgPath = $null
try {
    $ImgPath = Resolve-TapeOSImagePath -Edition $Edition -RepoRoot $Root -CustomImagePath $ImagePath `
        -ProgressCallback { param($pct, $recv, $tot) Write-Progress -Activity "Descargando imagen $Edition" -Status "$pct % ($([math]::Round($recv/1MB,0)) MB)" -PercentComplete ([int]$pct) }
} catch {
    Write-Host "  ERROR: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
Write-Host "  Imagen: $ImgPath" -ForegroundColor Cyan
Write-Host ""

if ($DownloadOnly) {
    Write-Host "  Modo solo descarga completado: $ImgPath" -ForegroundColor Green
    exit 0
}

# --- 4. Pendrive destino ---
Write-Host "[4/5] Buscando pendrives USB ..." -ForegroundColor Green
$drives = @(Get-TapeOSUsbDrives)
if (-not $drives) {
    Write-Host "  No se ha detectado ningun pendrive USB. Conecta uno y reintenta." -ForegroundColor Red
    exit 1
}
Write-Host "  Pendrives disponibles:"
$i = 1
foreach ($d in $drives) {
    Write-Host "    $i) $($d.DisplayName)"
    $i++
}
$pick = (Read-Host "Numero de pendrive").Trim()
$idx = 0
try { $idx = [int]$pick - 1 } catch { $idx = -1 }
if ($idx -lt 0 -or $idx -ge $drives.Count) { Write-Host "Seleccion invalida." -ForegroundColor Red; exit 1 }
$Target = $drives[$idx]
Write-Host ""
Write-Host "  ADVERTENCIA: se BORRARA por completo $($Target.DisplayName)" -ForegroundColor Red
$confirm = (Read-Host "Escribe SI para confirmar").Trim()
if ($confirm -ne "SI") { Write-Host "Cancelado."; exit 1 }
Write-Host ""

# --- 5. Grabacion + configuracion de arranque ---
Write-Host "[5/5] Grabando y configurando el arranque ..." -ForegroundColor Green
try {
    $res = Invoke-TapeOSFlashAndConfigure -ImagePath $ImgPath -PhysicalDriveId $Target.DeviceID `
        -Edition $Edition -OptionsCsv $Hw.OptionsCsv -Profiles $Hw.Profiles `
        -ProgressCallback { param($pct, $speed, $recv, $tot) Write-Progress -Activity "Grabando TapeOS en $($Target.DeviceID)" -Status "$pct % ($speed MB/s)" -PercentComplete $pct }
    Write-Host ""
    Write-Host "  LISTO. La edicion $Edition quedo grabada en $($Target.DeviceID)." -ForegroundColor Green
    if ($res.BootConfig) {
        Write-Host "  Configuracion de arranque aplicada (perfiles: $($res.BootConfig.Profiles))" -ForegroundColor Green
    }
    Write-Host "  Reinicia el equipo y arranca desde el pendrive (F12/F11/ESC)." -ForegroundColor Green
} catch {
    Write-Host "  ERROR durante la grabacion: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
