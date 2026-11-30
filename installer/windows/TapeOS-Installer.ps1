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
$Assets = Join-Path (Split-Path -Parent $Here) "assets"
if ((-not (Test-Path -LiteralPath $Assets)) -and $Global:TapeOSEmbeddedAssetsDir -and (Test-Path -LiteralPath $Global:TapeOSEmbeddedAssetsDir)) {
    $Assets = $Global:TapeOSEmbeddedAssetsDir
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

$RepoRoot = Find-TapeOSProjectRoot -StartDir $Here
$ModuleDir = Join-Path $Here "modules"
$Script:Version = "2.0.0-alpha.5"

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
    $Script:LogBox.AppendText(("[{0}] {1}`r`n" -f (Get-Date -Format "HH:mm:ss"), $Message))
    $Script:LogBox.SelectionStart = $Script:LogBox.TextLength
    $Script:LogBox.ScrollToCaret()
}

function Set-TapeOSProgress {
    param([int]$Percent, [string]$Status)
    if ($Percent -lt 0) { $Percent = 0 }
    if ($Percent -gt 100) { $Percent = 100 }
    $Script:ProgressBar.Value = $Percent
    $Script:ProgressLabel.Text = $Status
    [System.Windows.Forms.Application]::DoEvents()
}

# ---------- Ventana ----------
$Form = New-Object System.Windows.Forms.Form
$Form.Text = "Instalador de TapeOS"
$Form.ClientSize = New-Object System.Drawing.Size(1000, 730)
$Form.MinimumSize = New-Object System.Drawing.Size(940, 660)
$Form.StartPosition = "CenterScreen"
$Form.FormBorderStyle = "Sizable"
$Form.MaximizeBox = $true
$Form.Font = New-Object System.Drawing.Font("Segoe UI", 9.5)

$iconPath = Join-Path $Assets "tapeos.ico"
if (Test-Path -LiteralPath $iconPath) {
    try { $Form.Icon = New-Object System.Drawing.Icon($iconPath) } catch { }
}

$Banner = New-Object System.Windows.Forms.PictureBox
$Banner.Dock = "Top"
$Banner.Height = 110
$Banner.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::Zoom
$Banner.BackColor = [System.Drawing.Color]::FromArgb(16, 32, 48)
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
$StepLabel.Location = New-Object System.Drawing.Point(20, 122)
$StepLabel.Size = New-Object System.Drawing.Size(960, 30)
$StepLabel.Anchor = $AnchorTopLeftRight
$StepLabel.Font = New-Object System.Drawing.Font("Segoe UI", 13, [System.Drawing.FontStyle]::Bold)
$StepLabel.ForeColor = [System.Drawing.Color]::FromArgb(0, 90, 60)
$Form.Controls.Add($StepLabel)

# ---------- Panel 1: Deteccion ----------
$P1 = New-Object System.Windows.Forms.Panel
$P1.Location = New-Object System.Drawing.Point(20, 160)
$P1.Size = New-Object System.Drawing.Size(960, 460)
$P1.Anchor = $AnchorAll
$Form.Controls.Add($P1)

$DetectText = New-Object System.Windows.Forms.TextBox
$DetectText.Multiline = $true
$DetectText.ReadOnly = $true
$DetectText.BorderStyle = "None"
$DetectText.BackColor = $Form.BackColor
$DetectText.ScrollBars = "Vertical"
$DetectText.Location = New-Object System.Drawing.Point(0, 0)
$DetectText.Size = New-Object System.Drawing.Size(950, 415)
$DetectText.Anchor = $AnchorAll
$DetectText.Font = New-Object System.Drawing.Font("Consolas", 9.5)
$P1.Controls.Add($DetectText)

$DetectButton = New-Object System.Windows.Forms.Button
$DetectButton.Text = "Volver a analizar el hardware"
$DetectButton.Location = New-Object System.Drawing.Point(0, 425)
$DetectButton.Size = New-Object System.Drawing.Size(220, 30)
$DetectButton.Anchor = $AnchorBottomLeft
$DetectButton.Add_Click({ $Form.Cursor = "WaitCursor"; try { Invoke-TapeOSDetection } catch { Write-TapeOSLog "ERROR deteccion: $_" } finally { $Form.Cursor = "Default" } })
$P1.Controls.Add($DetectButton)
# ---------- Panel 2: Edicion y Servidor Oficial ----------
$P2 = New-Object System.Windows.Forms.Panel
$P2.Location = New-Object System.Drawing.Point(20, 160)
$P2.Size = New-Object System.Drawing.Size(960, 460)
$P2.Anchor = $AnchorAll
$P2.Visible = $false
$Form.Controls.Add($P2)

