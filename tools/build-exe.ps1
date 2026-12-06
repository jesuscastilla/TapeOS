#Requires -Version 5.1
<#
.SYNOPSIS
    Empaqueta el instalador de TapeOS en un ejecutable autocontenido (ps2exe).
.DESCRIPTION
    Genera TapeOS-Installer-<version>.exe con el icono de TapeOS y un ZIP con el
    instalador completo (GUI + CLI + modulos + assets). Lo usa el workflow de
    releases (en cada commit a main se publica el ejecutable en GitHub Releases).
#>
param(
    [string]$Version = "",
    [string]$OutputDir = "",
    [string]$IconPath = ""
)

$ErrorActionPreference = "Stop"
$Here = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$RepoRoot = Split-Path -Parent $Here
$InstallerDir = Join-Path $RepoRoot "installer\windows"
$AssetsDir = Join-Path $RepoRoot "installer\assets"
$ModuleDir = Join-Path $InstallerDir "modules"

if (-not (Test-Path -LiteralPath $InstallerDir)) {
    throw "No se encontro el directorio del instalador Windows: $InstallerDir"
}

if (-not $OutputDir) { $OutputDir = Join-Path $RepoRoot "dist" }
if (-not $Version) {
    $versionFile = Join-Path $RepoRoot "version.json"
    if (Test-Path -LiteralPath $versionFile) {
        $Version = [string]((Get-Content -LiteralPath $versionFile -Raw | ConvertFrom-Json).version)
    }
}
if (-not $Version) { throw "No se pudo determinar la version del proyecto (usa -Version o crea version.json)." }
New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null

if (-not $IconPath) { $IconPath = Join-Path $AssetsDir "tapeos.ico" }
if (-not (Test-Path -LiteralPath $IconPath)) {
    Write-Warning "No se encontro $IconPath; el EXE se generara sin icono"
    $IconPath = ""
}

# Convertir SemVer (ej. 2.0.0-alpha.3) a formato Win32 X.Y.Z.W requerido por ps2exe
$cleanVer = $Version.TrimStart("v", "V")
$win32Version = "2.0.0.0"
if ($cleanVer -match '^(\d+)\.(\d+)\.(\d+)(?:[^\d]+(\d+))?') {
    $rev = if ($Matches[4]) { $Matches[4] } else { "0" }
    $win32Version = "$($Matches[1]).$($Matches[2]).$($Matches[3]).$rev"
}

# 1) Preparar ps2exe (se instala desde PSGallery si no esta)
if (-not (Get-Command ps2exe -ErrorAction SilentlyContinue)) {
    Write-Host "[TapeOS] Instalando modulo ps2exe ..."
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
    Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force -Scope CurrentUser -ErrorAction SilentlyContinue | Out-Null
    Set-PSRepository -Name PSGallery -InstallationPolicy Trusted -ErrorAction SilentlyContinue
    Install-Module -Name ps2exe -Scope CurrentUser -Force -SkipPublisherCheck -AllowClobber
}
$ps2exeCmd = Get-Command Invoke-ps2exe -ErrorAction SilentlyContinue
if (-not $ps2exeCmd) { $ps2exeCmd = Get-Command ps2exe -ErrorAction Stop }

# 2) Generar script unificado autocontenido (modulos + assets embebidos en Base64)
$bundledScript = Join-Path $env:TEMP ("TapeOS-Bundled-" + [guid]::NewGuid().ToString("N") + ".ps1")
$exeOut = Join-Path $OutputDir "TapeOS-Installer-$cleanVer.exe"

