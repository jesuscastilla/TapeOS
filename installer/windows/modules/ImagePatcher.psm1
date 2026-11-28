#Requires -Version 5.1
<#
.SYNOPSIS
    Localizador y Ensamblador de Imagenes (.img) para las 3 Ediciones de TapeOS v2
#>

function Find-TapeOSLocalImage {
    [CmdletBinding()]
    param(
        [ValidateSet("free", "igpu", "dgpu")]
        [string]$Edition = "dgpu",
        [string]$RecoveryCodename = "moonstone",
        [string]$RepoRoot = ""
    )

    $searchDirs = New-Object System.Collections.Generic.List[string]
    if ($RepoRoot -and (Test-Path -LiteralPath (Join-Path $RepoRoot "dist"))) {
        $searchDirs.Add((Join-Path $RepoRoot "dist"))
    }
    foreach ($d in @("G:\TapeOS\dist", "C:\TapeOS\images", "C:\TapeOS\dist")) {
        if ((Test-Path -LiteralPath $d) -and (-not $searchDirs.Contains($d))) {
            $searchDirs.Add($d)
        }
    }

    $patterns = switch ($Edition) {
        "free" { @("TapeOS-free-*.img", "TapeOS-vaio-mbr-*.img") }
        "dgpu" { @("TapeOS-dgpu-*.img", "TapeOS-$RecoveryCodename-dgpu*.img") }
        default { @("TapeOS-igpu-*.img", "TapeOS-$RecoveryCodename-*.img", "TapeOS-dgpu-*.img") }
    }

    foreach ($dir in $searchDirs) {
        foreach ($pat in $patterns) {
            $hit = Get-ChildItem -Path (Join-Path $dir $pat) -File -ErrorAction SilentlyContinue |
                   Sort-Object LastWriteTime -Descending | Select-Object -First 1
            if ($hit) { return $hit.FullName }
        }
    }
    return $null
}

function Update-TapeOSMountedUsbConfig {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][int]$DiskNumber,
        [ValidateSet("free", "igpu", "dgpu")][string]$Edition = "dgpu",
        [string]$OptionsCsv = "",
        [string[]]$Profiles = @(),
        [string]$GrubContent = "",
        [string]$CfgContent = ""
    )

    Start-Sleep -Seconds 2
    $parts = @(Get-Partition -DiskNumber $DiskNumber -ErrorAction SilentlyContinue)
    foreach ($p in $parts) {
        $dl = $p.DriveLetter
        if (-not $dl) { continue }
        $rootPath = "$($dl):\"
        foreach ($sub in @("tapeos\tapeos.cfg", "gbos\tapeos.cfg")) {
            $cfgTarget = Join-Path $rootPath $sub
            $parentDir = Split-Path -Parent $cfgTarget
            if ((Test-Path -LiteralPath $parentDir) -and $CfgContent) {
                [System.IO.File]::WriteAllBytes($cfgTarget, [System.Text.Encoding]::UTF8.GetBytes($CfgContent))
            }
        }
        foreach ($gsub in @("boot\grub\grub.cfg", "EFI\BOOT\grub.cfg")) {
            $grubTarget = Join-Path $rootPath $gsub
            if ((Test-Path -LiteralPath (Split-Path -Parent $grubTarget)) -and $GrubContent) {
                [System.IO.File]::WriteAllBytes($grubTarget, [System.Text.Encoding]::UTF8.GetBytes($GrubContent))
            }
        }
    }
}

Export-ModuleMember -Function Find-TapeOSLocalImage, Update-TapeOSMountedUsbConfig
