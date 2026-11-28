#Requires -Version 5.1
<#
.SYNOPSIS
    Localizador estricto de imagenes TapeOS y escritura de la configuracion de
    arranque (grub.cfg + tapeos.cfg) en el pendrive, asignando letra a la ESP.
.DESCRIPTION
    - Find-TapeOSLocalImage: solo acepta el patron exacto de la edicion pedida
      (TapeOS-<edicion>-*.img); sin fallbacks silenciosos a otras ediciones.
    - Mount-TapeOSTargetPartitions / Dismount-TapeOSTargetPartitions: asignan y
      retiran letras temporales a la ESP (TAPEOS_EFI) y a la particion TAPEOS.
    - Write-TapeOSBootConfig: escribe grub.cfg (ESP) y tapeos.cfg (TAPEOS) con
      los perfiles detectados, en UTF-8 sin BOM.
#>

function Get-TapeOSEditionImagePattern {
    [CmdletBinding()]
    param(
        [ValidateSet("free", "igpu", "dgpu")]
        [string]$Edition
    )
    return "TapeOS-$Edition-*.img"
}

function Find-TapeOSLocalImage {
    [CmdletBinding()]
    param(
        [ValidateSet("free", "igpu", "dgpu")]
        [string]$Edition,
        [string]$RepoRoot = ""
    )

    $searchDirs = New-Object System.Collections.Generic.List[string]
    foreach ($d in @("G:\TapeOS\dist", "C:\TapeOS\images", "C:\TapeOS\dist")) {
        if ((Test-Path -LiteralPath $d) -and (-not $searchDirs.Contains($d))) {
            $searchDirs.Add($d)
        }
    }
    if ($RepoRoot -and (Test-Path -LiteralPath (Join-Path $RepoRoot "dist"))) {
        $searchDirs.Add((Join-Path $RepoRoot "dist"))
    }

    $pattern = Get-TapeOSEditionImagePattern -Edition $Edition
    foreach ($dir in $searchDirs) {
        $hit = Get-ChildItem -Path (Join-Path $dir $pattern) -File -ErrorAction SilentlyContinue |
               Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }
    return $null
}

function Mount-TapeOSTargetPartitions {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][int]$DiskNumber
    )

    $assigned = @()
    $usedLetters = @(Get-Volume | Where-Object { $_.DriveLetter } | ForEach-Object { "$($_.DriveLetter):" })
    $freeLetters = New-Object System.Collections.Generic.List[string]
    foreach ($c in 'M','N','O','P','Q','R','S','T','U','V','W','X','Y','Z') {
        if ($usedLetters -notcontains "${c}:") { $freeLetters.Add("${c}:") }
    }

    $parts = @(Get-Partition -DiskNumber $DiskNumber -ErrorAction SilentlyContinue)
    foreach ($p in $parts) {
        if ($p.DriveLetter) {
            $label = (Get-Volume -Partition $p -ErrorAction SilentlyContinue).FileSystemLabel
            if ($label -eq 'TAPEOS_EFI') { $assigned += [PSCustomObject]@{ PartitionNumber = $p.PartitionNumber; Letter = "$($p.DriveLetter):"; IsEsp = $true } }
            elseif ($label -eq 'TAPEOS') { $assigned += [PSCustomObject]@{ PartitionNumber = $p.PartitionNumber; Letter = "$($p.DriveLetter):"; IsEsp = $false } }
            continue
        }
        $label = (Get-Volume -Partition $p -ErrorAction SilentlyContinue).FileSystemLabel
        $isEsp = ($p.Type -eq 'System') -or ($label -eq 'TAPEOS_EFI')
        $isSys = ($label -eq 'TAPEOS')
        if (-not ($isEsp -or $isSys)) { continue }
        if ($freeLetters.Count -eq 0) {
            Write-Warning "No quedan letras libres para montar las particiones del disco $DiskNumber"
            continue
        }
        $letter = $freeLetters[0]
        $freeLetters.RemoveAt(0)
        try {
            Set-Partition -DiskNumber $DiskNumber -PartitionNumber $p.PartitionNumber -NewDriveLetter ($letter.TrimEnd(':')) -ErrorAction Stop | Out-Null
            $assigned += [PSCustomObject]@{ PartitionNumber = $p.PartitionNumber; Letter = $letter; IsEsp = $isEsp }
        } catch {
            Write-Warning "No se pudo asignar la letra $letter a la particion $($p.PartitionNumber): $_"
        }
    }

    return ,$assigned
}

