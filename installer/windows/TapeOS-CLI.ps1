#Requires -Version 5.1
# TapeOS-CLI.ps1 - Instalador / grabador de TapeOS por consola (solo espanol, sin WSL).
# Uso: .\TapeOS-CLI.ps1 [-Provider auto|google|crostech|fydeos|androidx86] [-Target auto|<id>] [-ImagePath ruta.img] [-BaseArchivePath ruta.zip] [-DownloadOnly]
param(
    [ValidateSet("auto", "google", "crostech", "fydeos", "androidx86")]
    [string]$Provider = "",
    [string]$Target = "auto",
    [string]$ImagePath = "",
    [string]$BaseArchivePath = "",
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
function Find-TapeOSProjectRoot {
    param([string]$StartDir)
    $cur = $StartDir
    for ($d = 0; $d -le 4 -and $cur; $d++) {
        if ((Test-Path -LiteralPath (Join-Path $cur "framework\profiles\catalog.json")) -or
            (Test-Path -LiteralPath (Join-Path $cur "tapeos-config.json"))) {
            return $cur
        }
        $parent = Split-Path -Parent $cur
        if (-not $parent -or $parent -eq $cur) { break }
        $cur = $parent
    }
    return (try { [System.IO.Path]::GetFullPath((Join-Path $StartDir "..\..")) } catch { $StartDir })
}

$Root = Find-TapeOSProjectRoot -StartDir $Here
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
    @{ Name = "FrameworkBuilder"; Probe = "Invoke-TapeOSBuildUsbFromUpstream" },
    @{ Name = "InstallerCore";    Probe = "Invoke-TapeOSFullSetup" }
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
if ($Hw.Network.PrimaryWiFi) {
    Write-Host "  WiFi activa: $($Hw.Network.PrimaryWiFi.Name) [$($Hw.Network.PrimaryWiFi.Generation)]"
}
foreach ($bw in @($Hw.Network.BlockedWiFi)) {
    if ($bw) { Write-Host "  WiFi bloq.:  $($bw.Name) (bloqueada para evitar incompatibilidades)" -ForegroundColor DarkYellow }
}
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

# --- 3. Servidor oficial de imagen base ---
if (-not $ImagePath) {
    if (-not $Provider) {
        Write-Host "[3/5] Elige el servidor oficial para descargar la imagen base:" -ForegroundColor Green
        Write-Host "  A) Automatico (recomendado segun edicion y hardware)"
        Write-Host "  1) Google Oficial (dl.google.com: recoveries GoogleBook OS moonstone, ruby, lapis, mica, quartz)"
        Write-Host "  2) cros.tech (cros.tech/googlebook/: indice en vivo de recoveries GoogleBook OS)"
        Write-Host "  3) FydeOS / openFyde (fydeos.io / GitHub: iris, apu, slim, hd, openfyde)"
        Write-Host "  4) Android-x86 / Bliss OS FOSS (SourceForge / OSDN: android-x86 9.0-r2, Bliss OS 16 FOSS)"
        $psel = (Read-Host "Servidor (A/1/2/3/4)").Trim().ToLower()
        switch ($psel) {
            "1" { $Provider = "google" }
            "2" { $Provider = "crostech" }
            "3" { $Provider = "fydeos" }
            "4" { $Provider = "androidx86" }
            default { $Provider = "auto" }
        }
        if ($Provider -ne "auto") {
            $targets = @(Get-TapeOSProviderTargets -Provider $Provider)
            Write-Host ""
            Write-Host "  Variantes disponibles en ${Provider}:" -ForegroundColor Cyan
            for ($ti = 0; $ti -lt $targets.Count; $ti++) {
                Write-Host "    $ti) $($targets[$ti].Label) [$($targets[$ti].Id)]"
            }
            $tsel = (Read-Host "Variante (Enter o 0 para automatica)").Trim()
            if ($tsel -match '^\d+$' -and [int]$tsel -ge 0 -and [int]$tsel -lt $targets.Count) {
                $Target = $targets[[int]$tsel].Id
            }
        }
    }
    Write-Host ""
}

if ($DownloadOnly) {
    Write-Host "[4/5] Descargando imagen base y construyendo archivo .img con el Framework de TapeOS ..." -ForegroundColor Green
    try {
        $res = Invoke-TapeOSFullSetup -Edition $Edition -Provider $(if ($Provider) { $Provider } else { "auto" }) -Target $Target `
            -Hardware $Hw -BuildImageOnly -CustomImagePath $ImagePath -CustomBaseArchivePath $BaseArchivePath `
            -RepoRoot $Root -StageProgress {
                param($pct, $msg)
                Write-Progress -Activity "Construyendo TapeOS ($Edition)" -Status $msg -PercentComplete ([int]$pct)
            }
        Write-Host ""
        Write-Host "  LISTO. Imagen generada: $($res.ImagePath)" -ForegroundColor Green
        exit 0
    } catch {
        Write-Host "  ERROR: $($_.Exception.Message)" -ForegroundColor Red
        exit 1
    }
}

# --- 4. Pendrive destino ---
Write-Host "[4/5] Buscando pendrives USB ..." -ForegroundColor Green
$drives = @(Get-TapeOSUsbDrives)
if (-not $drives) {
    Write-Host "  No se ha detectado ningun pendrive USB. Conecta uno (o usa -DownloadOnly para generar un .img) y reintenta." -ForegroundColor Red
    exit 1
}
Write-Host "  Pendrives disponibles:"
Write-Host "    0) No grabar en USB: generar archivo .img en dist\"
$i = 1
foreach ($d in $drives) {
    Write-Host "    $i) $($d.DisplayName)"
    $i++
}
$pick = (Read-Host "Opcion (0..$($drives.Count))").Trim()
if ($pick -eq "0") {
    try {
        $res = Invoke-TapeOSFullSetup -Edition $Edition -Provider $(if ($Provider) { $Provider } else { "auto" }) -Target $Target `
            -Hardware $Hw -BuildImageOnly -CustomImagePath $ImagePath -CustomBaseArchivePath $BaseArchivePath `
            -RepoRoot $Root -StageProgress {
                param($pct, $msg)
                Write-Progress -Activity "Construyendo TapeOS ($Edition)" -Status $msg -PercentComplete ([int]$pct)
            }
        Write-Host ""
        Write-Host "  LISTO. Imagen generada: $($res.ImagePath)" -ForegroundColor Green
        exit 0
    } catch {
        Write-Host "  ERROR: $($_.Exception.Message)" -ForegroundColor Red
        exit 1
    }
}
$idx = -1
try { $idx = [int]$pick - 1 } catch { $idx = -1 }
if ($idx -lt 0 -or $idx -ge $drives.Count) { Write-Host "Seleccion invalida." -ForegroundColor Red; exit 1 }
$TargetDrive = $drives[$idx]
Write-Host ""
Write-Host "  ADVERTENCIA: se BORRARA por completo $($TargetDrive.DisplayName)" -ForegroundColor Red
$confirm = (Read-Host "Escribe SI para confirmar").Trim()
if ($confirm -ne "SI") { Write-Host "Cancelado."; exit 1 }
Write-Host ""

# --- 5. Descarga automatica + construccion del Framework + grabacion ---
Write-Host "[5/5] Descargando base oficial, construyendo el Framework de TapeOS y grabando ..." -ForegroundColor Green
try {
    $res = Invoke-TapeOSFullSetup -Edition $Edition -Provider $(if ($Provider) { $Provider } else { "auto" }) -Target $Target `
        -Hardware $Hw -PhysicalDriveId $TargetDrive.DeviceID -CustomImagePath $ImagePath -CustomBaseArchivePath $BaseArchivePath `
        -RepoRoot $Root -StageProgress {
            param($pct, $msg)
            Write-Progress -Activity "TapeOS ($Edition) -> $($TargetDrive.DeviceID)" -Status $msg -PercentComplete ([int]$pct)
        }
    Write-Host ""
    Write-Host "  LISTO. TapeOS ($Edition, origen $($res.Provider)/$($res.BaseId)) quedo construido en $($TargetDrive.DeviceID)." -ForegroundColor Green
    Write-Host "  Perfiles aplicados: $($res.Profiles)" -ForegroundColor Green
    Write-Host "  Reinicia el equipo y arranca desde el pendrive (F12/F11/ESC)." -ForegroundColor Green
} catch {
    Write-Host "  ERROR durante el proceso: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