$EditionGroupLabel = New-Object System.Windows.Forms.Label
$EditionGroupLabel.Text = "1. Paquete del Framework de TapeOS que se construira:"
$EditionGroupLabel.Location = New-Object System.Drawing.Point(0, 0)
$EditionGroupLabel.Size = New-Object System.Drawing.Size(940, 22)
$EditionGroupLabel.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
$P2.Controls.Add($EditionGroupLabel)

$RadioAuto = New-Object System.Windows.Forms.RadioButton
$RadioAuto.Text = "Automatica (recomendada segun el hardware detectado)"
$RadioAuto.Location = New-Object System.Drawing.Point(8, 25)
$RadioAuto.Size = New-Object System.Drawing.Size(940, 26)
$RadioAuto.Anchor = $AnchorTopLeftRight
$RadioAuto.Checked = $true
$P2.Controls.Add($RadioAuto)

$RadioFree = New-Object System.Windows.Forms.RadioButton
$RadioFree.Text = "TapeOS Free (6.18.21-tapeos-free: sin Google, MBR Legacy + UEFI, CPUs con o sin AVX2)"
$RadioFree.Location = New-Object System.Drawing.Point(8, 53)
$RadioFree.Size = New-Object System.Drawing.Size(940, 26)
$RadioFree.Anchor = $AnchorTopLeftRight
$P2.Controls.Add($RadioFree)

$RadioIgpu = New-Object System.Windows.Forms.RadioButton
$RadioIgpu.Text = "TapeOS Integrada (6.18.21-tapeos-igpu: graficos integrados Intel i915/Xe y AMD APU)"
$RadioIgpu.Location = New-Object System.Drawing.Point(8, 81)
$RadioIgpu.Size = New-Object System.Drawing.Size(940, 26)
$RadioIgpu.Anchor = $AnchorTopLeftRight
$P2.Controls.Add($RadioIgpu)

$RadioDgpu = New-Object System.Windows.Forms.RadioButton
$RadioDgpu.Text = "TapeOS Dedicada (6.18.21-tapeos-dgpu: NVIDIA NVK / AMD RADV / Intel Arc + modo sobremesa)"
$RadioDgpu.Location = New-Object System.Drawing.Point(8, 109)
$RadioDgpu.Size = New-Object System.Drawing.Size(940, 26)
$RadioDgpu.Anchor = $AnchorTopLeftRight
$P2.Controls.Add($RadioDgpu)

$ProviderLabel = New-Object System.Windows.Forms.Label
$ProviderLabel.Text = "2. Servidor oficial para descargar automaticamente la imagen base limpia:"
$ProviderLabel.Location = New-Object System.Drawing.Point(0, 148)
$ProviderLabel.Size = New-Object System.Drawing.Size(940, 22)
$ProviderLabel.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
$P2.Controls.Add($ProviderLabel)

$ProviderCombo = New-Object System.Windows.Forms.ComboBox
$ProviderCombo.Location = New-Object System.Drawing.Point(8, 174)
$ProviderCombo.Size = New-Object System.Drawing.Size(450, 28)
$ProviderCombo.DropDownStyle = "DropDownList"
$ProviderCombo.DisplayMember = "DisplayName"
foreach ($prov in @(Get-TapeOSBaseProviders)) { $ProviderCombo.Items.Add($prov) | Out-Null }
if ($ProviderCombo.Items.Count -gt 0) { $ProviderCombo.SelectedIndex = 0 }
$P2.Controls.Add($ProviderCombo)

$TargetCombo = New-Object System.Windows.Forms.ComboBox
$TargetCombo.Location = New-Object System.Drawing.Point(474, 174)
$TargetCombo.Size = New-Object System.Drawing.Size(470, 28)
$TargetCombo.Anchor = $AnchorTopLeftRight
$TargetCombo.DropDownStyle = "DropDownList"
$TargetCombo.DisplayMember = "Label"
$P2.Controls.Add($TargetCombo)

