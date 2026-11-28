#Requires -Version 5.1
<#
.SYNOPSIS
    Catalogo y Descargador de Bases y Recoveries Oficiales para TapeOS v2
.DESCRIPTION
    Gestiona los cinco recoveries oficiales (moonstone R6 [predeterminado], ruby, lapis,
    mica, quartz) y las bases libres sin servicios de Google para TapeOS Free.
#>

$Script:DefaultRecoveries = @(
    [PSCustomObject]@{ Codename = "moonstone"; Label = "MOONSTONE (R6 - Recomendado Sobremesa / dGPU)"; BuildId = "16708002"; Url = "https://dl.google.com/device/recovery/moonstone-user/16708002/recovery.zip"; Md5 = "b478bb5f4c3ca8512e747897e40f69e3" },
    [PSCustomObject]@{ Codename = "ruby";      Label = "RUBY (R5 - Portatiles Lenovo)";                 BuildId = "16693588"; Url = "https://dl.google.com/device/recovery/ruby-user/16693588/recovery.zip";      Md5 = "3ffdac37db9c80bc90a1384c0afdd73e" },
    [PSCustomObject]@{ Codename = "lapis";     Label = "LAPIS (R5 - Portatiles ASUS)";                  BuildId = "16693588"; Url = "https://dl.google.com/device/recovery/lapis-user/16693588/recovery.zip";     Md5 = "a77018d77aae45b56e780f9580860966" },
    [PSCustomObject]@{ Codename = "mica";      Label = "MICA (R5 - Portatiles Dell)";                   BuildId = "16693588"; Url = "https://dl.google.com/device/recovery/mica-user/16693588/recovery.zip";      Md5 = "47a9db285a6604653424f90af3943295" },
    [PSCustomObject]@{ Codename = "quartz";    Label = "QUARTZ (R5 - Portatiles HP)";                   BuildId = "16693588"; Url = "https://dl.google.com/device/recovery/quartz-user/16693588/recovery.zip";    Md5 = "b611bc540e60288a199ae01e2ed17949" }
)

$Script:FreeBases = @(
    [PSCustomObject]@{ Id = "free-modern"; Label = "TapeOS Free (AOSP 13/14 Moderno - Recomendado)"; RequiresSSE42 = $true;  FileName = "Bliss-v16.9.7-x86_64-OFFICIAL-foss-20241011.iso"; Url = "https://sourceforge.net/projects/blissos-x86/files/Official/BlissOS16/FOSS/Generic/Bliss-v16.9.7-x86_64-OFFICIAL-foss-20241011.iso/download" },
    [PSCustomObject]@{ Id = "free-legacy"; Label = "TapeOS Free (Reserva CPUs clasicos pre-SSE4.2)"; RequiresSSE42 = $false; FileName = "android-x86_64-9.0-r2.iso";                       Url = "https://sourceforge.net/projects/android-x86/files/Release%209.0/android-x86_64-9.0-r2.iso/download" }
)

function Get-TapeOSRecoveries {
    return $Script:DefaultRecoveries
}

function Get-TapeOSRecoveryInfo {
    param([string]$Codename = "moonstone")
    $code = $Codename.ToLower()
    $rec = $Script:DefaultRecoveries | Where-Object { $_.Codename -eq $code } | Select-Object -First 1
    if (-not $rec) { $rec = $Script:DefaultRecoveries[0] }

    # Intentar refrescar URL/MD5 desde el feed oficial en vivo (timeout 15s, UTF-8)
    try {
        try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
        $feedUrl = "https://dl.google.com/dl/edgedl/device/recovery/production_recovery.json"
        $req = [System.Net.HttpWebRequest]::Create($feedUrl)
        $req.UserAgent = "Mozilla/5.0"
        $req.Timeout = 15000
        $req.ReadWriteTimeout = 15000
        $resp = $req.GetResponse()
        try {
            $sr = New-Object System.IO.StreamReader($resp.GetResponseStream(), [System.Text.Encoding]::UTF8)
            $rawJson = $sr.ReadToEnd().TrimStart([char]0xFEFF)
            $sr.Close()
        } finally {
            $resp.Close()
        }
        $json = $rawJson | ConvertFrom-Json
        $live = $json | Where-Object { $_.device -eq $rec.Codename } | Select-Object -First 1
        if ($live -and $live.url) {
            return [PSCustomObject]@{
                Codename = $rec.Codename
                Label    = $rec.Label
                BuildId  = ($live.buildidentifier -split '_')[0]
                Url      = $live.url
                Md5      = $live.md5
                FileName = "tapeos-recovery-$($rec.Codename)-$(($live.buildidentifier -split '_')[0]).zip"
            }
        }
    } catch { }

    return [PSCustomObject]@{
        Codename = $rec.Codename
        Label    = $rec.Label
        BuildId  = $rec.BuildId
        Url      = $rec.Url
        Md5      = $rec.Md5
        FileName = "tapeos-recovery-$($rec.Codename)-$($rec.BuildId).zip"
    }
}

function Get-TapeOSFreeBaseInfo {
    param([bool]$HasSSE42 = $true)
    if ($HasSSE42) { return $Script:FreeBases[0] }
    return $Script:FreeBases[1]
}

