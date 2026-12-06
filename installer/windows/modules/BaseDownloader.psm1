#Requires -Version 5.1
<#
.SYNOPSIS
    Catalogo y Descargador Automatico Multi-Servidor de Bases Oficiales para TapeOS v2
.DESCRIPTION
    Consulta en vivo y descarga de forma automatica y verificada (SHA-256 / SHA-1 / MD5,
    con reanudacion HTTP Range) las imagenes base limpias desde los cuatro servidores:
      1. Google Oficial (dl.google.com: moonstone R6, ruby, lapis, mica, quartz)
      2. cros.tech (cros.tech/googlebook/: indice oficial de recoveries GoogleBook OS)
      3. FydeOS / openFyde (fydeos.io / download.fydeos.io / GitHub: iris, apu, slim, hd, openfyde)
      4. Android-x86 / Bliss OS FOSS (SourceForge / OSDN: android-x86 9.0-r2, cm-x86 14.1-r5, Bliss OS 16 FOSS)
#>

$Script:BaseProviders = @(
    [PSCustomObject]@{ Id = "auto";       DisplayName = "Automatico (mejor servidor segun edicion y hardware)" },
    [PSCustomObject]@{ Id = "google";     DisplayName = "Google Oficial (dl.google.com - GoogleBook OS)" },
    [PSCustomObject]@{ Id = "crostech";   DisplayName = "cros.tech (Indice de recoveries GoogleBook OS)" },
    [PSCustomObject]@{ Id = "fydeos";     DisplayName = "FydeOS / openFyde (fydeos.io / GitHub)" },
    [PSCustomObject]@{ Id = "androidx86"; DisplayName = "Android-x86 / Bliss OS FOSS (android-x86 / SourceForge)" }
)

$Script:DefaultRecoveries = @(
    [PSCustomObject]@{ Id = "moonstone"; Codename = "moonstone"; Provider = "google"; PayloadKind = "google-super"; Label = "MOONSTONE (R6 - Acer Googlebook 14 / Sobremesa / dGPU)"; BuildId = "16708002"; Url = "https://dl.google.com/device/recovery/moonstone-user/16708002/recovery.zip"; CrosTechUrl = "https://cros.tech/googlebook/moonstone/"; Md5 = "b478bb5f4c3ca8512e747897e40f69e3"; Sha256 = ""; Sha1 = "" },
    [PSCustomObject]@{ Id = "ruby";      Codename = "ruby";      Provider = "google"; PayloadKind = "google-super"; Label = "RUBY (R5 - Lenovo Googlebook 15)";                       BuildId = "16693588"; Url = "https://dl.google.com/device/recovery/ruby-user/16693588/recovery.zip";      CrosTechUrl = "https://cros.tech/googlebook/ruby/";      Md5 = "3ffdac37db9c80bc90a1384c0afdd73e"; Sha256 = ""; Sha1 = "" },
    [PSCustomObject]@{ Id = "lapis";     Codename = "lapis";     Provider = "google"; PayloadKind = "google-super"; Label = "LAPIS (R5 - ASUS Googlebook 14)";                        BuildId = "16693588"; Url = "https://dl.google.com/device/recovery/lapis-user/16693588/recovery.zip";     CrosTechUrl = "https://cros.tech/googlebook/lapis/";     Md5 = "a77018d77aae45b56e780f9580860966"; Sha256 = ""; Sha1 = "" },
    [PSCustomObject]@{ Id = "mica";      Codename = "mica";      Provider = "google"; PayloadKind = "google-super"; Label = "MICA (R5 - Dell XPS Googlebook)";                        BuildId = "16693588"; Url = "https://dl.google.com/device/recovery/mica-user/16693588/recovery.zip";      CrosTechUrl = "https://cros.tech/googlebook/mica/";      Md5 = "47a9db285a6604653424f90af3943295"; Sha256 = ""; Sha1 = "" },
    [PSCustomObject]@{ Id = "quartz";    Codename = "quartz";    Provider = "google"; PayloadKind = "google-super"; Label = "QUARTZ (R5 - HP Googlebook 14)";                         BuildId = "16693588"; Url = "https://dl.google.com/device/recovery/quartz-user/16693588/recovery.zip";    CrosTechUrl = "https://cros.tech/googlebook/quartz/";    Md5 = "b611bc540e60288a199ae01e2ed17949"; Sha256 = ""; Sha1 = "" }
)