function Update-TapeOSTargetCombo {
    $selProv = if ($ProviderCombo.SelectedItem) { [string]$ProviderCombo.SelectedItem.Id } else { "auto" }
    $TargetCombo.Items.Clear()
    foreach ($t in @(Get-TapeOSProviderTargets -Provider $selProv)) {
        $TargetCombo.Items.Add($t) | Out-Null
    }
    if ($TargetCombo.Items.Count -gt 0) { $TargetCombo.SelectedIndex = 0 }
}
$ProviderCombo.Add_SelectedIndexChanged({ Update-TapeOSTargetCombo })
Update-TapeOSTargetCombo

$EditionNote = New-Object System.Windows.Forms.Label
$EditionNote.Location = New-Object System.Drawing.Point(8, 218)
$EditionNote.Size = New-Object System.Drawing.Size(936, 130)
$EditionNote.Anchor = $AnchorTopLeftRight
$EditionNote.ForeColor = [System.Drawing.Color]::FromArgb(75, 75, 75)
$P2.Controls.Add($EditionNote)

$EditionWarn = New-Object System.Windows.Forms.Label
$EditionWarn.Location = New-Object System.Drawing.Point(8, 355)
$EditionWarn.Size = New-Object System.Drawing.Size(936, 65)
$EditionWarn.Anchor = $AnchorTopLeftRight
$EditionWarn.ForeColor = [System.Drawing.Color]::FromArgb(180, 120, 0)
$P2.Controls.Add($EditionWarn)
# ---------- Panel 3: Medio ----------
$P3 = New-Object System.Windows.Forms.Panel
$P3.Location = New-Object System.Drawing.Point(20, 160)
$P3.Size = New-Object System.Drawing.Size(960, 460)
$P3.Anchor = $AnchorAll
$P3.Visible = $false
$Form.Controls.Add($P3)

$UsbLabel = New-Object System.Windows.Forms.Label
$UsbLabel.Text = "Pendrive USB de destino (se particionara y construira el Framework encima):"
$UsbLabel.Location = New-Object System.Drawing.Point(0, 10)
$UsbLabel.Size = New-Object System.Drawing.Size(950, 24)
$UsbLabel.Anchor = $AnchorTopLeftRight
$P3.Controls.Add($UsbLabel)

$UsbCombo = New-Object System.Windows.Forms.ComboBox
$UsbCombo.Location = New-Object System.Drawing.Point(0, 36)
$UsbCombo.Size = New-Object System.Drawing.Size(780, 26)
$UsbCombo.Anchor = $AnchorTopLeftRight
$UsbCombo.DropDownStyle = "DropDownList"
$UsbCombo.DisplayMember = "DisplayName"
$P3.Controls.Add($UsbCombo)

$UsbRefresh = New-Object System.Windows.Forms.Button
$UsbRefresh.Text = "Buscar pendrives"
$UsbRefresh.Location = New-Object System.Drawing.Point(790, 34)
$UsbRefresh.Size = New-Object System.Drawing.Size(160, 30)
$UsbRefresh.Anchor = $AnchorTopRight
$UsbRefresh.Add_Click({ $Form.Cursor = "WaitCursor"; try { Invoke-TapeOSUsbRefresh } catch { Write-TapeOSLog "ERROR: $_" } finally { $Form.Cursor = "Default" } })
$P3.Controls.Add($UsbRefresh)

$DownloadOnly = New-Object System.Windows.Forms.CheckBox
$DownloadOnly.Text = "Generar archivo .img completo en disco (Framework + base descargada) sin grabar en USB"
$DownloadOnly.Location = New-Object System.Drawing.Point(0, 80)
$DownloadOnly.Size = New-Object System.Drawing.Size(950, 26)
$DownloadOnly.Anchor = $AnchorTopLeftRight
$DownloadOnly.Add_CheckedChanged({
    $UsbCombo.Enabled = (-not $DownloadOnly.Checked)
    $UsbRefresh.Enabled = (-not $DownloadOnly.Checked)
})
$P3.Controls.Add($DownloadOnly)

$BrowseBaseButton = New-Object System.Windows.Forms.Button
$BrowseBaseButton.Text = "Usar archivo base local (.zip/.xz/.iso) ..."
$BrowseBaseButton.Location = New-Object System.Drawing.Point(0, 118)
$BrowseBaseButton.Size = New-Object System.Drawing.Size(270, 30)
$BrowseBaseButton.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title = "Seleccionar imagen base oficial ya descargada (.zip, .xz, .iso)"
    $dlg.Filter = "Archivos de imagen base (*.zip;*.xz;*.iso;*.bin)|*.zip;*.xz;*.iso;*.bin|Todos los archivos (*.*)|*.*"
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $Script:CustomBaseArchivePath = $dlg.FileName
        $Script:CustomImagePath = ""
        $ImageLabel.Text = "Base local seleccionada (se construira el Framework encima): $($Script:CustomBaseArchivePath)"
    }
})
$P3.Controls.Add($BrowseBaseButton)

