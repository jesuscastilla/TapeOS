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

function Read-TapeOSJsonFile {
    param([Parameter(Mandatory = $true)][string]$Path)
    $raw = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8).TrimStart([char]0xFEFF)
    return ($raw | ConvertFrom-Json)
}

function Get-TapeOSModuleBaseDir {
    if ($PSScriptRoot) { return $PSScriptRoot }
    if ($MyInvocation.MyCommand.Path) { return (Split-Path -Parent $MyInvocation.MyCommand.Path) }
    return ([System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\'))
}

function Get-TapeOSEditionImagePattern {
    [CmdletBinding()]
    param(
        [ValidateSet("free", "full", "igpu", "dgpu")]
        [string]$Edition
    )
    if ($Edition -in @("igpu", "dgpu")) { $Edition = "full" }
    return "TapeOS-$Edition-*.img"
}

function Find-TapeOSLocalImage {
    [CmdletBinding()]
    param(
        [ValidateSet("free", "full", "igpu", "dgpu")]
        [string]$Edition,
        [string]$RepoRoot = ""
    )
    if ($Edition -in @("igpu", "dgpu")) { $Edition = "full" }

    $baseDir = Get-TapeOSModuleBaseDir
    $appBase = [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\')
    $candidates = New-Object System.Collections.Generic.List[string]

    if ($RepoRoot) {
        $candidates.Add((Join-Path $RepoRoot "dist"))
        $candidates.Add($RepoRoot)
    }
    try {
        $relRepo = [System.IO.Path]::GetFullPath((Join-Path $baseDir "..\..\.."))
        $candidates.Add((Join-Path $relRepo "dist"))
    } catch { }
    if ($appBase) {
        $candidates.Add((Join-Path $appBase "dist"))
        $candidates.Add($appBase)
    }
    $candidates.Add("C:\TapeOS\images")
    $candidates.Add("C:\TapeOS\dist")

    $searchDirs = New-Object System.Collections.Generic.List[string]
    foreach ($d in $candidates) {
        if ($d -and (Test-Path -LiteralPath $d) -and (-not $searchDirs.Contains($d))) {
            $searchDirs.Add($d)
        }
    }

    $pattern = Get-TapeOSEditionImagePattern -Edition $Edition
    foreach ($dir in $searchDirs) {
        $hit = Get-ChildItem -Path (Join-Path $dir $pattern) -File -ErrorAction SilentlyContinue |
               Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }
    return $null
}

function Update-TapeOSDiskCache {
    param([int]$DiskNumber)
    try { Update-HostStorageCache -ErrorAction SilentlyContinue | Out-Null } catch { }
    $dpRescan = Join-Path $env:TEMP ("tapeos-rescan-" + $DiskNumber + ".txt")
    try {
        Set-Content -Path $dpRescan -Value "rescan" -Encoding ASCII
        $null = & diskpart.exe /s $dpRescan 2>&1
    } catch { } finally {
        Remove-Item -LiteralPath $dpRescan -Force -ErrorAction SilentlyContinue
    }
    for ($i = 0; $i -lt 8; $i++) {
        $parts = @(Get-Partition -DiskNumber $DiskNumber -ErrorAction SilentlyContinue | Where-Object { $_.PartitionNumber -gt 0 })
        if ($parts.Count -ge 2) { break }
        Start-Sleep -Seconds 1
    }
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
            $isEsp = ($p.Type -eq 'System') -or ($label -eq 'TAPEOS_EFI')
            if ($isEsp -or $label -eq 'TAPEOS' -or $label -eq 'TAPEOS_SYS') {
                $assigned += [PSCustomObject]@{ PartitionNumber = $p.PartitionNumber; Letter = "$($p.DriveLetter):"; IsEsp = $isEsp; AssignedByUs = $false }
            }
            continue
        }
        $label = (Get-Volume -Partition $p -ErrorAction SilentlyContinue).FileSystemLabel
        $isEsp = ($p.Type -eq 'System') -or ($label -eq 'TAPEOS_EFI')
        $isSys = ($label -eq 'TAPEOS' -or $label -eq 'TAPEOS_SYS')
        if (-not ($isEsp -or $isSys)) { continue }
        if ($freeLetters.Count -eq 0) {
            Write-Warning "No quedan letras libres para montar las particiones del disco $DiskNumber"
            continue
        }
        $letter = $freeLetters[0]
        $freeLetters.RemoveAt(0)
        try {
            Set-Partition -DiskNumber $DiskNumber -PartitionNumber $p.PartitionNumber -NewDriveLetter ($letter.TrimEnd(':')) -ErrorAction Stop | Out-Null
            $assigned += [PSCustomObject]@{ PartitionNumber = $p.PartitionNumber; Letter = $letter; IsEsp = $isEsp; AssignedByUs = $true }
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
        if (-not $a.AssignedByUs) { continue }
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
        [ValidateSet("free", "full", "igpu", "dgpu")][string]$Edition = "full",
        [string]$OptionsCsv = "",
        [string[]]$Profiles = @(),
        [string[]]$BlockedModules = @()
    )
    if ($Edition -in @("igpu", "dgpu")) { $Edition = "full" }

    Update-TapeOSDiskCache -DiskNumber $DiskNumber
    $assigned = @(Mount-TapeOSTargetPartitions -DiskNumber $DiskNumber)
    if (-not $assigned) {
        throw "No se pudieron montar las particiones del disco $DiskNumber (ESP TAPEOS_EFI / TAPEOS). Conecta de nuevo el pendrive y reintenta."
    }

    $esp = $assigned | Where-Object { $_.IsEsp } | Select-Object -First 1
    $sys = $assigned | Where-Object { -not $_.IsEsp } | Select-Object -First 1

    $grubContent = New-TapeOSGrubConfig -Edition $Edition -OptionsCsv $OptionsCsv -BlockedModules $BlockedModules
    $cfgContent  = New-TapeOSRuntimeConfig -Edition $Edition -Profiles $Profiles -BlockedModules $BlockedModules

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
        [ValidateSet("free", "full", "igpu", "dgpu")][string]$Edition,
        [string]$BaseUrl = "",
        [string]$DestDir = "C:\TapeOS\images",
        [scriptblock]$ProgressCallback = $null
    )
    if ($Edition -in @("igpu", "dgpu")) { $Edition = "full" }

    $baseDir = Get-TapeOSModuleBaseDir
    $appBase = [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\')

    if (-not $BaseUrl) {
        $cfgCandidates = New-Object System.Collections.Generic.List[string]
        try { $cfgCandidates.Add([System.IO.Path]::GetFullPath((Join-Path $baseDir "..\..\..\tapeos-config.json"))) } catch { }
        try { $cfgCandidates.Add([System.IO.Path]::GetFullPath((Join-Path $baseDir "..\..\tapeos-config.json"))) } catch { }
        if ($appBase) { $cfgCandidates.Add((Join-Path $appBase "tapeos-config.json")) }
        if ($Global:TapeOSEmbeddedAssetsDir) { $cfgCandidates.Add((Join-Path $Global:TapeOSEmbeddedAssetsDir "tapeos-config.json")) }
        $cfgCandidates.Add("C:\TapeOS\tapeos-config.json")

        foreach ($c in $cfgCandidates) {
            if ($c -and (Test-Path -LiteralPath $c)) {
                try {
                    $cfg = Read-TapeOSJsonFile -Path $c
                    if ($cfg.imagesBaseUrl) { $BaseUrl = $cfg.imagesBaseUrl.TrimEnd('/') + '/'; break }
                } catch { }
            }
        }
    }
    if (-not $BaseUrl) {
        throw "No hay imagen local TapeOS-$Edition-*.img en dist/ ni URL remota configurada (imagesBaseUrl en tapeos-config.json). Genera la imagen con tools/make_tapeos_image.sh --edition $Edition, selecciona un archivo .img local o configura tapeos-config.json."
    }

    $catCandidates = New-Object System.Collections.Generic.List[string]
    try { $catCandidates.Add([System.IO.Path]::GetFullPath((Join-Path $baseDir "..\..\assets\images.json"))) } catch { }
    try { $catCandidates.Add([System.IO.Path]::GetFullPath((Join-Path $baseDir "..\assets\images.json"))) } catch { }
    if ($appBase) {
        $catCandidates.Add((Join-Path $appBase "installer\assets\images.json"))
        $catCandidates.Add((Join-Path $appBase "assets\images.json"))
    }
    if ($Global:TapeOSEmbeddedAssetsDir) { $catCandidates.Add((Join-Path $Global:TapeOSEmbeddedAssetsDir "images.json")) }

    $entry = $null
    foreach ($catPath in $catCandidates) {
        if ($catPath -and (Test-Path -LiteralPath $catPath)) {
            try {
                $cat = Read-TapeOSJsonFile -Path $catPath
                $entry = $cat.images | Where-Object { $_.edition -eq $Edition } | Select-Object -First 1
                if ($entry) { break }
            } catch { }
        }
    }
    if (-not $entry -or -not $entry.file -or $entry.file -match 'YYYYMMDD') {
        throw "No hay imagen '$Edition' publicada en installer/assets/images.json. Genera y publica la imagen antes de descargarla."
    }

    New-Item -ItemType Directory -Path $DestDir -Force | Out-Null
    $dest = Join-Path $DestDir $entry.file
    $url = $BaseUrl + $entry.file
    $expectedSha = if ($entry.sha256) { [string]$entry.sha256 } else { "" }

    if (Get-Command Start-TapeOSDownload -ErrorAction SilentlyContinue) {
        try {
            return (Start-TapeOSDownload -Url $url -DestinationFile $dest -ExpectedSha256 $expectedSha -ProgressCallback $ProgressCallback)
        } catch {
            Write-Verbose "Start-TapeOSDownload fallo ($_); intentando reserva con curl.exe ..."
        }
    }

    if ((Test-Path -LiteralPath $dest) -and $expectedSha) {
        $hash = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash.ToLower()
        if ($hash -eq $expectedSha.ToLower()) { return $dest }
        Remove-Item -LiteralPath $dest -Force -ErrorAction SilentlyContinue
    }
    if (-not (Test-Path -LiteralPath $dest)) {
        Write-Host "[TapeOS] Descargando $url ..."
        $curl = Get-Command curl.exe -ErrorAction SilentlyContinue
        if (-not $curl) { throw "No se pudo descargar la imagen desde $url (y curl.exe no esta disponible)" }
        & curl.exe -f -sS -L -C - -o $dest $url
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $dest)) { throw "Descarga fallida (curl exit $LASTEXITCODE)" }
    }
    if ($expectedSha) {
        $hash = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash.ToLower()
        if ($hash -ne $expectedSha.ToLower()) {
            Remove-Item -LiteralPath $dest -Force -ErrorAction SilentlyContinue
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