function Dismount-TapeOSTargetPartitions {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][int]$DiskNumber,
        [Parameter(Mandatory = $true)][object[]]$Assigned
    )

    foreach ($a in $Assigned) {
        try {
            Remove-PartitionAccessPath -DiskNumber $DiskNumber -PartitionNumber $a.PartitionNumber -AccessPath "$($a.Letter)\" -ErrorAction Stop
        } catch {
            Write-Verbose "No se pudo retirar la letra $($a.Letter): $_"
        }
    }
}
function Write-TapeOSBootConfig {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][int]$DiskNumber,
        [ValidateSet("free", "igpu", "dgpu")][string]$Edition = "dgpu",
        [string]$OptionsCsv = "",
        [string[]]$Profiles = @()
    )

    Start-Sleep -Seconds 2
    $assigned = @(Mount-TapeOSTargetPartitions -DiskNumber $DiskNumber)
    if (-not $assigned) {
        throw "No se pudieron montar las particiones del disco $DiskNumber (ESP TAPEOS_EFI / TAPEOS). Conecta de nuevo el pendrive y reintenta."
    }

    $esp = $assigned | Where-Object { $_.IsEsp } | Select-Object -First 1
    $sys = $assigned | Where-Object { -not $_.IsEsp } | Select-Object -First 1

    $grubContent = New-TapeOSGrubConfig -Edition $Edition -OptionsCsv $OptionsCsv
    $cfgContent  = New-TapeOSRuntimeConfig -Edition $Edition -Profiles $Profiles

    try {
        if ($esp) {
            foreach ($sub in @("\EFI\BOOT\grub.cfg", "\boot\grub\grub.cfg")) {
                $target = $esp.Letter + $sub
                $parent = Split-Path -Parent $target
                if (Test-Path -LiteralPath $parent) {
                    [System.IO.File]::WriteAllText($target, $grubContent, (New-Object System.Text.UTF8Encoding($false)))
                    Write-Verbose "Escrito grub.cfg en $target"
                }
            }
        } else {
            Write-Warning "No se localizo la particion ESP (TAPEOS_EFI) en el disco $DiskNumber"
        }

        if ($sys) {
            $cfgTarget = $sys.Letter + "\tapeos\tapeos.cfg"
            $cfgParent = Split-Path -Parent $cfgTarget
            if (Test-Path -LiteralPath $cfgParent) {
                [System.IO.File]::WriteAllText($cfgTarget, $cfgContent, (New-Object System.Text.UTF8Encoding($false)))
                Write-Verbose "Escrito tapeos.cfg en $cfgTarget"
            } elseif (Test-Path -LiteralPath ($sys.Letter + "\")) {
                $cfgTarget = $sys.Letter + "\tapeos.cfg"
                [System.IO.File]::WriteAllText($cfgTarget, $cfgContent, (New-Object System.Text.UTF8Encoding($false)))
                Write-Verbose "Escrito tapeos.cfg en $cfgTarget"
            } else {
                Write-Warning "No se encontro la carpeta tapeos/ en la particion TAPEOS"
            }
        } else {
            Write-Warning "No se localizo la particion TAPEOS en el disco $DiskNumber"
        }
    } finally {
        Dismount-TapeOSTargetPartitions -DiskNumber $DiskNumber -Assigned $assigned
    }

    return [PSCustomObject]@{
        Edition  = $Edition
        Options  = $OptionsCsv
        Profiles = ($Profiles -join " ")
        EspWritten = [bool]$esp
        SysWritten = [bool]$sys
    }
}
function Get-TapeOSRemoteImage {
    [CmdletBinding()]
    param(
        [ValidateSet("free", "igpu", "dgpu")][string]$Edition,
        [string]$BaseUrl = "",
        [string]$DestDir = "C:\TapeOS\images",
        [scriptblock]$ProgressCallback = $null
    )

    if (-not $BaseUrl) {
        foreach ($c in @((Join-Path $PSScriptRoot "..\assets\tapeos-config.json"), "C:\TapeOS\tapeos-config.json", "G:\TapeOS\tapeos-config.json")) {
            if (Test-Path -LiteralPath $c) {
                try {
                    $cfg = Get-Content -LiteralPath $c -Raw | ConvertFrom-Json
                    if ($cfg.imagesBaseUrl) { $BaseUrl = $cfg.imagesBaseUrl.TrimEnd('/') + '/'; break }
                } catch { }
            }
        }
    }
    if (-not $BaseUrl) { throw "No hay URL de imagenes configurada (imagesBaseUrl). Coloca la imagen en dist/ o configura tapeos-config.json" }

    $catPath = Join-Path $PSScriptRoot "..\assets\images.json"
    $entry = $null
    if (Test-Path -LiteralPath $catPath) {
        $cat = Get-Content -LiteralPath $catPath -Raw | ConvertFrom-Json
        $entry = $cat.images | Where-Object { $_.edition -eq $Edition } | Select-Object -First 1
    }
    if (-not $entry -or -not $entry.file -or $entry.file -match 'YYYYMMDD') {
        throw "No hay imagen '$Edition' publicada en el catalogo. Genera y publica la imagen antes de descargarla."
    }

    New-Item -ItemType Directory -Path $DestDir -Force | Out-Null
    $dest = Join-Path $DestDir $entry.file
    if ((Test-Path -LiteralPath $dest) -and $entry.sha256) {
        $hash = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash.ToLower()
        if ($hash -eq $entry.sha256.ToLower()) { return $dest }
        Remove-Item -LiteralPath $dest -Force
    }
    if (-not (Test-Path -LiteralPath $dest)) {
        $url = $BaseUrl + $entry.file
        Write-Host "[TapeOS] Descargando $url ..."
        $curl = Get-Command curl.exe -ErrorAction SilentlyContinue
        if (-not $curl) { throw "Se necesita curl.exe (incluido en Windows 10/11) para descargar la imagen" }
        & curl.exe -sS -L -C - -o $dest $url
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $dest)) { throw "Descarga fallida (curl exit $LASTEXITCODE)" }
    }
    if ($entry.sha256) {
        $hash = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash.ToLower()
        if ($hash -ne $entry.sha256.ToLower()) {
            Remove-Item -LiteralPath $dest -Force
            throw "SHA256 de $($entry.file) no coincide: $hash"
        }
    } else {
        Write-Warning "La entrada del catalogo no publica sha256; no se pudo verificar la descarga"
    }
    return $dest
}

Export-ModuleMember -Function Find-TapeOSLocalImage, Get-TapeOSEditionImagePattern,
    Mount-TapeOSTargetPartitions, Dismount-TapeOSTargetPartitions, Write-TapeOSBootConfig,
    Get-TapeOSRemoteImage