$BrowseImgButton = New-Object System.Windows.Forms.Button
$BrowseImgButton.Text = "Usar .img ya creada ..."
$BrowseImgButton.Location = New-Object System.Drawing.Point(280, 118)
$BrowseImgButton.Size = New-Object System.Drawing.Size(190, 30)
$BrowseImgButton.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title = "Seleccionar imagen TapeOS (.img) ya ensamblada"
    $dlg.Filter = "Imagenes de disco (*.img)|*.img|Todos los archivos (*.*)|*.*"
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $Script:CustomImagePath = $dlg.FileName
        $Script:CustomBaseArchivePath = ""
        $ImageLabel.Text = "Imagen .img ya ensamblada: $($Script:CustomImagePath)"
    }
})
$P3.Controls.Add($BrowseImgButton)

$ClearImgButton = New-Object System.Windows.Forms.Button
$ClearImgButton.Text = "Descarga automatica"
$ClearImgButton.Location = New-Object System.Drawing.Point(480, 118)
$ClearImgButton.Size = New-Object System.Drawing.Size(160, 30)
$ClearImgButton.Add_Click({
    $Script:CustomImagePath = ""
    $Script:CustomBaseArchivePath = ""
    $ImageLabel.Text = "Origen: descarga automatica oficial (Google / cros.tech / FydeOS / Android-x86) + construccion local del Framework"
})
$P3.Controls.Add($ClearImgButton)

$ImageLabel = New-Object System.Windows.Forms.Label
$ImageLabel.Text = "Origen: descarga automatica oficial (Google / cros.tech / FydeOS / Android-x86) + construccion local del Framework"
$ImageLabel.Location = New-Object System.Drawing.Point(0, 158)
$ImageLabel.Size = New-Object System.Drawing.Size(950, 80)
$ImageLabel.Anchor = $AnchorTopLeftRight
$ImageLabel.ForeColor = [System.Drawing.Color]::FromArgb(90, 90, 90)
$P3.Controls.Add($ImageLabel)

# ---------- Panel 4: Ejecucion ----------
$P4 = New-Object System.Windows.Forms.Panel
$P4.Location = New-Object System.Drawing.Point(20, 160)
$P4.Size = New-Object System.Drawing.Size(960, 460)
$P4.Anchor = $AnchorAll
$P4.Visible = $false
$Form.Controls.Add($P4)

$Script:ProgressBar = New-Object System.Windows.Forms.ProgressBar
$Script:ProgressBar.Location = New-Object System.Drawing.Point(0, 10)
$Script:ProgressBar.Size = New-Object System.Drawing.Size(950, 26)
$Script:ProgressBar.Anchor = $AnchorTopLeftRight
$P4.Controls.Add($Script:ProgressBar)

$Script:ProgressLabel = New-Object System.Windows.Forms.Label
$Script:ProgressLabel.Text = "Preparado"
$Script:ProgressLabel.Location = New-Object System.Drawing.Point(0, 42)
$Script:ProgressLabel.Size = New-Object System.Drawing.Size(950, 24)
$Script:ProgressLabel.Anchor = $AnchorTopLeftRight
$P4.Controls.Add($Script:ProgressLabel)

$Script:LogBox = New-Object System.Windows.Forms.TextBox
$Script:LogBox.Multiline = $true
$Script:LogBox.ReadOnly = $true
$Script:LogBox.ScrollBars = "Vertical"
$Script:LogBox.Location = New-Object System.Drawing.Point(0, 72)
$Script:LogBox.Size = New-Object System.Drawing.Size(950, 380)
$Script:LogBox.Anchor = $AnchorAll
$Script:LogBox.Font = New-Object System.Drawing.Font("Consolas", 9)
$P4.Controls.Add($Script:LogBox)

# ---------- Navegacion ----------
$PrevButton = New-Object System.Windows.Forms.Button
$PrevButton.Text = "Anterior"
$PrevButton.Location = New-Object System.Drawing.Point(20, 650)
$PrevButton.Size = New-Object System.Drawing.Size(150, 34)
$PrevButton.Anchor = $AnchorBottomLeft
$Form.Controls.Add($PrevButton)