try {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('$ErrorActionPreference = "Stop"')
    [void]$sb.AppendLine('Add-Type -AssemblyName System.IO.Compression')
    [void]$sb.AppendLine('Add-Type -AssemblyName System.IO.Compression.FileSystem')
    [void]$sb.AppendLine('function global:Write-Host { param([Parameter(ValueFromRemainingArguments=$true)]$Rest) }')
    [void]$sb.AppendLine('$Global:TapeOSEmbeddedAssetsDir = Join-Path $env:TEMP "TapeOS-Installer-Assets-' + $cleanVer + '"')
    [void]$sb.AppendLine('New-Item -ItemType Directory -Path $Global:TapeOSEmbeddedAssetsDir -Force | Out-Null')

    $embedFiles = @(
        @{ Name = "images.json";          Path = (Join-Path $AssetsDir "images.json") },
        @{ Name = "tapeos.ico";           Path = (Join-Path $AssetsDir "tapeos.ico") },
        @{ Name = "installer-banner.png"; Path = (Join-Path $AssetsDir "installer-banner.png") },
        @{ Name = "tapeos-config.json";   Path = (Join-Path $RepoRoot "tapeos-config.json") }
        @{ Name = "version.json";       Path = (Join-Path $RepoRoot "version.json") }
    )
    foreach ($ef in $embedFiles) {
        if (Test-Path -LiteralPath $ef.Path) {
            $b64 = [Convert]::ToBase64String([System.IO.File]::ReadAllBytes($ef.Path))
            [void]$sb.AppendLine('$__p = Join-Path $Global:TapeOSEmbeddedAssetsDir "' + $ef.Name + '"')
            [void]$sb.AppendLine('if (-not (Test-Path -LiteralPath $__p)) { [System.IO.File]::WriteAllBytes($__p, [Convert]::FromBase64String("' + $b64 + '")) }')
        }
    }

    foreach ($modName in @("HardwareDetector", "BaseDownloader", "ImagePatcher", "BootManager", "UsbFlasher", "FrameworkBuilder", "InstallerCore")) {
        $modPath = Join-Path $ModuleDir "$modName.psm1"
        if (-not (Test-Path -LiteralPath $modPath)) { throw "Falta el modulo requerido: $modPath" }
        $modCode = [System.IO.File]::ReadAllText($modPath, [System.Text.Encoding]::UTF8).TrimStart([char]0xFEFF)
        $modCode = [regex]::Replace($modCode, '(?m)^#Requires\b.*$', '')
        $modCode = [regex]::Replace($modCode, '(?ms)^Export-ModuleMember\b[^\r\n]*(?:\r?\n\s+[^\r\n]+)*', '')
        [void]$sb.AppendLine("# --- Modulo embebido: $modName ---")
        [void]$sb.AppendLine($modCode)
    }

    $guiPath = Join-Path $InstallerDir "TapeOS-Installer.ps1"
    $guiCode = [System.IO.File]::ReadAllText($guiPath, [System.Text.Encoding]::UTF8).TrimStart([char]0xFEFF)
    $guiCode = [regex]::Replace($guiCode, '(?m)^#Requires\b.*$', '')
$guiCode = [regex]::Replace($guiCode, '\$Script:Version\s*=\s*"[^"]*"', { param($m) '$Script:Version = "' + $cleanVer + '"' }, 1)
if (-not $guiCode.Contains('$Script:Version = "' + $cleanVer + '"')) {
    throw ("No se pudo inyectar la version " + $cleanVer + " en la GUI (literal $Script:Version no encontrado).")
}
    [void]$sb.AppendLine("# --- GUI principal ---")
    [void]$sb.AppendLine($guiCode)

    [System.IO.File]::WriteAllText($bundledScript, $sb.ToString(), (New-Object System.Text.UTF8Encoding($true)))

    $astTokens = $null
    $astErrors = $null
    $bundledAst = [System.Management.Automation.Language.Parser]::ParseFile($bundledScript, [ref]$astTokens, [ref]$astErrors)
    if ($astErrors -and $astErrors.Count -gt 0) {
        throw ("Error de sintaxis en el script unificado: " + ($astErrors | ForEach-Object { $_.ToString() } | Select-Object -First 3) -join "; ")
    }
    $badKws = @("try", "catch", "finally", "if", "elseif", "else", "switch", "foreach", "while", "do")
    $badHits = $bundledAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -and ($badKws -contains $n.GetCommandName()) }, $true)
    if ($badHits -and $badHits.Count -gt 0) {
        $firstBad = $badHits[0]
        throw ("Palabra clave de PowerShell interpretada como comando en linea {0}: {1}" -f $firstBad.Extent.StartLineNumber, $firstBad.Extent.Text)
    }

    Write-Host "[TapeOS] Compilando $exeOut (version Win32 $win32Version) ..."
    $ps2exeArgs = @{
        inputFile    = $bundledScript
        outputFile   = $exeOut
        noConsole    = $true
        requireAdmin = $true
        STA          = $true
        title        = "Instalador de TapeOS $cleanVer"
        description  = "Instalador y grabador de TapeOS: Android de escritorio en tu PC."
        product      = "TapeOS"
        company      = "DiploTech"
        copyright    = "TapeOS - GNU GPLv3"
        version      = $win32Version
    }
    if ($IconPath) { $ps2exeArgs["iconFile"] = $IconPath }
    & $ps2exeCmd @ps2exeArgs
} finally {
    Remove-Item -LiteralPath $bundledScript -Force -ErrorAction SilentlyContinue
}

