#Requires -Version 5.1
# TapeOS-Installer.ps1 - Interfaz grafica del instalador / grabador de TapeOS.
# Windows Forms, PowerShell 5.1, sin WSL, solo espanol, sin emojis.
$ErrorActionPreference = "Stop"

$Here = if ($PSScriptRoot) {
    $PSScriptRoot
} elseif ($MyInvocation.MyCommand.Path) {
    Split-Path -Parent $MyInvocation.MyCommand.Path
} else {
    [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\')
}
$HereParent = Split-Path -Parent $Here
$Assets = if ($HereParent) { Join-Path $HereParent "assets" } else { Join-Path $Here "assets" }
if ((-not (Test-Path -LiteralPath $Assets)) -and $Global:TapeOSEmbeddedAssetsDir -and (Test-Path -LiteralPath $Global:TapeOSEmbeddedAssetsDir)) {
    $Assets = $Global:TapeOSEmbeddedAssetsDir
}
function Find-TapeOSProjectRoot {
    param([string]$StartDir)
    $cur = $StartDir
    for ($d = 0; $d -le 4 -and $cur; $d++) {
        if ((Test-Path -LiteralPath (Join-Path $cur "framework\base\profiles\catalog.json")) -or
            (Test-Path -LiteralPath (Join-Path $cur "tapeos-config.json"))) {
            return $cur
        }
        $parent = Split-Path -Parent $cur
        if (-not $parent -or $parent -eq $cur) { break }
        $cur = $parent
    }
    return $StartDir
}

$RepoRoot = Find-TapeOSProjectRoot -StartDir $Here
$ModuleDir = Join-Path $Here "modules"
$Script:Version = "2.5.0-alpha.1"
$__versionCandidates = @((Join-Path $RepoRoot "version.json"))
if ($Global:TapeOSEmbeddedAssetsDir) { $__versionCandidates += (Join-Path $Global:TapeOSEmbeddedAssetsDir "version.json") }
foreach ($__versionFile in $__versionCandidates) {
    if (Test-Path -LiteralPath $__versionFile) {
        try {
            $__resolvedVersion = [string]((Get-Content -LiteralPath $__versionFile -Raw | ConvertFrom-Json).version)
            if ($__resolvedVersion) { $Script:Version = $__resolvedVersion; break }
        } catch { }
    }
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

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
try { [System.Windows.Forms.Application]::EnableVisualStyles() } catch { }

function Test-TapeOSAdmin {
    try {
        return ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { return $false }
}

if (-not (Test-TapeOSAdmin)) {
    [System.Windows.Forms.MessageBox]::Show(
        "TapeOS necesita permisos de administrador para grabar discos.`n`nEjecutalo de nuevo con privilegios elevados (Run-Installer.cmd lo hace automaticamente).",
        "TapeOS - Permisos", "OK", "Warning") | Out-Null
    exit 1
}

$Script:Hw = $null
$Script:Edition = "auto"
$Script:Provider = "auto"
$Script:TargetId = "auto"
$Script:ImagePath = $null
$Script:CustomImagePath = ""
$Script:CustomBaseArchivePath = ""
$Script:TargetDrive = $null
$Script:DownloadOnly = $false
$Script:IsBusy = $false
$Script:Completed = $false
$Script:UiControls = New-Object System.Collections.Generic.List[object]

function Write-TapeOSLog {
    param([string]$Message)
    if ($null -eq $Script:LogBox) { return }
    $Script:LogBox.AppendText(("[{0}] {1}`r`n" -f (Get-Date -Format "HH:mm:ss"), $Message))
    $Script:LogBox.SelectionStart = $Script:LogBox.TextLength
    $Script:LogBox.ScrollToCaret()
}

function Set-TapeOSProgress {
    param([int]$Percent, [string]$Status)
    if ($Percent -lt 0) { $Percent = 0 }
    if ($Percent -gt 100) { $Percent = 100 }
    $Script:ProgressBar.Value = $Percent
    $Script:ProgressLabel.Text = ("{0}% - {1}" -f $Percent, $Status)
    if ($Script:StageBadgeLabel) {
        if ($Percent -lt 10) {
            $Script:StageBadgeLabel.Text = "Etapa 1 de 4: Verificando el Framework de TapeOS"
        } elseif ($Percent -lt 68) {
            $Script:StageBadgeLabel.Text = "Etapa 2 de 4: Descargando y extrayendo el sistema base oficial"
        } elseif ($Percent -lt 72) {
            $Script:StageBadgeLabel.Text = "Etapa 3 de 4: Preparando particiones de arranque UEFI + BIOS"
        } elseif ($Percent -lt 100) {
            $Script:StageBadgeLabel.Text = "Etapa 4 de 4: Inyectando kernel, perfiles de hardware y sistema"
        } else {
            $Script:StageBadgeLabel.Text = "Proceso finalizado correctamente"
        }
    }
    [System.Windows.Forms.Application]::DoEvents()
}

# ---------- Ventana principal ----------
$Form = New-Object System.Windows.Forms.Form
$Form.Text = "Asistente de Instalacion de TapeOS"
$Form.ClientSize = New-Object System.Drawing.Size(980, 710)
$Form.MinimumSize = New-Object System.Drawing.Size(920, 660)
$Form.StartPosition = "CenterScreen"
$Form.FormBorderStyle = "Sizable"
$Form.MaximizeBox = $true
$Form.BackColor = [System.Drawing.Color]::FromArgb(246, 248, 250)
$Form.Font = New-Object System.Drawing.Font("Segoe UI", 9.5)

$iconPath = Join-Path $Assets "tapeos.ico"
if (Test-Path -LiteralPath $iconPath) {
    try { $Form.Icon = New-Object System.Drawing.Icon($iconPath) } catch { }
}

$Banner = New-Object System.Windows.Forms.PictureBox
$Banner.Dock = "Top"
$Banner.Height = 100
$Banner.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::Zoom
$Banner.BackColor = [System.Drawing.Color]::FromArgb(11, 21, 25)
$bannerPath = Join-Path $Assets "installer-banner.png"
if (Test-Path -LiteralPath $bannerPath) {
    try { $Banner.Image = [System.Drawing.Image]::FromFile($bannerPath) } catch { }
}
$Form.Controls.Add($Banner)

$AnchorTopLeftRight = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right
$AnchorAll          = $AnchorTopLeftRight -bor [System.Windows.Forms.AnchorStyles]::Bottom
$AnchorBottomLeft   = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left
$AnchorBottomRight  = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Right
$AnchorTopRight     = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Right

$StepLabel = New-Object System.Windows.Forms.Label
$StepLabel.Location = New-Object System.Drawing.Point(24, 112)
$StepLabel.Size = New-Object System.Drawing.Size(932, 28)
$StepLabel.Anchor = $AnchorTopLeftRight
$StepLabel.Font = New-Object System.Drawing.Font("Segoe UI", 12.5, [System.Drawing.FontStyle]::Bold)
$StepLabel.ForeColor = [System.Drawing.Color]::FromArgb(12, 74, 54)
$Form.Controls.Add($StepLabel)

$StepSubLabel = New-Object System.Windows.Forms.Label
$StepSubLabel.Location = New-Object System.Drawing.Point(24, 140)
$StepSubLabel.Size = New-Object System.Drawing.Size(932, 22)
$StepSubLabel.Anchor = $AnchorTopLeftRight
$StepSubLabel.ForeColor = [System.Drawing.Color]::FromArgb(90, 100, 110)
$Form.Controls.Add($StepSubLabel)

# =========================================================================
# PASO 1 DE 3: TU EQUIPO Y EDICION DE TAPEOS
# =========================================================================
$P1 = New-Object System.Windows.Forms.Panel
$P1.Location = New-Object System.Drawing.Point(24, 168)
$P1.Size = New-Object System.Drawing.Size(932, 472)
$P1.Anchor = $AnchorAll
$Form.Controls.Add($P1)

$HwGroup = New-Object System.Windows.Forms.GroupBox
$HwGroup.Text = "Hardware detectado en este equipo"
$HwGroup.Location = New-Object System.Drawing.Point(0, 0)
$HwGroup.Size = New-Object System.Drawing.Size(932, 185)
$HwGroup.Anchor = $AnchorTopLeftRight
$HwGroup.BackColor = [System.Drawing.Color]::White
$P1.Controls.Add($HwGroup)

$HwSummaryLabel = New-Object System.Windows.Forms.Label
$HwSummaryLabel.Location = New-Object System.Drawing.Point(16, 26)
$HwSummaryLabel.Size = New-Object System.Drawing.Size(740, 118)
$HwSummaryLabel.Anchor = $AnchorTopLeftRight
$HwSummaryLabel.Font = New-Object System.Drawing.Font("Segoe UI", 9.5)
$HwSummaryLabel.Text = "Analizando procesador, tarjeta grafica, red y firmware ..."
$HwGroup.Controls.Add($HwSummaryLabel)

$DetectButton = New-Object System.Windows.Forms.Button
$DetectButton.Text = "Reanalizar PC"
$DetectButton.Location = New-Object System.Drawing.Point(776, 26)
$DetectButton.Size = New-Object System.Drawing.Size(140, 32)
$DetectButton.Anchor = $AnchorTopRight
$DetectButton.Add_Click({
    $Form.Cursor = "WaitCursor"
    try { Invoke-TapeOSDetection } catch { Write-TapeOSLog "ERROR deteccion: $_" } finally { $Form.Cursor = "Default" }
})
$HwGroup.Controls.Add($DetectButton)

$HwRecBadge = New-Object System.Windows.Forms.Label
$HwRecBadge.Location = New-Object System.Drawing.Point(16, 148)
$HwRecBadge.Size = New-Object System.Drawing.Size(900, 26)
$HwRecBadge.Anchor = $AnchorTopLeftRight
$HwRecBadge.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
$HwRecBadge.ForeColor = [System.Drawing.Color]::FromArgb(0, 102, 68)
$HwGroup.Controls.Add($HwRecBadge)

$ModeGroup = New-Object System.Windows.Forms.GroupBox
$ModeGroup.Text = "Seleccion de edicion y servidor oficial"
$ModeGroup.Location = New-Object System.Drawing.Point(0, 196)
$ModeGroup.Size = New-Object System.Drawing.Size(932, 272)
$ModeGroup.Anchor = $AnchorAll
$ModeGroup.BackColor = [System.Drawing.Color]::White
$P1.Controls.Add($ModeGroup)

$RadioModeAuto = New-Object System.Windows.Forms.RadioButton
$RadioModeAuto.Text = "Configuracion recomendada automatica (el instalador elige la mejor edicion y servidor para este PC)"
$RadioModeAuto.Location = New-Object System.Drawing.Point(16, 28)
$RadioModeAuto.Size = New-Object System.Drawing.Size(900, 26)
$RadioModeAuto.Anchor = $AnchorTopLeftRight
$RadioModeAuto.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
$RadioModeAuto.Checked = $true
$ModeGroup.Controls.Add($RadioModeAuto)

$AutoModeDesc = New-Object System.Windows.Forms.Label
$AutoModeDesc.Location = New-Object System.Drawing.Point(38, 54)
$AutoModeDesc.Size = New-Object System.Drawing.Size(876, 38)
$AutoModeDesc.Anchor = $AnchorTopLeftRight
$AutoModeDesc.ForeColor = [System.Drawing.Color]::FromArgb(80, 90, 100)
$AutoModeDesc.Text = "Descarga automaticamente la imagen limpia compatible y construye encima el Framework de TapeOS con todos tus perfiles de hardware."
$ModeGroup.Controls.Add($AutoModeDesc)

$RadioModeCustom = New-Object System.Windows.Forms.RadioButton
$RadioModeCustom.Text = "Configuracion personalizada (elegir manualmente la edicion de TapeOS o el servidor de descarga)"
$RadioModeCustom.Location = New-Object System.Drawing.Point(16, 98)
$RadioModeCustom.Size = New-Object System.Drawing.Size(900, 26)
$RadioModeCustom.Anchor = $AnchorTopLeftRight
$RadioModeCustom.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
$ModeGroup.Controls.Add($RadioModeCustom)

$CustomPanel = New-Object System.Windows.Forms.Panel
$CustomPanel.Location = New-Object System.Drawing.Point(34, 128)
$CustomPanel.Size = New-Object System.Drawing.Size(882, 132)
$CustomPanel.Anchor = $AnchorTopLeftRight
$CustomPanel.Enabled = $false
$ModeGroup.Controls.Add($CustomPanel)

$EdComboLabel = New-Object System.Windows.Forms.Label
$EdComboLabel.Text = "Edicion de TapeOS:"
$EdComboLabel.Location = New-Object System.Drawing.Point(0, 6)
$EdComboLabel.Size = New-Object System.Drawing.Size(185, 24)
$CustomPanel.Controls.Add($EdComboLabel)

$EditionCombo = New-Object System.Windows.Forms.ComboBox
$EditionCombo.Location = New-Object System.Drawing.Point(190, 2)
$EditionCombo.Size = New-Object System.Drawing.Size(686, 28)
$EditionCombo.Anchor = $AnchorTopLeftRight
$EditionCombo.DropDownStyle = "DropDownList"
$EditionCombo.DisplayMember = "Label"
$Script:EditionOptions = @(
    [PSCustomObject]@{ Id = "full"; Label = "TapeOS Completa (con servicios de Google y Play Store - GPU integrada o dedicada)" },
    [PSCustomObject]@{ Id = "free"; Label = "TapeOS Free (libre sin servicios de Google - GPU integrada o dedicada, sin requisito AVX2)" }
)
foreach ($eo in $Script:EditionOptions) { $EditionCombo.Items.Add($eo) | Out-Null }
$EditionCombo.SelectedIndex = 0
$CustomPanel.Controls.Add($EditionCombo)

$ProvComboLabel = New-Object System.Windows.Forms.Label
$ProvComboLabel.Text = "Servidor compatible:"
$ProvComboLabel.Location = New-Object System.Drawing.Point(0, 44)
$ProvComboLabel.Size = New-Object System.Drawing.Size(185, 24)
$CustomPanel.Controls.Add($ProvComboLabel)

$ProviderCombo = New-Object System.Windows.Forms.ComboBox
$ProviderCombo.Location = New-Object System.Drawing.Point(190, 40)
$ProviderCombo.Size = New-Object System.Drawing.Size(340, 28)
$ProviderCombo.DropDownStyle = "DropDownList"
$ProviderCombo.DisplayMember = "DisplayName"
$CustomPanel.Controls.Add($ProviderCombo)

$TargetCombo = New-Object System.Windows.Forms.ComboBox
$TargetCombo.Location = New-Object System.Drawing.Point(542, 40)
$TargetCombo.Size = New-Object System.Drawing.Size(334, 28)
$TargetCombo.Anchor = $AnchorTopLeftRight
$TargetCombo.DropDownStyle = "DropDownList"
$TargetCombo.DisplayMember = "Label"
$CustomPanel.Controls.Add($TargetCombo)

$EditionWarn = New-Object System.Windows.Forms.Label
$EditionWarn.Location = New-Object System.Drawing.Point(0, 78)
$EditionWarn.Size = New-Object System.Drawing.Size(876, 48)
$EditionWarn.Anchor = $AnchorTopLeftRight
$EditionWarn.ForeColor = [System.Drawing.Color]::FromArgb(165, 95, 0)
$CustomPanel.Controls.Add($EditionWarn)

# =========================================================================
# PASO 2 DE 3: DESTINO, ORIGEN Y CONFIRMACION
# =========================================================================
$P2 = New-Object System.Windows.Forms.Panel
$P2.Location = New-Object System.Drawing.Point(24, 168)
$P2.Size = New-Object System.Drawing.Size(932, 472)
$P2.Anchor = $AnchorAll
$P2.Visible = $false
$Form.Controls.Add($P2)

$DestGroup = New-Object System.Windows.Forms.GroupBox
$DestGroup.Text = "1. Destino de instalacion"
$DestGroup.Location = New-Object System.Drawing.Point(0, 0)
$DestGroup.Size = New-Object System.Drawing.Size(932, 152)
$DestGroup.Anchor = $AnchorTopLeftRight
$DestGroup.BackColor = [System.Drawing.Color]::White
$P2.Controls.Add($DestGroup)

$RadioDestUsb = New-Object System.Windows.Forms.RadioButton
$RadioDestUsb.Text = "Crear pendrive USB arrancable (UEFI x64 + BIOS MBR Legacy)"
$RadioDestUsb.Location = New-Object System.Drawing.Point(16, 26)
$RadioDestUsb.Size = New-Object System.Drawing.Size(600, 26)
$RadioDestUsb.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
$RadioDestUsb.Checked = $true
$DestGroup.Controls.Add($RadioDestUsb)

$UsbCombo = New-Object System.Windows.Forms.ComboBox
$UsbCombo.Location = New-Object System.Drawing.Point(38, 56)
$UsbCombo.Size = New-Object System.Drawing.Size(720, 28)
$UsbCombo.Anchor = $AnchorTopLeftRight
$UsbCombo.DropDownStyle = "DropDownList"
$UsbCombo.DisplayMember = "DisplayName"
$DestGroup.Controls.Add($UsbCombo)

$UsbRefresh = New-Object System.Windows.Forms.Button
$UsbRefresh.Text = "Actualizar USB"
$UsbRefresh.Location = New-Object System.Drawing.Point(770, 54)
$UsbRefresh.Size = New-Object System.Drawing.Size(146, 30)
$UsbRefresh.Anchor = $AnchorTopRight
$UsbRefresh.Add_Click({
    $Form.Cursor = "WaitCursor"
    try { Invoke-TapeOSUsbRefresh; Update-TapeOSSummaryCard } catch { Write-TapeOSLog "ERROR USB: $_" } finally { $Form.Cursor = "Default" }
})
$DestGroup.Controls.Add($UsbRefresh)

$RadioDestImg = New-Object System.Windows.Forms.RadioButton
$RadioDestImg.Text = "Generar archivo de imagen (.img) en disco sin grabar en pendrive USB"
$RadioDestImg.Location = New-Object System.Drawing.Point(16, 102)
$RadioDestImg.Size = New-Object System.Drawing.Size(890, 26)
$DestGroup.Controls.Add($RadioDestImg)

$SrcGroup = New-Object System.Windows.Forms.GroupBox
$SrcGroup.Text = "2. Origen del sistema base"
$SrcGroup.Location = New-Object System.Drawing.Point(0, 162)
$SrcGroup.Size = New-Object System.Drawing.Size(932, 138)
$SrcGroup.Anchor = $AnchorTopLeftRight
$SrcGroup.BackColor = [System.Drawing.Color]::White
$P2.Controls.Add($SrcGroup)

$RadioSrcOnline = New-Object System.Windows.Forms.RadioButton
$RadioSrcOnline.Text = "Descargar automaticamente del servidor oficial (reutiliza la cache local si ya existe)"
$RadioSrcOnline.Location = New-Object System.Drawing.Point(16, 26)
$RadioSrcOnline.Size = New-Object System.Drawing.Size(890, 26)
$RadioSrcOnline.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
$RadioSrcOnline.Checked = $true
$SrcGroup.Controls.Add($RadioSrcOnline)

$RadioSrcLocal = New-Object System.Windows.Forms.RadioButton
$RadioSrcLocal.Text = "Usar un archivo ya descargado en este PC (.zip, .xz, .iso de base oficial, o imagen .img ya creada)"
$RadioSrcLocal.Location = New-Object System.Drawing.Point(16, 58)
$RadioSrcLocal.Size = New-Object System.Drawing.Size(735, 26)
$SrcGroup.Controls.Add($RadioSrcLocal)

$BrowseFileButton = New-Object System.Windows.Forms.Button
$BrowseFileButton.Text = "Examinar archivo ..."
$BrowseFileButton.Location = New-Object System.Drawing.Point(760, 55)
$BrowseFileButton.Size = New-Object System.Drawing.Size(156, 30)
$BrowseFileButton.Anchor = $AnchorTopRight
$BrowseFileButton.Enabled = $false
$SrcGroup.Controls.Add($BrowseFileButton)

$LocalFileLabel = New-Object System.Windows.Forms.Label
$LocalFileLabel.Location = New-Object System.Drawing.Point(38, 92)
$LocalFileLabel.Size = New-Object System.Drawing.Size(876, 36)
$LocalFileLabel.Anchor = $AnchorTopLeftRight
$LocalFileLabel.ForeColor = [System.Drawing.Color]::FromArgb(90, 100, 110)
$LocalFileLabel.Text = "Se descargara y verificara automaticamente la imagen oficial limpia en C:\TapeOS\cache."
$SrcGroup.Controls.Add($LocalFileLabel)

$SummaryGroup = New-Object System.Windows.Forms.GroupBox
$SummaryGroup.Text = "3. Resumen de la operacion"
$SummaryGroup.Location = New-Object System.Drawing.Point(0, 310)
$SummaryGroup.Size = New-Object System.Drawing.Size(932, 158)
$SummaryGroup.Anchor = $AnchorAll
$SummaryGroup.BackColor = [System.Drawing.Color]::White
$P2.Controls.Add($SummaryGroup)

$SummaryTextLabel = New-Object System.Windows.Forms.Label
$SummaryTextLabel.Location = New-Object System.Drawing.Point(16, 26)
$SummaryTextLabel.Size = New-Object System.Drawing.Size(900, 120)
$SummaryTextLabel.Anchor = $AnchorAll
$SummaryTextLabel.Font = New-Object System.Drawing.Font("Segoe UI", 9.5)
$SummaryGroup.Controls.Add($SummaryTextLabel)

# =========================================================================
# PASO 3 DE 3: CONSTRUCCION, GRABACION Y REGISTRO
# =========================================================================
$P3 = New-Object System.Windows.Forms.Panel
$P3.Location = New-Object System.Drawing.Point(24, 168)
$P3.Size = New-Object System.Drawing.Size(932, 472)
$P3.Anchor = $AnchorAll
$P3.Visible = $false
$Form.Controls.Add($P3)

$ProgressCard = New-Object System.Windows.Forms.GroupBox
$ProgressCard.Text = "Estado del proceso"
$ProgressCard.Location = New-Object System.Drawing.Point(0, 0)
$ProgressCard.Size = New-Object System.Drawing.Size(932, 118)
$ProgressCard.Anchor = $AnchorTopLeftRight
$ProgressCard.BackColor = [System.Drawing.Color]::White
$P3.Controls.Add($ProgressCard)

$Script:StageBadgeLabel = New-Object System.Windows.Forms.Label
$Script:StageBadgeLabel.Text = "Listo para iniciar"
$Script:StageBadgeLabel.Location = New-Object System.Drawing.Point(16, 24)
$Script:StageBadgeLabel.Size = New-Object System.Drawing.Size(900, 24)
$Script:StageBadgeLabel.Anchor = $AnchorTopLeftRight
$Script:StageBadgeLabel.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
$Script:StageBadgeLabel.ForeColor = [System.Drawing.Color]::FromArgb(12, 74, 54)
$ProgressCard.Controls.Add($Script:StageBadgeLabel)

$Script:ProgressBar = New-Object System.Windows.Forms.ProgressBar
$Script:ProgressBar.Location = New-Object System.Drawing.Point(16, 52)
$Script:ProgressBar.Size = New-Object System.Drawing.Size(900, 24)
$Script:ProgressBar.Anchor = $AnchorTopLeftRight
$ProgressCard.Controls.Add($Script:ProgressBar)

$Script:ProgressLabel = New-Object System.Windows.Forms.Label
$Script:ProgressLabel.Text = "Pulsa el boton inferior para comenzar."
$Script:ProgressLabel.Location = New-Object System.Drawing.Point(16, 84)
$Script:ProgressLabel.Size = New-Object System.Drawing.Size(900, 24)
$Script:ProgressLabel.Anchor = $AnchorTopLeftRight
$Script:ProgressLabel.ForeColor = [System.Drawing.Color]::FromArgb(70, 80, 90)
$ProgressCard.Controls.Add($Script:ProgressLabel)

$LogGroup = New-Object System.Windows.Forms.GroupBox
$LogGroup.Text = "Registro detallado"
$LogGroup.Location = New-Object System.Drawing.Point(0, 128)
$LogGroup.Size = New-Object System.Drawing.Size(932, 340)
$LogGroup.Anchor = $AnchorAll
$LogGroup.BackColor = [System.Drawing.Color]::White
$P3.Controls.Add($LogGroup)

$Script:LogBox = New-Object System.Windows.Forms.TextBox
$Script:LogBox.Multiline = $true
$Script:LogBox.ReadOnly = $true
$Script:LogBox.BorderStyle = "None"
$Script:LogBox.BackColor = [System.Drawing.Color]::White
$Script:LogBox.ScrollBars = "Vertical"
$Script:LogBox.Location = New-Object System.Drawing.Point(12, 24)
$Script:LogBox.Size = New-Object System.Drawing.Size(908, 304)
$Script:LogBox.Anchor = $AnchorAll
$Script:LogBox.Font = New-Object System.Drawing.Font("Consolas", 9)
$LogGroup.Controls.Add($Script:LogBox)

# ---------- Barra inferior de navegacion ----------
$PrevButton = New-Object System.Windows.Forms.Button
$PrevButton.Text = "Anterior"
$PrevButton.Location = New-Object System.Drawing.Point(24, 656)
$PrevButton.Size = New-Object System.Drawing.Size(140, 36)
$PrevButton.Anchor = $AnchorBottomLeft
$Form.Controls.Add($PrevButton)

$NextButton = New-Object System.Windows.Forms.Button
$NextButton.Text = "Continuar"
$NextButton.Location = New-Object System.Drawing.Point(796, 656)
$NextButton.Size = New-Object System.Drawing.Size(160, 36)
$NextButton.Anchor = $AnchorBottomRight
$NextButton.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
$Form.Controls.Add($NextButton)

# ---------- Logica de seleccion coherente ----------
function Resolve-TapeOSUiEdition {
    if ($RadioModeAuto.Checked) {
        if ($Script:Hw -and $Script:Hw.Recommendations -and $Script:Hw.Recommendations.Edition) {
            return [string]$Script:Hw.Recommendations.Edition
        }
        return "full"
    }
    if ($EditionCombo.SelectedItem) { return [string]$EditionCombo.SelectedItem.Id }
    return "full"
}

function Resolve-TapeOSUiProvider {
    if ($RadioModeAuto.Checked) { return "auto" }
    if ($ProviderCombo.SelectedItem) { return [string]$ProviderCombo.SelectedItem.Id }
    return "auto"
}

function Resolve-TapeOSUiTarget {
    if ($RadioModeAuto.Checked) { return "auto" }
    if ($TargetCombo.SelectedItem) { return [string]$TargetCombo.SelectedItem.Id }
    return "auto"
}

function Update-TapeOSTargetCombo {
    $ed = Resolve-TapeOSUiEdition
    $selProv = if ($ProviderCombo.SelectedItem) { [string]$ProviderCombo.SelectedItem.Id } else { "auto" }
    $TargetCombo.Items.Clear()
    foreach ($t in @(Get-TapeOSProviderTargets -Provider $selProv -Edition $ed)) {
        $TargetCombo.Items.Add($t) | Out-Null
    }
    if ($TargetCombo.Items.Count -gt 0) { $TargetCombo.SelectedIndex = 0 }
}

function Update-TapeOSProviderCombo {
    $ed = Resolve-TapeOSUiEdition
    $ProviderCombo.Items.Clear()
    foreach ($prov in @(Get-TapeOSBaseProviders -Edition $ed)) {
        $ProviderCombo.Items.Add($prov) | Out-Null
    }
    if ($ProviderCombo.Items.Count -gt 0) { $ProviderCombo.SelectedIndex = 0 }
    Update-TapeOSTargetCombo

    if ($Script:Hw -and (-not $Script:Hw.CPU.HasAVX2) -and ($ed -eq "full")) {
        $EditionWarn.Text = "AVISO: Este PC carece de instrucciones AVX2. TapeOS Completa solo arrancara si vas a usar el pendrive en otro PC moderno con AVX2; para este equipo elige TapeOS Free."
    } elseif ($ed -eq "free") {
        $EditionWarn.Text = "TapeOS Free utiliza una base AOSP libre sin servicios de Google y soporta GPUs integradas y dedicadas, arranque UEFI x64 y BIOS MBR clasico."
    } else {
        $EditionWarn.Text = "TapeOS Completa incluye servicios de Google y Play Store y activa automaticamente tu GPU integrada o dedicada segun el hardware detectado."
    }
}

$RadioModeAuto.Add_CheckedChanged({
    $CustomPanel.Enabled = $RadioModeCustom.Checked
})
$RadioModeCustom.Add_CheckedChanged({
    $CustomPanel.Enabled = $RadioModeCustom.Checked
    if ($RadioModeCustom.Checked) { Update-TapeOSProviderCombo }
})
$EditionCombo.Add_SelectedIndexChanged({ Update-TapeOSProviderCombo })
$ProviderCombo.Add_SelectedIndexChanged({ Update-TapeOSTargetCombo })

$RadioDestUsb.Add_CheckedChanged({
    $UsbCombo.Enabled = $RadioDestUsb.Checked
    $UsbRefresh.Enabled = $RadioDestUsb.Checked
    Update-TapeOSSummaryCard
})
$RadioDestImg.Add_CheckedChanged({ Update-TapeOSSummaryCard })
$UsbCombo.Add_SelectedIndexChanged({ Update-TapeOSSummaryCard })

function Select-TapeOSLocalFile {
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title = "Seleccionar imagen base (.zip, .xz, .iso) o imagen TapeOS (.img)"
    $dlg.Filter = "Archivos compatibles (*.zip;*.xz;*.iso;*.img;*.bin)|*.zip;*.xz;*.iso;*.img;*.bin|Todos los archivos (*.*)|*.*"
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $picked = $dlg.FileName
        if ($picked -match '\.img$') {
            $Script:CustomImagePath = $picked
            $Script:CustomBaseArchivePath = ""
            $LocalFileLabel.Text = "Imagen TapeOS (.img) ya ensamblada: $picked"
        } else {
            $Script:CustomBaseArchivePath = $picked
            $Script:CustomImagePath = ""
            $LocalFileLabel.Text = "Archivo base local seleccionado (se construira el Framework encima): $picked"
        }
        Update-TapeOSSummaryCard
        return $true
    }
    return $false
}

$RadioSrcOnline.Add_CheckedChanged({
    if ($RadioSrcOnline.Checked) {
        $BrowseFileButton.Enabled = $false
        $Script:CustomImagePath = ""
        $Script:CustomBaseArchivePath = ""
        $LocalFileLabel.Text = "Se descargara y verificara automaticamente la imagen oficial limpia en C:\TapeOS\cache."
        Update-TapeOSSummaryCard
    }
})
$RadioSrcLocal.Add_CheckedChanged({
    if ($RadioSrcLocal.Checked) {
        $BrowseFileButton.Enabled = $true
        if ((-not $Script:CustomImagePath) -and (-not $Script:CustomBaseArchivePath)) {
            if (-not (Select-TapeOSLocalFile)) {
                $RadioSrcOnline.Checked = $true
            }
        }
        Update-TapeOSSummaryCard
    }
})
$BrowseFileButton.Add_Click({ [void](Select-TapeOSLocalFile) })

function Update-TapeOSSummaryCard {
    $ed = Resolve-TapeOSUiEdition
    $edHuman = Get-TapeOSEditionLabel -Edition $ed
    $prov = Resolve-TapeOSUiProvider
    $tgt  = Resolve-TapeOSUiTarget
    $srcDesc = if ($Script:CustomImagePath) {
        "Imagen .img local ya construida ($($Script:CustomImagePath))"
    } elseif ($Script:CustomBaseArchivePath) {
        "Archivo base local ($($Script:CustomBaseArchivePath)) + construccion del Framework"
    } elseif ($prov -eq "auto") {
        $defSrv = if ($ed -eq "free") { "Android-x86 / Bliss OS FOSS" } else { "Google Oficial ($($Script:Hw.Recommendations.RecoveryCodename))" }
        "Descarga automatica desde $defSrv"
    } else {
        "Descarga automatica desde servidor '$prov' (variante: $tgt)"
    }
    $dstDesc = if ($RadioDestImg.Checked) {
        "Archivo .img en disco local (carpeta dist\ o C:\TapeOS\images)"
    } elseif ($UsbCombo.SelectedItem) {
        "Pendrive USB: $($UsbCombo.SelectedItem.DisplayName) (SE FORMATEARA)"
    } else {
        "Pendrive USB (pendiente de seleccionar)"
    }
    $profCnt = if ($Script:Hw -and $Script:Hw.Profiles) { $Script:Hw.Profiles.Count } else { 0 }
    $SummaryTextLabel.Text = @(
        "Edicion del Framework :  $edHuman",
        "Origen del sistema    :  $srcDesc",
        "Arranque y perfiles   :  Menu GRUB UEFI x64 + BIOS MBR con $profCnt perfiles de hardware activos",
        "Destino final         :  $dstDesc"
    ) -join "`r`n"
}

$Script:StepIndex = 0
$Script:Panels = @($P1, $P2, $P3)
$Script:StepTitles = @(
    "Paso 1 de 3 - Tu equipo y edicion de TapeOS",
    "Paso 2 de 3 - Destino y origen de archivos",
    "Paso 3 de 3 - Construccion y grabacion"
)
$Script:StepSubTitles = @(
    "Revisa el hardware detectado o deja la configuracion recomendada automatica.",
    "Elige donde crear TapeOS (pendrive USB o archivo .img) y confirma el resumen.",
    "Descargando sistema base, ensamblando el Framework de TapeOS y configurando el arranque."
)

function Set-TapeOSStep {
    param([int]$Index)
    if ($Index -lt 0) { $Index = 0 }
    if ($Index -gt 2) { $Index = 2 }
    $Script:StepIndex = $Index
    for ($s = 0; $s -lt 3; $s++) {
        $Script:Panels[$s].Visible = ($s -eq $Index)
    }
    $StepLabel.Text = $Script:StepTitles[$Index]
    $StepSubLabel.Text = $Script:StepSubTitles[$Index]
    $PrevButton.Enabled = ($Index -gt 0 -and -not $Script:IsBusy -and -not $Script:Completed)

    if ($Script:Completed) {
        $NextButton.Text = "Finalizar"
        $NextButton.Size = New-Object System.Drawing.Size(160, 36)
        $NextButton.Location = New-Object System.Drawing.Point(($Form.ClientSize.Width - 184), ($Form.ClientSize.Height - 54))
    } elseif ($Index -eq 1) {
        Update-TapeOSSummaryCard
        $btnTxt = if ($RadioDestImg.Checked) { "Construir imagen .img" } else { "Iniciar instalacion en USB" }
        $NextButton.Text = $btnTxt
        $NextButton.Size = New-Object System.Drawing.Size(230, 36)
        $NextButton.Location = New-Object System.Drawing.Point(($Form.ClientSize.Width - 254), ($Form.ClientSize.Height - 54))
    } elseif ($Index -eq 2) {
        $NextButton.Text = if ($Script:IsBusy) { "Procesando ..." } else { "Reintentar" }
        $NextButton.Size = New-Object System.Drawing.Size(160, 36)
        $NextButton.Location = New-Object System.Drawing.Point(($Form.ClientSize.Width - 184), ($Form.ClientSize.Height - 54))
    } else {
        $NextButton.Text = "Continuar"
        $NextButton.Size = New-Object System.Drawing.Size(160, 36)
        $NextButton.Location = New-Object System.Drawing.Point(($Form.ClientSize.Width - 184), ($Form.ClientSize.Height - 54))
    }
}

function Invoke-TapeOSDetection {
    $HwSummaryLabel.Text = "Analizando el hardware de este equipo ..."
    [System.Windows.Forms.Application]::DoEvents()
    $Script:Hw = Get-TapeOSHardwareReport
    $h = $Script:Hw

    $gpuNames = @($h.GPU | ForEach-Object { $_.Name }) -join "  |  "
    if (-not $gpuNames) { $gpuNames = "Adaptador grafico estandar" }
    $wifiDesc = if ($h.Network.PrimaryWiFi) {
        "$($h.Network.PrimaryWiFi.Name) [$($h.Network.PrimaryWiFi.Generation)]"
    } else {
        "$($h.Network.WiFi.Count) adaptador(es) Wi-Fi"
    }
    $tipoEq = if ($h.DMI.IsDesktop) { "Sobremesa" } else { "Portatil / Mini-PC" }
    $avxTxt = if ($h.CPU.HasAVX2) { "AVX2 disponible" } else { "Sin AVX2 (requiere TapeOS Free)" }

    $HwSummaryLabel.Text = @(
        "Equipo y firmware :  $($h.DMI.Vendor) $($h.DMI.Model) ($tipoEq)  -  $($h.Firmware.Type) (Secure Boot: $($h.Firmware.SecureBoot))",
        "Procesador (CPU)  :  $($h.CPU.Name)  [$avxTxt]",
        "Graficos (GPU)    :  $gpuNames",
        "Red inalambrica   :  $wifiDesc   |   Bluetooth: $($h.Network.Bluetooth.Count) dispositivo(s)",
        "Perfiles activos  :  $($h.Profiles.Count) perfiles modulares de hardware seleccionados automaticamente"
    ) -join "`r`n"

    $recEd = [string]$h.Recommendations.Edition
    $recHuman = Get-TapeOSEditionLabel -Edition $recEd
    $HwRecBadge.Text = "Recomendacion automatica para este equipo: $recHuman"

    for ($i = 0; $i -lt $EditionCombo.Items.Count; $i++) {
        if ($EditionCombo.Items[$i].Id -eq $recEd) {
            $EditionCombo.SelectedIndex = $i
            break
        }
    }
    Update-TapeOSProviderCombo

    $defSrvTxt = if ($recEd -eq "free") {
        "Bliss OS 16 / Android-x86 FOSS"
    } else {
        "Google Oficial (placa base $($h.Recommendations.RecoveryCodename))"
    }
    $AutoModeDesc.Text = "Se construira '$recHuman' descargando la imagen limpia de $defSrvTxt e inyectando tus $($h.Profiles.Count) perfiles de hardware."
    Write-TapeOSLog "Hardware analizado: $($h.CPU.Name) | GPU: $gpuNames | Recomendado: $recEd"
}

function Invoke-TapeOSUsbRefresh {
    $UsbCombo.Items.Clear()
    foreach ($d in @(Get-TapeOSUsbDrives)) {
        $UsbCombo.Items.Add($d) | Out-Null
    }
    if ($UsbCombo.Items.Count -gt 0) { $UsbCombo.SelectedIndex = 0 }
    Write-TapeOSLog "Unidades USB externas detectadas: $($UsbCombo.Items.Count)"
}

function Invoke-TapeOSPipeline {
    $Script:DownloadOnly = $RadioDestImg.Checked
    if (-not $Script:DownloadOnly) {
        if ($null -eq $UsbCombo.SelectedItem) {
            [System.Windows.Forms.MessageBox]::Show("Selecciona un pendrive USB de destino o elige generar un archivo .img.", "TapeOS", "OK", "Warning") | Out-Null
            return
        }
        $Script:TargetDrive = $UsbCombo.SelectedItem
        $ans = [System.Windows.Forms.MessageBox]::Show(
            "Se formateara por completo la unidad USB seleccionada:`n`n$($Script:TargetDrive.DisplayName)`n`nTodos los archivos actuales del pendrive se perderan. Deseas continuar?",
            "TapeOS - Confirmar formateo de USB", "YesNo", "Warning")
        if ($ans -ne [System.Windows.Forms.DialogResult]::Yes) {
            Write-TapeOSLog "Operacion cancelada por el usuario antes de formatear."
            return
        }
    }

    Set-TapeOSStep 2
    try {
        $Script:IsBusy = $true
        $PrevButton.Enabled = $false
        $NextButton.Enabled = $false
        $NextButton.Text = "Procesando ..."

        $Script:Edition  = Resolve-TapeOSEdition -Preference (Resolve-TapeOSUiEdition) -Hardware $Script:Hw
        $Script:Provider = Resolve-TapeOSUiProvider
        $Script:TargetId = Resolve-TapeOSUiTarget
        Write-TapeOSLog "Iniciando construccion -> Edicion: $($Script:Edition) | Servidor: $($Script:Provider) | Variante: $($Script:TargetId)"

        $physId = if ($Script:DownloadOnly) { "" } else { [string]$Script:TargetDrive.DeviceID }
        $Script:LastLoggedMsg = ""
        $res = Invoke-TapeOSFullSetup -Edition $Script:Edition -Provider $Script:Provider -Target $Script:TargetId `
            -Hardware $Script:Hw -PhysicalDriveId $physId -BuildImageOnly:$Script:DownloadOnly `
            -CustomImagePath $Script:CustomImagePath -CustomBaseArchivePath $Script:CustomBaseArchivePath `
            -RepoRoot $RepoRoot -StageProgress {
                param($pct, $msg)
                Set-TapeOSProgress ([int]$pct) ([string]$msg)
                if ($msg -and $msg -ne $Script:LastLoggedMsg -and ($pct -le 5 -or $pct -eq 45 -or $pct -eq 68 -or $pct -eq 72 -or $pct -ge 97)) {
                    $Script:LastLoggedMsg = $msg
                    Write-TapeOSLog $msg
                }
            }

        $Script:Completed = $true
        if ($Script:DownloadOnly) {
            $Script:ImagePath = $res.ImagePath
            Set-TapeOSProgress 100 "Imagen .img creada correctamente en $($Script:ImagePath)"
            Write-TapeOSLog "Imagen completada: $($Script:ImagePath) (origen: $($res.Provider)/$($res.BaseId))"
            [System.Windows.Forms.MessageBox]::Show(
                "Imagen de TapeOS construida correctamente:`n`n$($Script:ImagePath)`n`nOrigen base: $($res.Provider) ($($res.BaseId))",
                "TapeOS - Imagen completada", "OK", "Information") | Out-Null
        } else {
            Set-TapeOSProgress 100 "Pendrive USB completado. Reinicia el PC y arranca desde USB (F12 / F11 / ESC)."
            Write-TapeOSLog "Pendrive completado en $($Script:TargetDrive.DeviceID) | Origen: $($res.Provider)/$($res.BaseId)"
            Write-TapeOSLog "Perfiles activos: $($res.Profiles)"
            [System.Windows.Forms.MessageBox]::Show(
                "TapeOS ($($Script:Edition)) se ha instalado correctamente en $($Script:TargetDrive.DeviceID).`n`nIMPORTANTE: Desactiva Secure Boot en tu BIOS/UEFI si estuviera activo, reinicia el equipo y pulsa F12 / F11 / ESC para arrancar desde el pendrive.",
                "TapeOS - Instalacion completada", "OK", "Information") | Out-Null
        }
    } catch {
        $Script:StageBadgeLabel.Text = "El proceso se detuvo por un error"
        $Script:ProgressLabel.Text = "Error: $($_.Exception.Message)"
        Write-TapeOSLog "ERROR: $($_.Exception.Message)"
        [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, "TapeOS - Error", "OK", "Error") | Out-Null
    } finally {
        $Script:IsBusy = $false
        $NextButton.Enabled = $true
        Set-TapeOSStep 2
    }
}

$RadioDestImg.Add_CheckedChanged({
    if ($Script:StepIndex -eq 1) { Set-TapeOSStep 1 }
})

$PrevButton.Add_Click({
    if ($Script:IsBusy -or $Script:Completed -or $Script:StepIndex -le 0) { return }
    Set-TapeOSStep ($Script:StepIndex - 1)
})

$NextButton.Add_Click({
    if ($Script:IsBusy) { return }
    if ($Script:Completed) { $Form.Close(); return }

    switch ($Script:StepIndex) {
        0 {
            if ($null -eq $Script:Hw) {
                [System.Windows.Forms.MessageBox]::Show("Espera un instante a que termine el analisis de hardware.", "TapeOS", "OK", "Information") | Out-Null
                return
            }
            Invoke-TapeOSUsbRefresh
            Set-TapeOSStep 1
        }
        1 {
            if ($RadioDestUsb.Checked -and ($null -eq $UsbCombo.SelectedItem)) {
                [System.Windows.Forms.MessageBox]::Show(
                    "Conecta un pendrive USB y pulsa 'Actualizar USB', o selecciona la opcion de generar un archivo .img en disco.",
                    "TapeOS - Seleccionar destino", "OK", "Warning") | Out-Null
                return
            }
            Invoke-TapeOSPipeline
        }
        2 {
            Invoke-TapeOSPipeline
        }
    }
})

$Form.Add_FormClosing({
    param($sender, $e)
    if ($Script:IsBusy) {
        [System.Windows.Forms.MessageBox]::Show(
            "Hay una descarga o grabacion en curso. Espera a que termine para no danar el pendrive.",
            "TapeOS - Operacion en curso", "OK", "Warning") | Out-Null
        $e.Cancel = $true
    }
})

$Form.Add_Shown({
    $Form.Cursor = "WaitCursor"
    try { Invoke-TapeOSDetection } catch { Write-TapeOSLog "ERROR deteccion: $_" } finally { $Form.Cursor = "Default" }
})

Set-TapeOSStep 0
$null = $Form.ShowDialog()