$NextButton = New-Object System.Windows.Forms.Button
$NextButton.Text = "Siguiente"
$NextButton.Location = New-Object System.Drawing.Point(830, 650)
$NextButton.Size = New-Object System.Drawing.Size(150, 34)
$NextButton.Anchor = $AnchorBottomRight
$Form.Controls.Add($NextButton)

$Script:StepIndex = 0
$Script:Panels = @($P1, $P2, $P3, $P4)
$Script:StepTitles = @(
    "Paso 1 de 4 - Deteccion de hardware",
    "Paso 2 de 4 - Edicion del Framework y Servidor Oficial",
    "Paso 3 de 4 - Elegir el destino",
    "Paso 4 de 4 - Descargar base, construir Framework y grabar"
)

function Set-TapeOSStep {
    param([int]$Index)
    if ($Index -lt 0) { $Index = 0 }
    if ($Index -gt 3) { $Index = 3 }
    $Script:StepIndex = $Index
    for ($s = 0; $s -lt 4; $s++) {
        $Script:Panels[$s].Visible = ($s -eq $Index)
    }
    $StepLabel.Text = $Script:StepTitles[$Index]
    $PrevButton.Enabled = ($Index -gt 0 -and -not $Script:IsBusy -and -not $Script:Completed)
    if ($Script:Completed) {
        $NextButton.Text = "Cerrar"
    } elseif ($Index -eq 3) {
        $NextButton.Text = if ($DownloadOnly.Checked) { "Construir imagen .img" } else { "Descargar, Construir y Grabar" }
        $NextButton.Size = New-Object System.Drawing.Size(230, 34)
        $NextButton.Location = New-Object System.Drawing.Point(($Form.ClientSize.Width - 250), ($Form.ClientSize.Height - 80))
    } else {
        $NextButton.Text = "Siguiente"
        $NextButton.Size = New-Object System.Drawing.Size(150, 34)
        $NextButton.Location = New-Object System.Drawing.Point(($Form.ClientSize.Width - 170), ($Form.ClientSize.Height - 80))
    }
}
function Invoke-TapeOSDetection {
    $DetectText.Text = "Analizando el hardware ..."
    [System.Windows.Forms.Application]::DoEvents()
    $Script:Hw = Get-TapeOSHardwareReport
    $h = $Script:Hw
    $DetectText.Text = @(
        "Equipo:       $($h.DMI.Vendor) $($h.DMI.Model)   (sobremesa: $($h.DMI.IsDesktop))",
        "CPU:          $($h.CPU.Name)",
        "AVX2: $($h.CPU.HasAVX2)    SSE4.2: $($h.CPU.HasSSE42)",
        "Firmware:     $($h.Firmware.Type)    Secure Boot: $($h.Firmware.SecureBoot)",
        "BitLocker:    $($h.Security.BitLockerActive)",
        "",
        "Graficas:"
    ) -join "`r`n"
    foreach ($g in $h.GPU) { $DetectText.Text += "`r`n  - $($g.Name)  [$($g.VendorId):$($g.DeviceId)]" }
    $DetectText.Text += "`r`n`r`nRed WiFi: $($h.Network.WiFi.Count) adaptador(es)   Bluetooth: $($h.Network.Bluetooth.Count) dispositivo(s)"
    if ($h.Network.PrimaryWiFi) {
        $DetectText.Text += "`r`n  - Activa (mas moderna): $($h.Network.PrimaryWiFi.Name) [$($h.Network.PrimaryWiFi.Generation)]"
    }
    foreach ($bw in @($h.Network.BlockedWiFi)) {
        if ($bw) {
            $DetectText.Text += "`r`n  - Bloqueada (evitar conflicto): $($bw.Name) [$($bw.Generation)]"
        }
    }
    $DetectText.Text += "`r`n`r`nPerfiles de hardware detectados ($($h.Profiles.Count)):"
    foreach ($pr in $h.Profiles) { $DetectText.Text += "`r`n  - $pr" }
    $DetectText.Text += "`r`n`r`nEdicion recomendada: $($h.Recommendations.Edition) (recovery: $($h.Recommendations.RecoveryCodename))"
    $EditionNote.Text = "Edicion recomendada: $($h.Recommendations.Edition) (base por defecto: $($h.Recommendations.RecoveryCodename)).`r`nEl instalador descargara automaticamente la imagen limpia del servidor oficial elegido (Google, cros.tech, FydeOS o Android-x86) y construira encima el Framework de TapeOS con tus $($h.Profiles.Count) perfiles de hardware para arranque UEFI x64 y MBR Legacy."
    if (-not $h.CPU.HasAVX2) {
        $EditionWarn.Text = "AVISO: esta CPU no tiene AVX2; las ediciones Integrada y Dedicada no arrancaran. Usa TapeOS Free."
    } else {
        $EditionWarn.Text = ""
    }
    Write-TapeOSLog "Deteccion completada: CPU $($h.CPU.Name) - recomendacion $($h.Recommendations.Edition)"
}