$Script:FydeBases = @(
    [PSCustomObject]@{ Id = "fydeos-iris"; Slug = "intel-iris"; Provider = "fydeos"; PayloadKind = "gpt-rootfs"; CpuFamily = "Intel"; Label = "FydeOS for PC - Intel Iris / Core Gen8+"; PageUrl = "https://fydeos.io/download/pc/intel-iris/"; FileName = "FydeOS_for_PC_iris_v23.1-io.bin.zip"; Url = "https://download.fydeos.io/v23.1/FydeOS_for_PC_iris_v23.1-io.bin.zip"; Sha256 = "7a21825977b6d2987790078b36d81cde98d061432f6ebeceb41ea77dc1ddf5c6" },
    [PSCustomObject]@{ Id = "fydeos-apu";  Slug = "apu";        Provider = "fydeos"; PayloadKind = "gpt-rootfs"; CpuFamily = "AMD";   Label = "FydeOS for PC - AMD Ryzen / Radeon APU";  PageUrl = "https://fydeos.io/download/pc/apu/";        FileName = "FydeOS_for_PC_apu_v23.1-io.bin.zip";  Url = "https://download.fydeos.io/v23.1/FydeOS_for_PC_apu_v23.1-io.bin.zip";  Sha256 = "bcd4866c7e5f0e2ee7b3f680b6ea7be15b6b89bb3461a8985e76c02e554cf608" },
    [PSCustomObject]@{ Id = "fydeos-slim"; Slug = "intel-slim"; Provider = "fydeos"; PayloadKind = "gpt-rootfs"; CpuFamily = "Intel"; Label = "FydeOS for PC Slim - Intel Gen6..Gen10";  PageUrl = "https://fydeos.io/download/pc/intel-slim/"; FileName = "FydeOS_for_PC_slim_v23.1-io.bin.zip"; Url = "https://download.fydeos.io/v23.1/FydeOS_for_PC_slim_v23.1-io.bin.zip"; Sha256 = "5f1db7d670a2808e4c40574d0f710e7c9e68bf366bcd1f111c14f13eddf9db45" },
    [PSCustomObject]@{ Id = "fydeos-hd";   Slug = "intel-hd";   Provider = "fydeos"; PayloadKind = "gpt-rootfs"; CpuFamily = "Intel"; Label = "FydeOS for PC Legacy - Intel HD Gen3..7"; PageUrl = "https://fydeos.io/download/pc/intel-hd/";   FileName = "FydeOS_for_PC_v19.0-io-stable.img.xz"; Url = "https://download.fydeos.io/v19.0/FydeOS_for_PC_v19.0-io-stable.img.xz"; Sha256 = "e73fc85766df73df4cb4e7246a8f8539589dd3f6b40e3ee98fe3c79bad64790d" },
    [PSCustomObject]@{ Id = "openfyde";    Slug = "openfyde";   Provider = "fydeos"; PayloadKind = "gpt-rootfs"; CpuFamily = "Any";   Label = "openFyde x86_64 FOSS (Sin propietarios)"; PageUrl = ""; ApiUrl = "https://api.github.com/repos/openFyde/overlay-amd64-openfyde/releases/latest"; FileName = "amd64-openfyde-r132.bin.xz"; Url = "https://github.com/openFyde/overlay-amd64-openfyde/releases/download/r132/amd64-openfyde-r132.bin.xz"; Sha256 = "" }
)

