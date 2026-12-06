#Requires -Version 5.1
<#
.SYNOPSIS
    Generador de Configuracion GRUB y tapeos.cfg para TapeOS v2
#>

function New-TapeOSGrubConfig {
    [CmdletBinding()]
    param(
        [ValidateSet("free", "full", "igpu", "dgpu")]
        [string]$Edition = "full",
        [string]$OptionsCsv = "storage-nvme-vmd,storage-sata-ahci",
        [string[]]$BlockedModules = @()
    )
    if ($Edition -in @("igpu", "dgpu")) { $Edition = "full" }

    $blArg = ""
    $cleanBlocked = @($BlockedModules | Where-Object { $_ -and $_.Trim() } | Select-Object -Unique)
    if ($cleanBlocked.Count -gt 0) {
        $blArg = " modprobe.blacklist=" + ($cleanBlocked -join ",")
    }

    $gpuKargs = "nouveau.modeset=1 nouveau.atomic=1 nouveau.tapeos_cap_1080p=0 nouveau.pstate=1"
    $extraKargs = "$gpuKargs usbcore.autosuspend=-1$blArg"
    $title = if ($Edition -eq "free") { "TapeOS Free" } else { "TapeOS" }
    $safeExtra = if ($Edition -eq "free") { "HWACCEL=0 " } else { "" }

    $lines = @(
        "set timeout=4",
        "set default=0",
        "set menu_color_normal=cyan/black",
        "set menu_color_highlight=black/cyan",
        "",
        "set kimg=/EFI/BOOT/KERNELX64.EFI",
        "",
        "menuentry `"$title`" {",
        "    linux `$kimg quiet loglevel=0 vt.global_cursor_default=0 fbcon=vc:2-6 options=$OptionsCsv $extraKargs",
        "}",
        "",
        "menuentry `"$title (Safe Mode - No Hardware Acceleration)`" {",
        "    linux `$kimg nomodeset ${safeExtra}-v loglevel=7 options=gpu-vesa-safe,$OptionsCsv usbcore.autosuspend=-1$blArg",
        "}",
        "",
        "menuentry `"$title (Verbose Diagnostics)`" {",
        "    linux `$kimg -v loglevel=7 options=$OptionsCsv $extraKargs",
        "}",
        "",
        "menuentry `"Install $title to Internal Disk`" {",
        "    linux `$kimg mode=install -v loglevel=4 options=$OptionsCsv nouveau.modeset=1 nouveau.atomic=1 nouveau.tapeos_cap_1080p=0 usbcore.autosuspend=-1$blArg",
        "}",
        "",
        "menuentry `"Power Off`" {",
        "    halt",
        "}"
    )
    return ($lines -join "`n") + "`n"
}

function New-TapeOSRuntimeConfig {
    [CmdletBinding()]
    param(
        [ValidateSet("free", "full", "igpu", "dgpu")]
        [string]$Edition = "full",
        [string[]]$Profiles = @(),
        [string[]]$BlockedModules = @()
    )
    if ($Edition -in @("igpu", "dgpu")) { $Edition = "full" }

    $reqAvx = if ($Edition -eq "free") { "0" } else { "1" }
    $profStr = ($Profiles -join " ").Trim()
    $modOpts = "nouveau.modeset=1 nouveau.atomic=1 nouveau.tapeos_cap_1080p=0 nouveau.pstate=1 btusb.enable_autosuspend=0 mt7921_common.disable_clc=1"
    $cleanBlocked = @($BlockedModules | Where-Object { $_ -and $_.Trim() } | Select-Object -Unique)
    if ($cleanBlocked.Count -gt 0) {
        $blTokens = ($cleanBlocked | ForEach-Object { "blacklist=$_" }) -join " "
        $modOpts = "$modOpts $blTokens"
    }

    $lines = @(
        "# MODE: boot | live | ask = boot Android; install = run install.sh",
        "MODE=boot",
        "EDITION=$Edition",
        "REQUIRE_AVX=$reqAvx",
        "DENSITY=auto",
        "DEVICE_NAME=TapeOS",
        "HIDE_BATTERY=auto",
        "DESKTOP_LID_OPEN=1",
        "HWDETECT=1",
        "PROFILES=`"$profStr`"",
        "PROFILES_AUTO=1",
        "MODOPTS=`"$modOpts`""
    )
    return ($lines -join "`n") + "`n"
}

Export-ModuleMember -Function New-TapeOSGrubConfig, New-TapeOSRuntimeConfig