function Invoke-TapeOSUsbRefresh {
    $UsbCombo.Items.Clear()
    foreach ($d in @(Get-TapeOSUsbDrives)) {
        $UsbCombo.Items.Add($d) | Out-Null
    }
    if ($UsbCombo.Items.Count -gt 0) { $UsbCombo.SelectedIndex = 0 }
    Write-TapeOSLog "Pendrives detectados: $($UsbCombo.Items.Count)"
}

function Resolve-TapeOSUiEdition {
    if ($RadioFree.Checked) { return "free" }
    if ($RadioIgpu.Checked) { return "igpu" }
    if ($RadioDgpu.Checked) { return "dgpu" }
    return "auto"
}

function Invoke-TapeOSPipeline {
    $Script:DownloadOnly = $DownloadOnly.Checked
    if (-not $Script:DownloadOnly) {
        if ($null -eq $UsbCombo.SelectedItem) {
            [System.Windows.Forms.MessageBox]::Show("Selecciona un pendrive USB de destino en el Paso 3.", "TapeOS", "OK", "Warning") | Out-Null
            return
        }
        $Script:TargetDrive = $UsbCombo.SelectedItem
        $ans = [System.Windows.Forms.MessageBox]::Show(
            "Se BORRARA POR COMPLETO el siguiente dispositivo:`n`n$($Script:TargetDrive.DisplayName)`n`nDeseas continuar?",
            "TapeOS - Confirmar grabacion", "YesNo", "Warning")
        if ($ans -ne [System.Windows.Forms.DialogResult]::Yes) {
            Write-TapeOSLog "Grabacion cancelada por el usuario."
            return
        }
    }

    try {
        $Script:IsBusy = $true
        $Script:UiControls | ForEach-Object { $_.Enabled = $false }
        $Script:Edition = Resolve-TapeOSEdition -Preference (Resolve-TapeOSUiEdition) -Hardware $Script:Hw
        $Script:Provider = if ($ProviderCombo.SelectedItem) { [string]$ProviderCombo.SelectedItem.Id } else { "auto" }
        $Script:TargetId = if ($TargetCombo.SelectedItem) { [string]$TargetCombo.SelectedItem.Id } else { "auto" }
        Write-TapeOSLog "Framework: $($Script:Edition) | Servidor: $($Script:Provider) | Variante: $($Script:TargetId)"

        $physId = if ($Script:DownloadOnly) { "" } else { [string]$Script:TargetDrive.DeviceID }
        $Script:LastLoggedMsg = ""
        $res = Invoke-TapeOSFullSetup -Edition $Script:Edition -Provider $Script:Provider -Target $Script:TargetId `
            -Hardware $Script:Hw -PhysicalDriveId $physId -BuildImageOnly:$Script:DownloadOnly `
            -CustomImagePath $Script:CustomImagePath -CustomBaseArchivePath $Script:CustomBaseArchivePath `
            -RepoRoot $RepoRoot -StageProgress {
                param($pct, $msg)
                Set-TapeOSProgress ([int]$pct) ([string]$msg)
                if ($msg -and $msg -ne $Script:LastLoggedMsg -and ($pct -le 5 -or $pct -eq 45 -or $pct -eq 68 -or $pct -ge 97)) {
                    $Script:LastLoggedMsg = $msg
                    Write-TapeOSLog $msg
                }
            }

        if ($Script:DownloadOnly) {
            $Script:ImagePath = $res.ImagePath
            $ImageLabel.Text = "Imagen generada: $($Script:ImagePath)"
            Set-TapeOSProgress 100 "Imagen .img generada con el Framework de TapeOS"
            Write-TapeOSLog "Imagen lista en: $($Script:ImagePath) (origen: $($res.Provider)/$($res.BaseId))"
            [System.Windows.Forms.MessageBox]::Show(
                "Imagen de TapeOS generada correctamente:`n$($Script:ImagePath)`n`nServidor base: $($res.Provider) ($($res.BaseId))",
                "TapeOS - Imagen construida", "OK", "Information") | Out-Null
            $Script:Completed = $true
            $NextButton.Text = "Cerrar"
            return
        }

        Set-TapeOSProgress 100 "Listo. Reinicia el equipo y arranca desde el pendrive (F12/F11/ESC)."
        Write-TapeOSLog "Pendrive listo en $($Script:TargetDrive.DeviceID) | Origen: $($res.Provider)/$($res.BaseId)"
        Write-TapeOSLog "PERFILES aplicados: $($res.Profiles)"
        [System.Windows.Forms.MessageBox]::Show(
            "TapeOS ($($Script:Edition)) con base oficial $($res.Provider)/$($res.BaseId) quedo construido y grabado en $($Script:TargetDrive.DeviceID).`n`nReinicia el equipo y arranca desde el pendrive (F12/F11/ESC).",
            "TapeOS - Completado", "OK", "Information") | Out-Null
        $Script:Completed = $true
        $NextButton.Text = "Cerrar"
    } catch {
        Set-TapeOSProgress 0 "Error: $($_.Exception.Message)"
        Write-TapeOSLog "ERROR: $($_.Exception.Message)"
        [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, "TapeOS - Error", "OK", "Error") | Out-Null
    } finally {
        $Script:IsBusy = $false
        if ($Script:Completed) {
            $NextButton.Enabled = $true
            $PrevButton.Enabled = $false
        } else {
            $Script:UiControls | ForEach-Object { $_.Enabled = $true }
            $UsbCombo.Enabled = (-not $DownloadOnly.Checked)
            $UsbRefresh.Enabled = (-not $DownloadOnly.Checked)
            $PrevButton.Enabled = ($Script:StepIndex -gt 0)
        }
    }
}
$PrevButton.Add_Click({
    if ($Script:IsBusy -or $Script:Completed -or $Script:StepIndex -eq 0) { return }
    Set-TapeOSStep ($Script:StepIndex - 1)
})