$Script:FreeBases = @(
    [PSCustomObject]@{ Id = "androidx86-9.0-r2"; Provider = "androidx86"; PayloadKind = "iso-aosp"; Label = "Android-x86 9.0-r2 Oficial (android-x86.org / SF)"; RequiresSSE42 = $false; FileName = "android-x86_64-9.0-r2.iso"; Md5 = "e9ba997cede7bf3514d2ba3e624ff767"; Sha256 = ""; Url = "https://sourceforge.net/projects/android-x86/files/Release%209.0/android-x86_64-9.0-r2.iso/download"; MirrorUrl = "https://osdn.net/dl/android-x86/android-x86_64-9.0-r2.iso" },
    [PSCustomObject]@{ Id = "blissos-16-foss";   Provider = "androidx86"; PayloadKind = "iso-aosp"; Label = "Bliss OS 16 FOSS (Android 13 AOSP Desktop)";       RequiresSSE42 = $true;  FileName = "Bliss-v16.9.7-x86_64-OFFICIAL-foss-20241011.iso"; Md5 = ""; Sha256 = ""; Url = "https://sourceforge.net/projects/blissos-x86/files/Official/BlissOS16/FOSS/Generic/Bliss-v16.9.7-x86_64-OFFICIAL-foss-20241011.iso/download"; MirrorUrl = "" },
    [PSCustomObject]@{ Id = "androidx86-8.1-r6"; Provider = "androidx86"; PayloadKind = "iso-aosp"; Label = "Android-x86 8.1-r6 Oficial (64-bit Ligera)";       RequiresSSE42 = $false; FileName = "android-x86_64-8.1-r6.iso"; Md5 = ""; Sha256 = ""; Url = "https://sourceforge.net/projects/android-x86/files/Release%208.1/android-x86_64-8.1-r6.iso/download"; MirrorUrl = "" }
)

function Invoke-TapeOSHttpGetText {
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [int]$TimeoutMs = 15000
    )
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
    $req = [System.Net.HttpWebRequest]::Create($Url)
    $req.UserAgent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) TapeOS-Installer/2.0"
    $req.Timeout = $TimeoutMs
    $req.ReadWriteTimeout = $TimeoutMs
    $req.AllowAutoRedirect = $true
    $resp = $req.GetResponse()
    try {
        $sr = New-Object System.IO.StreamReader($resp.GetResponseStream(), [System.Text.Encoding]::UTF8)
        $txt = $sr.ReadToEnd().TrimStart([char]0xFEFF)
        $sr.Close()
        return $txt
    } finally {
        $resp.Close()
    }
}

function Get-TapeOSBaseProviders {
    param(
        [ValidateSet("auto", "free", "full", "igpu", "dgpu")]
        [string]$Edition = "auto"
    )
    if ($Edition -in @("igpu", "dgpu")) { $Edition = "full" }
    switch ($Edition) {
        "free" {
            return @(
                [PSCustomObject]@{ Id = "auto";       DisplayName = "Automatico (mejor base libre segun tu CPU)" },
                [PSCustomObject]@{ Id = "androidx86"; DisplayName = "Android-x86 / Bliss OS FOSS (SourceForge / OSDN)" },
                [PSCustomObject]@{ Id = "fydeos";     DisplayName = "openFyde x86_64 FOSS (GitHub Releases)" }
            )
        }
        "full" {
            return @(
                [PSCustomObject]@{ Id = "auto";     DisplayName = "Automatico (Google Oficial - recomendado)" },
                [PSCustomObject]@{ Id = "google";   DisplayName = "Google Oficial (dl.google.com - GoogleBook OS)" },
                [PSCustomObject]@{ Id = "crostech"; DisplayName = "cros.tech (Recoveries oficiales GoogleBook OS)" },
                [PSCustomObject]@{ Id = "fydeos";   DisplayName = "FydeOS for PC (fydeos.io)" }
            )
        }
        default {
            return $Script:BaseProviders
        }
    }
}