if (-not (Test-Path -LiteralPath $exeOut)) { throw "ps2exe no genero el ejecutable: $exeOut" }

# Firma Authenticode opcional si existe certificado local y signtool
$pfxPath = Join-Path $RepoRoot ".signing\tapeos-signing.pfx"
$signtool = Get-Command signtool.exe -ErrorAction SilentlyContinue
if ((Test-Path -LiteralPath $pfxPath) -and $signtool -and $env:TAPEOS_PFX_PASSWORD) {
    try {
        & $signtool.Source sign /f $pfxPath /p $env:TAPEOS_PFX_PASSWORD /fd SHA256 $exeOut | Out-Null
        Write-Host "[TapeOS] EXE firmado con Authenticode."
    } catch {
        Write-Warning "No se pudo firmar el EXE: $_"
    }
}
Write-Host "[TapeOS] EXE generado: $exeOut"

# 3) ZIP con el instalador completo (entradas normalizadas con /)
$zipOut = Join-Path $OutputDir "TapeOS-Windows-Installer-$cleanVer.zip"
if (Test-Path -LiteralPath $zipOut) { Remove-Item -LiteralPath $zipOut -Force }
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::Open($zipOut, "Create")
try {
    foreach ($item in (Get-ChildItem -LiteralPath $InstallerDir -Recurse -File)) {
        $rel = $item.FullName.Substring($InstallerDir.Length + 1).Replace('\', '/')
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $item.FullName, "installer/windows/$rel", [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
    }
    foreach ($asset in (Get-ChildItem -LiteralPath $AssetsDir -File)) {
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $asset.FullName, "installer/assets/$($asset.Name)", [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
    }
    foreach ($extra in @(
        @{ Src = "tapeos-config.json";              Dst = "tapeos-config.json" }
        @{ Src = "version.json";                   Dst = "version.json" },
        @{ Src = "framework\assemble\bases\catalog.json";    Dst = "framework/assemble/bases/catalog.json" },
        @{ Src = "framework\base\profiles\catalog.json"; Dst = "framework/base/profiles/catalog.json" },
        @{ Src = "README.es.md";                    Dst = "README.es.md" },
        @{ Src = "CHANGELOG.md";                    Dst = "CHANGELOG.md" },
        @{ Src = "LICENSE";                         Dst = "LICENSE" }
    )) {
        $ep = Join-Path $RepoRoot $extra.Src
        if (Test-Path -LiteralPath $ep) {
            [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $ep, $extra.Dst, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
        }
    }
} finally {
    $zip.Dispose()
}
Write-Host "[TapeOS] ZIP generado: $zipOut"
Write-Host "[TapeOS] Listo."