function Start-TapeOSDownload {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [Parameter(Mandatory = $true)][string]$DestinationFile,
        [string]$ExpectedMd5 = "",
        [string]$ExpectedSha256 = "",
        [scriptblock]$ProgressCallback = $null
    )

    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    } catch { }
    $dir = Split-Path -Parent $DestinationFile
    if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }

    # Reutilizar descarga previa si ya coincide el hash esperado
    if (Test-Path -LiteralPath $DestinationFile) {
        if ($ExpectedSha256) {
            $existingHash = (Get-FileHash -LiteralPath $DestinationFile -Algorithm SHA256).Hash.ToLower()
            if ($existingHash -eq $ExpectedSha256.ToLower()) {
                $existingLen = (New-Object System.IO.FileInfo($DestinationFile)).Length
                if ($ProgressCallback) { & $ProgressCallback 100 $existingLen $existingLen }
                return $DestinationFile
            }
        } elseif ($ExpectedMd5) {
            $existingHash = (Get-FileHash -LiteralPath $DestinationFile -Algorithm MD5).Hash.ToLower()
            if ($existingHash -eq $ExpectedMd5.ToLower()) {
                $existingLen = (New-Object System.IO.FileInfo($DestinationFile)).Length
                if ($ProgressCallback) { & $ProgressCallback 100 $existingLen $existingLen }
                return $DestinationFile
            }
        }
    }

    # Descarga con reanudacion (HTTP Range) si existe un parcial valido
    $startOffset = 0L
    if (Test-Path -LiteralPath $DestinationFile) {
        $startOffset = (New-Object System.IO.FileInfo($DestinationFile)).Length
    }

    $req = [System.Net.HttpWebRequest]::Create($Url)
    $req.UserAgent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
    $req.AllowAutoRedirect = $true
    if ($startOffset -gt 0) { $req.AddRange([long]$startOffset) }

    $resp = $null
    try {
        $resp = $req.GetResponse()
    } catch {
        # 416 = el parcial ya estaba completo; en otro caso se reinicia la descarga
        $partialOk = $false
        try {
            $httpResp = $_.Exception.Response
            if (-not $httpResp -and $_.Exception.InnerException) { $httpResp = $_.Exception.InnerException.Response }
            if ($httpResp -and [int]$httpResp.StatusCode -eq 416) { $partialOk = $true }
        } catch { }
        if (-not $partialOk) {
            Remove-Item -LiteralPath $DestinationFile -Force -ErrorAction SilentlyContinue
            $startOffset = 0L
            $req = [System.Net.HttpWebRequest]::Create($Url)
            $req.UserAgent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
            $req.AllowAutoRedirect = $true
            $resp = $req.GetResponse()
        }
    }

    if ($resp) {
        $isPartial = $false
        try {
            if ($resp -is [System.Net.HttpWebResponse] -and $resp.StatusCode -eq [System.Net.HttpStatusCode]::PartialContent) {
                $isPartial = $true
            }
        } catch { }
        if (-not $isPartial) { $startOffset = 0L }

        $total = 0L
        try {
            if ($resp.ContentLength -gt 0) { $total = [long]$resp.ContentLength + $startOffset }
        } catch { }
        $inStream = $resp.GetResponseStream()
        $outStream = if ($startOffset -gt 0 -and $isPartial) {
            New-Object System.IO.FileStream($DestinationFile, [System.IO.FileMode]::Append, [System.IO.FileAccess]::Write)
        } else {
            [System.IO.File]::Create($DestinationFile)
        }
        try {
            $buf = New-Object byte[] (1MB)
            $received = $startOffset
            $sw = [System.Diagnostics.Stopwatch]::StartNew()
            $lastTick = 0.0
            while (($read = $inStream.Read($buf, 0, $buf.Length)) -gt 0) {
                $outStream.Write($buf, 0, $read)
                $received += $read
                if ($ProgressCallback -and (($sw.Elapsed.TotalSeconds - $lastTick) -ge 0.4 -or ($total -gt 0 -and $received -ge $total))) {
                    $lastTick = $sw.Elapsed.TotalSeconds
                    $pct = if ($total -gt 0) { [math]::Round(($received * 100.0) / $total, 1) } else { 50 }
                    & $ProgressCallback $pct $received $total
                }
            }
        } finally {
            $outStream.Close()
            $inStream.Close()
            $resp.Close()
        }
    }

    # Verificacion de integridad ampliamente compatible: SHA-256 (preferido) con
    # MD5 de reserva; ambos algoritmos vienen en .NET y funcionan en cualquier PC.
    if ($ExpectedSha256) {
        $hash = (Get-FileHash -LiteralPath $DestinationFile -Algorithm SHA256).Hash.ToLower()
        if ($hash -ne $ExpectedSha256.ToLower()) {
            Remove-Item -LiteralPath $DestinationFile -Force -ErrorAction SilentlyContinue
            throw "Verificacion SHA256 fallida ($hash != $ExpectedSha256)."
        }
    } elseif ($ExpectedMd5) {
        $hash = (Get-FileHash -LiteralPath $DestinationFile -Algorithm MD5).Hash.ToLower()
        if ($hash -ne $ExpectedMd5.ToLower()) {
            Remove-Item -LiteralPath $DestinationFile -Force -ErrorAction SilentlyContinue
            throw "Verificacion MD5 fallida ($hash != $ExpectedMd5)."
        }
    } else {
        Write-Warning "Descarga sin hash de verificacion (el catalogo no publica MD5 ni SHA256)"
    }
    return $DestinationFile
}

Export-ModuleMember -Function Get-TapeOSRecoveries, Get-TapeOSRecoveryInfo, Get-TapeOSFreeBaseInfo, Start-TapeOSDownload