function Get-TapeOSCrosTechGooglebooks {
    # Descubre en vivo todos los modelos platform == 'googlebook' indexados en cros.tech
    # (sin ConvertFrom-Json sobre search.json completo para evitar limites de JavaScriptSerializer en PS 5.1)
    $items = @()
    $seen = @{}
    try {
        $raw = Invoke-TapeOSHttpGetText -Url "https://cros.tech/search.json" -TimeoutMs 10000
        $objMatches = [regex]::Matches($raw, '\{[^{}]*"platform"\s*:\s*"googlebook"[^{}]*\}')
        foreach ($om in $objMatches) {
            $chunk = $om.Value
            $km = [regex]::Match($chunk, '"key"\s*:\s*"([^"]+)"')
            if (-not $km.Success) { continue }
            $k = $km.Groups[1].Value.ToLower()
            if ($seen.ContainsKey($k)) { continue }
            $seen[$k] = $true
            $bm = [regex]::Match($chunk, '"brandNames"\s*:\s*\[\s*"([^"]+)"')
            $brand = if ($bm.Success) { $bm.Groups[1].Value } else { "Googlebook ($k)" }
            $known = $Script:DefaultRecoveries | Where-Object { $_.Codename -eq $k } | Select-Object -First 1
            $lbl = if ($known) { $known.Label } else { "$($k.ToUpper()) ($brand - cros.tech)" }
            $items += [PSCustomObject]@{
                Id          = $k
                Codename    = $k
                Provider    = "crostech"
                PayloadKind = "google-super"
                Label       = $lbl
                CrosTechUrl = "https://cros.tech/googlebook/$k/"
            }
        }
    } catch { }

    foreach ($def in $Script:DefaultRecoveries) {
        if (-not $seen.ContainsKey($def.Codename)) {
            $items += [PSCustomObject]@{
                Id          = $def.Codename
                Codename    = $def.Codename
                Provider    = "crostech"
                PayloadKind = "google-super"
                Label       = $def.Label
                CrosTechUrl = $def.CrosTechUrl
            }
        }
    }
    return $items
}

function Get-TapeOSProviderTargets {
    param(
        [ValidateSet("auto", "google", "crostech", "fydeos", "androidx86")]
        [string]$Provider = "auto",
        [ValidateSet("auto", "free", "full", "igpu", "dgpu")]
        [string]$Edition = "auto"
    )
    if ($Edition -in @("igpu", "dgpu")) { $Edition = "full" }
    $autoItem = @([PSCustomObject]@{ Id = "auto"; Label = "Automatica (segun CPU, GPU y fabricante)" })
    switch ($Provider) {
        "google"     { return ($autoItem + $Script:DefaultRecoveries) }
        "crostech"   { return ($autoItem + @(Get-TapeOSCrosTechGooglebooks)) }
        "fydeos" {
            if ($Edition -eq "free") {
                return ($autoItem + @($Script:FydeBases | Where-Object { $_.Id -eq "openfyde" }))
            } elseif ($Edition -eq "full") {
                return ($autoItem + @($Script:FydeBases | Where-Object { $_.Id -ne "openfyde" }))
            }
            return ($autoItem + $Script:FydeBases)
        }
        "androidx86" { return ($autoItem + $Script:FreeBases) }
        default      { return $autoItem }
    }
}

function Get-TapeOSRecoveries {
    return $Script:DefaultRecoveries
}

function Get-TapeOSRecoveryInfo {
    param([string]$Codename = "moonstone")
    $code = $Codename.ToLower()
    $rec = $Script:DefaultRecoveries | Where-Object { $_.Codename -eq $code } | Select-Object -First 1
    if (-not $rec) { $rec = $Script:DefaultRecoveries[0] }

    try {
        $rawJson = Invoke-TapeOSHttpGetText -Url "https://dl.google.com/dl/edgedl/device/recovery/production_recovery.json" -TimeoutMs 15000
        $json = $rawJson | ConvertFrom-Json
        $live = $json | Where-Object { $_.device -eq $rec.Codename } | Select-Object -First 1
        if ($live -and $live.url) {
            $bid = ($live.buildidentifier -split '_')[0]
            return [PSCustomObject]@{
                Id          = $rec.Codename
                Codename    = $rec.Codename
                Provider    = "google"
                PayloadKind = "google-super"
                Label       = $rec.Label
                BuildId     = $bid
                Url         = [string]$live.url
                Md5         = [string]$live.md5
                Sha1        = ""
                Sha256      = ""
                FileName    = "tapeos-google-$($rec.Codename)-$bid.zip"
            }
        }
    } catch {
        # Reserva automatica en vivo a traves de cros.tech/googlebook/<codename>/
        try { return (Get-TapeOSCrosTechInfo -TargetId $rec.Codename) } catch { }
    }

    return [PSCustomObject]@{
        Id          = $rec.Codename
        Codename    = $rec.Codename
        Provider    = "google"
        PayloadKind = "google-super"
        Label       = $rec.Label
        BuildId     = $rec.BuildId
        Url         = $rec.Url
        Md5         = $rec.Md5
        Sha1        = ""
        Sha256      = ""
        FileName    = "tapeos-google-$($rec.Codename)-$($rec.BuildId).zip"
    }
}

