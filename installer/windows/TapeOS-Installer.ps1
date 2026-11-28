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
$RepoRoot = try { [System.IO.Path]::GetFullPath((Join-Path $Here "..\..")) } catch { $Here }
$ModuleDir = Join-Path $Here "modules"
$Script:Version = "2.0.0-alpha.3"

$moduleProbes = @(
    @{ Name = "HardwareDetector"; Probe = "Get-TapeOSHardwareReport" },
    @{ Name = "BaseDownloader";   Probe = "Start-TapeOSDownload" },
    @{ Name = "ImagePatcher";     Probe = "Find-TapeOSLocalImage" },
    @{ Name = "BootManager";      Probe = "New-TapeOSGrubConfig" },
    @{ Name = "UsbFlasher";       Probe = "Start-TapeOSUsbFlash" },
    @{ Name = "InstallerCore";    Probe = "Resolve-TapeOSEdition" }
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
$Script:ImagePath = $null
$Script:CustomImagePath = ""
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
# ---------- Panel 2: Edicion ----------
$P2 = New-Object System.Windows.Forms.Panel
$P2.Location = New-Object System.Drawing.Point(20, 160)
$P2.Size = New-Object System.Drawing.Size(960, 460)
$P2.Anchor = $AnchorAll
$P2.Visible = $false
$Form.Controls.Add($P2)

$RadioAuto = New-Object System.Windows.Forms.RadioButton
$RadioAuto.Text = "Automatica (recomendada segun el hardware detectado)"
$RadioAuto.Location = New-Object System.Drawing.Point(0, 10)
$RadioAuto.Size = New-Object System.Drawing.Size(940, 28)
$RadioAuto.Anchor = $AnchorTopLeftRight
$RadioAuto.Checked = $true
$P2.Controls.Add($RadioAuto)

$RadioFree = New-Object System.Windows.Forms.RadioButton
$RadioFree.Text = "TapeOS Free - sin Google (Bliss OS / Android-x86, MBR Legacy + UEFI)"
$RadioFree.Location = New-Object System.Drawing.Point(0, 45)
$RadioFree.Size = New-Object System.Drawing.Size(940, 28)
$RadioFree.Anchor = $AnchorTopLeftRight
$P2.Controls.Add($RadioFree)

$RadioIgpu = New-Object System.Windows.Forms.RadioButton
$RadioIgpu.Text = "TapeOS Integrada - graficos integrados Intel/AMD (multi-recovery oficial)"
$RadioIgpu.Location = New-Object System.Drawing.Point(0, 80)
$RadioIgpu.Size = New-Object System.Drawing.Size(940, 28)
$RadioIgpu.Anchor = $AnchorTopLeftRight
$P2.Controls.Add($RadioIgpu)

$RadioDgpu = New-Object System.Windows.Forms.RadioButton
$RadioDgpu.Text = "TapeOS Dedicada - NVIDIA NVK / AMD RADV / Intel Arc (recovery moonstone R6)"
$RadioDgpu.Location = New-Object System.Drawing.Point(0, 115)
$RadioDgpu.Size = New-Object System.Drawing.Size(940, 28)
$RadioDgpu.Anchor = $AnchorTopLeftRight
$P2.Controls.Add($RadioDgpu)

$EditionNote = New-Object System.Windows.Forms.Label
$EditionNote.Location = New-Object System.Drawing.Point(20, 160)
$EditionNote.Size = New-Object System.Drawing.Size(930, 120)
$EditionNote.Anchor = $AnchorTopLeftRight
$EditionNote.ForeColor = [System.Drawing.Color]::FromArgb(90, 90, 90)
$P2.Controls.Add($EditionNote)

$EditionWarn = New-Object System.Windows.Forms.Label
$EditionWarn.Location = New-Object System.Drawing.Point(20, 290)
$EditionWarn.Size = New-Object System.Drawing.Size(930, 60)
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
$UsbLabel.Text = "Pendrive USB de destino (se borrara por completo):"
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
$DownloadOnly.Text = "Solo descargar / verificar la imagen (.img) sin grabar en pendrive"
$DownloadOnly.Location = New-Object System.Drawing.Point(0, 80)
$DownloadOnly.Size = New-Object System.Drawing.Size(950, 26)
$DownloadOnly.Anchor = $AnchorTopLeftRight
$DownloadOnly.Add_CheckedChanged({
    $UsbCombo.Enabled = (-not $DownloadOnly.Checked)
    $UsbRefresh.Enabled = (-not $DownloadOnly.Checked)
})
$P3.Controls.Add($DownloadOnly)

$BrowseImgButton = New-Object System.Windows.Forms.Button
$BrowseImgButton.Text = "Elegir .img local ..."
$BrowseImgButton.Location = New-Object System.Drawing.Point(0, 118)
$BrowseImgButton.Size = New-Object System.Drawing.Size(180, 30)
$BrowseImgButton.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title = "Seleccionar imagen TapeOS (.img)"
    $dlg.Filter = "Imagenes de disco (*.img)|*.img|Todos los archivos (*.*)|*.*"
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $Script:CustomImagePath = $dlg.FileName
        $ImageLabel.Text = "Imagen seleccionada manualmente: $($Script:CustomImagePath)"
    }
})
$P3.Controls.Add($BrowseImgButton)

