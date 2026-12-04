#Requires -Version 5.1
<#
.SYNOPSIS
    Generador de Configuracion GRUB y tapeos.cfg para TapeOS v2
#>

function New-TapeOSGrubConfig {
    [CmdletBinding()]
    param(
        [ValidateSet("free", "igpu", "dgpu")]
        [string]$Edition = "dgpu",
        [string]$OptionsCsv = "storage-nvme-vmd,storage-sata-ahci",
        [string[]]$BlockedModules = @()
    )

    $blArg = ""
    $cleanBlocked = @($BlockedModules | Where-Object { $_ -and $_.Trim() } | Select-Object -Unique)
    if ($cleanBlocked.Count -gt 0) {
        $blArg = " modprobe.blacklist=" + ($cleanBlocked -join ",")
    }

    $extraKargs = "usbcore.autosuspend=-1$blArg"
    if ($Edition -eq "dgpu") {
        $extraKargs = "nouveau.modeset=1 nouveau.atomic=1 usbcore.autosuspend=-1$blArg"
    }
    $title = if ($Edition -eq "free") { "TapeOS Free" } else { "TapeOS" }

    $lines = @(
        "set timeout=4",
        "set default=0",
        "",
        "if [ -e /EFI/BOOT/KERNELX64.EFI ]; then",
        "    set kimg=/EFI/BOOT/KERNELX64.EFI",
        "else",
        "    set kimg=/EFI/BOOT/BOOTX64.EFI",
        "fi",
        "",
        "menuentry `"$title`" {",
        "    linux `$kimg options=$OptionsCsv $extraKargs",
        "}"
    )
    if ($Edition -eq "dgpu") {
        $lines += @(
            "",
            "menuentry `"$title (Alta resolucion 4K sin limite de reloj)`" {",
            "    linux `$kimg options=$OptionsCsv nouveau.modeset=1 nouveau.atomic=1 nouveau.tapeos_cap_1080p=0 usbcore.autosuspend=-1$blArg",
            "}"
        )
    }
    $safeExtra = if ($Edition -eq "free") { "HWACCEL=0 " } else { "" }
    $lines += @(
        "",
        "menuentry `"$title (Modo seguro / sin aceleracion grafica)`" {",
        "    linux `$kimg nomodeset ${safeExtra}options=gpu-vesa-safe,$OptionsCsv loglevel=7 usbcore.autosuspend=-1$blArg",
        "}",
        "",
        "menuentry `"$title (Diagnostico detallado)`" {",
        "    linux `$kimg options=$OptionsCsv loglevel=7 $extraKargs",
        "}",
        "",
        "menuentry `"Instalar $title en disco interno`" {",
        "    linux `$kimg mode=install options=$OptionsCsv $extraKargs",
        "}",
        "",
        "menuentry `"Apagar el equipo`" {",
        "    halt",
        "}"
    )
    return ($lines -join "`n") + "`n"
}

function New-TapeOSRuntimeConfig {
    [CmdletBinding()]
    param(
        [ValidateSet("free", "igpu", "dgpu")]
        [string]$Edition = "dgpu",
        [string[]]$Profiles = @(),
        [string[]]$BlockedModules = @()
    )

    $reqAvx = if ($Edition -eq "free") { "0" } else { "1" }
    $profStr = ($Profiles -join " ").Trim()
    $modOpts = if ($Edition -eq "dgpu") {
        "nouveau.modeset=1 nouveau.atomic=1 btusb.enable_autosuspend=0 mt7921_common.disable_clc=1"
    } else {
        "btusb.enable_autosuspend=0 mt7921_common.disable_clc=1"
    }
    $cleanBlocked = @($BlockedModules | Where-Object { $_ -and $_.Trim() } | Select-Object -Unique)
    if ($cleanBlocked.Count -gt 0) {
        $blTokens = ($cleanBlocked | ForEach-Object { "blacklist=$_" }) -join " "
        $modOpts = "$modOpts $blTokens"
    }

    $lines = @(
        "# MODE: boot | live | ask = arrancar Android; install = ejecutar install.sh",
        "MODE=boot",
        "EDITION=$Edition",
        "REQUIRE_AVX=$reqAvx",
        "DENSITY=auto",
        "DEVICE_MODEL=auto",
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