function Get-TapeOSCrosTechInfo {
    param([string]$TargetId = "moonstone")
    $code = $TargetId.ToLower()
    $known = $Script:DefaultRecoveries | Where-Object { $_.Codename -eq $code } | Select-Object -First 1
    $pageUrl = "https://cros.tech/googlebook/$code/"

    # 1) Consultar cros.tech/googlebook/<codename>/ en vivo (recoveries oficiales de GoogleBook OS)
    try {
        $html = Invoke-TapeOSHttpGetText -Url $pageUrl -TimeoutMs 15000
        $uMatches = [regex]::Matches($html, 'https://dl\.google\.com/device/recovery/[^\s"''<>]+/recovery\.zip')
        if ($uMatches.Count -gt 0) {
            $resolvedUrl = $uMatches[$uMatches.Count - 1].Value
            $bid = ""
            if ($resolvedUrl -match '/(\d+)/recovery\.zip$') { $bid = $Matches[1] }
            $md5 = ""
            $mMatches = [regex]::Matches($html, '\b([0-9a-fA-F]{32})\b')
            if ($mMatches.Count -gt 0) { $md5 = $mMatches[$mMatches.Count - 1].Groups[1].Value.ToLower() }
            $lbl = if ($known) { $known.Label } else { "$($code.ToUpper()) (GoogleBook OS - cros.tech)" }
            return [PSCustomObject]@{
                Id          = $code
                Codename    = $code
                Provider    = "crostech"
                PayloadKind = "google-super"
                Label       = $lbl
                BuildId     = $bid
                Url         = $resolvedUrl
                Md5         = $md5
                Sha1        = ""
                Sha256      = ""
                FileName    = "tapeos-googlebook-$code-$bid.zip"
            }
        }
    } catch { }

    # 2) Reserva en el feed production_recovery.json o metadatos verificados de GoogleBook OS
    if ($known) {
        return [PSCustomObject]@{
            Id          = $known.Codename
            Codename    = $known.Codename
            Provider    = "crostech"
            PayloadKind = "google-super"
            Label       = $known.Label
            BuildId     = $known.BuildId
            Url         = $known.Url
            Md5         = $known.Md5
            Sha1        = ""
            Sha256      = ""
            FileName    = "tapeos-googlebook-$($known.Codename)-$($known.BuildId).zip"
        }
    }

    throw "No se encontro el recovery de GoogleBook OS '$code' en cros.tech ($pageUrl)."
}

function Get-TapeOSFydeInfo {
    param([string]$TargetId = "fydeos-iris")
    $tid = $TargetId.ToLower()
    $entry = $Script:FydeBases | Where-Object { $_.Id -eq $tid -or $_.Slug -eq $tid } | Select-Object -First 1
    if (-not $entry) { $entry = $Script:FydeBases[0] }

    $url = $entry.Url
    $sha256 = $entry.Sha256
    $fname = $entry.FileName

    if ($entry.Id -eq "openfyde" -and $entry.ApiUrl) {
        try {
            $relJson = Invoke-TapeOSHttpGetText -Url $entry.ApiUrl -TimeoutMs 15000 | ConvertFrom-Json
            $asset = $relJson.assets | Where-Object { $_.name -match '\.(bin\.xz|img\.xz|bin\.zip)$' } | Select-Object -First 1
            if ($asset -and $asset.browser_download_url) {
                $url = [string]$asset.browser_download_url
                $fname = [string]$asset.name
                if ($asset.digest -and ([string]$asset.digest) -match '^sha256:([0-9a-fA-F]{64})$') {
                    $sha256 = $Matches[1].ToLower()
                }
            }
        } catch { }
    } elseif ($entry.PageUrl) {
        try {
            $html = Invoke-TapeOSHttpGetText -Url $entry.PageUrl -TimeoutMs 15000
            $uMatch = [regex]::Match($html, 'https://download\.fydeos\.io/[^\s"''<>]+\.(?:bin\.zip|img\.xz|bin\.xz)')
            $sMatch = [regex]::Match($html, '\b([0-9a-fA-F]{64})\b')
            if ($uMatch.Success) {
                $url = $uMatch.Value
                $fname = [System.IO.Path]::GetFileName(([uri]$url).AbsolutePath)
                if ($sMatch.Success) { $sha256 = $sMatch.Groups[1].Value.ToLower() } else { $sha256 = "" }
            }
        } catch { }
    }

    return [PSCustomObject]@{
        Id          = $entry.Id
        Codename    = $entry.Slug
        Provider    = "fydeos"
        PayloadKind = "gpt-rootfs"
        Label       = $entry.Label
        Url         = $url
        Md5         = ""
        Sha1        = ""
        Sha256      = $sha256
        FileName    = $fname
    }
}