$ClearImgButton = New-Object System.Windows.Forms.Button
$ClearImgButton.Text = "Usar automatica"
$ClearImgButton.Location = New-Object System.Drawing.Point(190, 118)
$ClearImgButton.Size = New-Object System.Drawing.Size(140, 30)
$ClearImgButton.Add_Click({
    $Script:CustomImagePath = ""
    $ImageLabel.Text = "Imagen: automatica (local en dist/ o catalogo remoto)"
})
$P3.Controls.Add($ClearImgButton)

$ImageLabel = New-Object System.Windows.Forms.Label
$ImageLabel.Text = "Imagen: automatica (local en dist/ o catalogo remoto)"
$ImageLabel.Location = New-Object System.Drawing.Point(0, 158)
$ImageLabel.Size = New-Object System.Drawing.Size(950, 60)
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
    "Paso 2 de 4 - Elegir la edicion",
    "Paso 3 de 4 - Elegir el medio",
    "Paso 4 de 4 - Descargar y grabar"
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
        $NextButton.Text = if ($DownloadOnly.Checked) { "Localizar / Descargar" } else { "Descargar, Parchear y Grabar" }
        $NextButton.Size = New-Object System.Drawing.Size(210, 34)
        $NextButton.Location = New-Object System.Drawing.Point(($Form.ClientSize.Width - 230), ($Form.ClientSize.Height - 80))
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
    $DetectText.Text += "`r`n`r`nPerfiles de hardware detectados ($($h.Profiles.Count)):"
    foreach ($pr in $h.Profiles) { $DetectText.Text += "`r`n  - $pr" }
    $DetectText.Text += "`r`n`r`nEdicion recomendada: $($h.Recommendations.Edition) (recovery: $($h.Recommendations.RecoveryCodename))"
    $EditionNote.Text = "Con el hardware detectado se recomienda la edicion $($h.Recommendations.Edition).`r`nPuedes elegir otra manualmente; las tres ediciones arrancan tanto en UEFI x64 como en MBR Legacy."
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
        Write-TapeOSLog "Edicion elegida: $($Script:Edition)"

        Set-TapeOSProgress 5 "Localizando la imagen ..."
        $Script:ImagePath = Resolve-TapeOSImagePath -Edition $Script:Edition -RepoRoot $RepoRoot -CustomImagePath $Script:CustomImagePath `
            -ProgressCallback { param($pct, $recv, $tot) Set-TapeOSProgress ([math]::Max(10, [int]($pct * 0.7))) ("Descargando imagen: $([math]::Round($recv / 1MB, 0)) MB") }
        $ImageLabel.Text = "Imagen: $($Script:ImagePath)"
        Write-TapeOSLog "Imagen lista: $($Script:ImagePath)"

        if ($Script:DownloadOnly) {
            Set-TapeOSProgress 100 "Imagen lista (no se graba en ningun pendrive)"
            Write-TapeOSLog "Modo solo descarga: la imagen queda en $($Script:ImagePath)"
            [System.Windows.Forms.MessageBox]::Show("Imagen lista:`n$($Script:ImagePath)", "TapeOS", "OK", "Information") | Out-Null
            $Script:Completed = $true
            $NextButton.Text = "Cerrar"
            return
        }

        Set-TapeOSProgress 75 "Grabando en $($Script:TargetDrive.DeviceID) ..."
        $res = Invoke-TapeOSFlashAndConfigure -ImagePath $Script:ImagePath -PhysicalDriveId $Script:TargetDrive.DeviceID `
            -Edition $Script:Edition -OptionsCsv $Script:Hw.OptionsCsv -Profiles $Script:Hw.Profiles `
            -ProgressCallback { param($pct, $speed, $recv, $tot) Set-TapeOSProgress ([int](75 + $pct * 0.25)) ("Grabando: $pct % ($speed MB/s)") }
        Write-TapeOSLog "Grabacion completada en $($Script:TargetDrive.DeviceID)"

        Set-TapeOSProgress 100 "Listo. Reinicia el equipo y arranca desde el pendrive (F12/F11/ESC)."
        if ($res.BootConfig) {
            Write-TapeOSLog "PERFILES aplicados: $($res.BootConfig.Profiles)"
        }
        [System.Windows.Forms.MessageBox]::Show(
            "TapeOS $($Script:Edition) quedo grabado y configurado en $($Script:TargetDrive.DeviceID).`n`nReinicia el equipo y arranca desde el pendrive (F12/F11/ESC).",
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

$Script:UiControls.AddRange(@($PrevButton, $NextButton, $RadioAuto, $RadioFree, $RadioIgpu, $RadioDgpu, $DownloadOnly, $UsbCombo, $UsbRefresh, $BrowseImgButton, $ClearImgButton, $DetectButton))
Set-TapeOSStep 0
$null = $Form.ShowDialog()