$NextButton.Add_Click({
    if ($Script:IsBusy) { return }
    switch ($Script:StepIndex) {
        0 {
            if ($null -eq $Script:Hw) {
                [System.Windows.Forms.MessageBox]::Show("Espera a que termine el analisis de hardware.", "TapeOS", "OK", "Information") | Out-Null
                return
            }
            Set-TapeOSStep 1
        }
        1 { Invoke-TapeOSUsbRefresh; Set-TapeOSStep 2 }
        2 {
            if ((-not $DownloadOnly.Checked) -and ($null -eq $UsbCombo.SelectedItem)) {
                [System.Windows.Forms.MessageBox]::Show(
                    "Conecta y selecciona un pendrive USB o marca la casilla de solo descargar/verificar la imagen (.img).",
                    "TapeOS - Elegir medio", "OK", "Warning") | Out-Null
                return
            }
            Set-TapeOSStep 3
        }
        3 {
            if ($Script:Completed -or $NextButton.Text -eq "Cerrar") { $Form.Close(); return }
            Invoke-TapeOSPipeline
        }
    }
})

$Form.Add_FormClosing({
    param($sender, $e)
    if ($Script:IsBusy) {
        [System.Windows.Forms.MessageBox]::Show(
            "Hay una descarga o grabacion en curso. Espera a que termine para no corromper el pendrive.",
            "TapeOS - Operacion en curso", "OK", "Warning") | Out-Null
        $e.Cancel = $true
    }
})

$Form.Add_Shown({
    $Form.Cursor = "WaitCursor"
    try { Invoke-TapeOSDetection } catch { Write-TapeOSLog "ERROR deteccion: $_" } finally { $Form.Cursor = "Default" }
})

$Script:UiControls.AddRange(@($PrevButton, $NextButton, $RadioAuto, $RadioFree, $RadioIgpu, $RadioDgpu, $ProviderCombo, $TargetCombo, $DownloadOnly, $UsbCombo, $UsbRefresh, $BrowseBaseButton, $BrowseImgButton, $ClearImgButton, $DetectButton))
Set-TapeOSStep 0
$null = $Form.ShowDialog()