function Get-TapeOSAndroidX86Info {
    param([string]$TargetId = "androidx86-9.0-r2")
    $tid = $TargetId.ToLower()
    if ($tid -eq "free-legacy" -or $tid -eq "android-x86-legacy-foss") { $tid = "androidx86-9.0-r2" }
    if ($tid -eq "cm-x86-14.1-r5") { $tid = "androidx86-8.1-r6" }
    if ($tid -eq "free-modern") { $tid = "blissos-16-foss" }

    $entry = $Script:FreeBases | Where-Object { $_.Id -eq $tid } | Select-Object -First 1
    if (-not $entry) { $entry = $Script:FreeBases[0] }

    $url = $entry.Url
    $md5 = $entry.Md5
    $fname = $entry.FileName

    if ($entry.Id -eq "androidx86-9.0-r2") {
        try {
            $sf = Invoke-TapeOSHttpGetText -Url "https://sourceforge.net/projects/android-x86/best_release.json" -TimeoutMs 12000 | ConvertFrom-Json
            if ($sf.release -and $sf.release.url -and ($sf.release.filename -match 'x86_64.*\.iso$')) {
                $url = [string]$sf.release.url
                $fname = [System.IO.Path]::GetFileName([string]$sf.release.filename)
                if ($sf.release.md5sum) { $md5 = [string]$sf.release.md5sum }
            }
        } catch { }
    }

    return [PSCustomObject]@{
        Id          = $entry.Id
        Codename    = $entry.Id
        Provider    = "androidx86"
        PayloadKind = "iso-aosp"
        Label       = $entry.Label
        Url         = $url
        MirrorUrl   = $entry.MirrorUrl
        Md5         = $md5
        Sha1        = ""
        Sha256      = $entry.Sha256
        FileName    = $fname
    }
}

function Get-TapeOSFreeBaseInfo {
    param([bool]$HasSSE42 = $true)
    if ($HasSSE42) { return (Get-TapeOSAndroidX86Info -TargetId "blissos-16-foss") }
    return (Get-TapeOSAndroidX86Info -TargetId "androidx86-9.0-r2")
}

function Resolve-TapeOSUpstreamBase {
    [CmdletBinding()]
    param(
        [ValidateSet("auto", "google", "crostech", "fydeos", "androidx86")]
        [string]$Provider = "auto",
        [string]$Target = "auto",
        [ValidateSet("free", "full", "igpu", "dgpu")]
        [string]$Edition = "full",
        [object]$Hardware = $null
    )
    if ($Edition -in @("igpu", "dgpu")) { $Edition = "full" }

    $cpuVendor = if ($Hardware -and $Hardware.CPU) { [string]$Hardware.CPU.Manufacturer } else { "Intel" }
    $cpuName   = if ($Hardware -and $Hardware.CPU) { [string]$Hardware.CPU.Name } else { "" }
    $hasAvx2   = if ($Hardware -and $Hardware.CPU) { [bool]$Hardware.CPU.HasAVX2 } else { $true }
    $hasSse42  = if ($Hardware -and $Hardware.CPU) { [bool]$Hardware.CPU.HasSSE42 } else { $true }
    $recCode   = if ($Hardware -and $Hardware.Recommendations -and $Hardware.Recommendations.RecoveryCodename) { [string]$Hardware.Recommendations.RecoveryCodename } else { "moonstone" }

    $effProvider = $Provider
    if ($effProvider -eq "auto") {
        if ($Edition -eq "free") { $effProvider = "androidx86" }
        else { $effProvider = "google" }
    }

    # Prevenir combinaciones incompatibles entre edicion del Framework e imagen base
    if ($Edition -eq "free" -and $effProvider -in @("google", "crostech")) {
        throw "Las imagenes de GoogleBook OS ($effProvider) requieren TapeOS Completa (con servicios de Google). Para TapeOS Free usa Android-x86 / Bliss OS o openFyde."
    }
    if ($Edition -eq "full" -and $effProvider -eq "androidx86") {
        throw "Las imagenes ISO de Android-x86 / Bliss OS requieren TapeOS Free (-Edition free). Para TapeOS Completa usa Google Oficial, cros.tech o FydeOS."
    }

    $effTarget = if ($Target) { $Target.Trim() } else { "auto" }
    switch ($effProvider) {
        "google" {
            if ($effTarget -eq "auto" -or -not $effTarget) {
                $effTarget = if ($recCode) { $recCode } else { "moonstone" }
            }
            return (Get-TapeOSRecoveryInfo -Codename $effTarget)
        }
        "crostech" {
            if ($effTarget -eq "auto" -or -not $effTarget) {
                $effTarget = if ($recCode) { $recCode } else { "moonstone" }
            }
            return (Get-TapeOSCrosTechInfo -TargetId $effTarget)
        }
        "fydeos" {
            if ($effTarget -eq "auto" -or -not $effTarget) {
                if ($Edition -eq "free") { $effTarget = "openfyde" }
                elseif ($cpuVendor -eq "AMD") { $effTarget = "fydeos-apu" }
                elseif (-not $hasAvx2) { $effTarget = "fydeos-hd" }
                else { $effTarget = "fydeos-iris" }
            }
            return (Get-TapeOSFydeInfo -TargetId $effTarget)
        }
        "androidx86" {
            if ($effTarget -eq "auto" -or -not $effTarget) {
                $effTarget = if ($hasSse42) { "blissos-16-foss" } else { "androidx86-9.0-r2" }
            }
            return (Get-TapeOSAndroidX86Info -TargetId $effTarget)
        }
    }
    throw "Proveedor de imagen base desconocido: $effProvider"
}

function Start-TapeOSDownload {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [Parameter(Mandatory = $true)][string]$DestinationFile,
        [string]$ExpectedMd5 = "",
        [string]$ExpectedSha1 = "",
        [string]$ExpectedSha256 = "",
        [string]$FallbackUrl = "",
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
        } elseif ($ExpectedSha1) {
            $existingHash = (Get-FileHash -LiteralPath $DestinationFile -Algorithm SHA1).Hash.ToLower()
            if ($existingHash -eq $ExpectedSha1.ToLower()) {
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

    function New-TapeOSBinaryWebRequest {
        param([string]$TargetUrl, [long]$RangeStart)
        $r = [System.Net.HttpWebRequest]::Create($TargetUrl)
        # SourceForge devuelve una pagina HTML con User-Agent de navegador; Wget fuerza redireccion 302 al binario real
        $r.UserAgent = if ($TargetUrl -match 'sourceforge\.net/') { "Wget/1.21.4" } else { "Mozilla/5.0 (Windows NT 10.0; Win64; x64) TapeOS/2.0" }
        $r.AllowAutoRedirect = $true
        $r.Timeout = 30000
        $r.ReadWriteTimeout = 60000
        if ($RangeStart -gt 0) { $r.AddRange([long]$RangeStart) }
        return $r
    }

    $activeUrl = $Url
    $req = New-TapeOSBinaryWebRequest -TargetUrl $activeUrl -RangeStart $startOffset
    $resp = $null
    try {
        $resp = $req.GetResponse()
    } catch {
        # 416 = el parcial ya estaba completo; en otro caso se reinicia desde 0 (o con FallbackUrl)
        $partialOk = $false
        $firstStatus = 0
        try {
            $httpResp = $_.Exception.Response
            if (-not $httpResp -and $_.Exception.InnerException) { $httpResp = $_.Exception.InnerException.Response }
            if ($httpResp) {
                $firstStatus = [int]$httpResp.StatusCode
                if ($firstStatus -eq 416) { $partialOk = $true }
            }
        } catch { }

        if (-not $partialOk) {
            Remove-Item -LiteralPath $DestinationFile -Force -ErrorAction SilentlyContinue
            $startOffset = 0L
            $urlsToTry = @($Url)
            if ($FallbackUrl -and $FallbackUrl -ne $Url) {
                if ($firstStatus -eq 404 -or $firstStatus -ge 500 -or $firstStatus -eq 0) {
                    $urlsToTry = @($FallbackUrl, $Url)
                } else {
                    $urlsToTry = @($Url, $FallbackUrl)
                }
            }
            $lastErr = $_
            foreach ($candUrl in $urlsToTry) {
                try {
                    $activeUrl = $candUrl
                    $req2 = New-TapeOSBinaryWebRequest -TargetUrl $candUrl -RangeStart 0L
                    $resp = $req2.GetResponse()
                    break
                } catch {
                    $lastErr = $_
                }
            }
            if (-not $resp) {
                $codeStr = ""
                try {
                    $hr = $lastErr.Exception.Response
                    if (-not $hr -and $lastErr.Exception.InnerException) { $hr = $lastErr.Exception.InnerException.Response }
                    if ($hr) { $codeStr = " (HTTP $([int]$hr.StatusCode))" }
                } catch { }
                throw "No se pudo descargar el recurso remoto${codeStr}: $activeUrl`nDetalle: $($lastErr.Exception.Message)"
            }
        }
    }

    if ($resp) {
        $ct = ""
        try { $ct = [string]$resp.ContentType } catch { }
        if ($ct -match '^text/html' -and $DestinationFile -match '\.(zip|xz|gz|iso|img|bin)$') {
            $finalUri = try { [string]$resp.ResponseUri } catch { $activeUrl }
            $resp.Close()
            Remove-Item -LiteralPath $DestinationFile -Force -ErrorAction SilentlyContinue
            throw "El servidor devolvio una pagina HTML en lugar de un archivo binario para: $activeUrl (destino final: $finalUri)"
        }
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

    # Verificacion de integridad: SHA-256 -> SHA-1 -> MD5
    if ($ExpectedSha256) {
        $hash = (Get-FileHash -LiteralPath $DestinationFile -Algorithm SHA256).Hash.ToLower()
        if ($hash -ne $ExpectedSha256.ToLower()) {
            Remove-Item -LiteralPath $DestinationFile -Force -ErrorAction SilentlyContinue
            throw "Verificacion SHA256 fallida ($hash != $ExpectedSha256)."
        }
    } elseif ($ExpectedSha1) {
        $hash = (Get-FileHash -LiteralPath $DestinationFile -Algorithm SHA1).Hash.ToLower()
        if ($hash -ne $ExpectedSha1.ToLower()) {
            Remove-Item -LiteralPath $DestinationFile -Force -ErrorAction SilentlyContinue
            throw "Verificacion SHA1 fallida ($hash != $ExpectedSha1)."
        }
    } elseif ($ExpectedMd5) {
        $hash = (Get-FileHash -LiteralPath $DestinationFile -Algorithm MD5).Hash.ToLower()
        if ($hash -ne $ExpectedMd5.ToLower()) {
            Remove-Item -LiteralPath $DestinationFile -Force -ErrorAction SilentlyContinue
            throw "Verificacion MD5 fallida ($hash != $ExpectedMd5)."
        }
    } else {
        Write-Verbose "Descarga completada sin hash publicado por el servidor remoto."
    }
    return $DestinationFile
}

Export-ModuleMember -Function Invoke-TapeOSHttpGetText, Get-TapeOSBaseProviders, Get-TapeOSProviderTargets,
    Resolve-TapeOSUpstreamBase, Get-TapeOSRecoveries, Get-TapeOSCrosTechInfo, Get-TapeOSFydeInfo,
    Get-TapeOSAndroidX86Info, Get-TapeOSRecoveryInfo, Get-TapeOSFreeBaseInfo, Start-TapeOSDownload
