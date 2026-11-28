#Requires -Version 5.1
# TapeOS-Installer.ps1 - Interfaz grafica del instalador / grabador de TapeOS.
# Windows Forms, PowerShell 5.1, sin WSL, solo espanol, sin emojis.
$ErrorActionPreference = "Stop"

$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$Assets = Join-Path (Split-Path -Parent $Here) "assets"
$ModuleDir = Join-Path $Here "modules"
$Script:Version = "2.0.0-alpha.3"

foreach ($m in @("InstallerCore", "HardwareDetector", "BaseDownloader", "ImagePatcher", "BootManager", "UsbFlasher")) {
    $p = Join-Path $ModuleDir "$m.psm1"
    if (Test-Path -LiteralPath $p) { Import-Module $p -Force }
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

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
$Script:TargetDrive = $null
$Script:DownloadOnly = $false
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

$StepLabel = New-Object System.Windows.Forms.Label
$StepLabel.Location = New-Object System.Drawing.Point(20, 122)
$StepLabel.Size = New-Object System.Drawing.Size(960, 30)
$StepLabel.Font = New-Object System.Drawing.Font("Segoe UI", 13, [System.Drawing.FontStyle]::Bold)
$StepLabel.ForeColor = [System.Drawing.Color]::FromArgb(0, 90, 60)
$Form.Controls.Add($StepLabel)

# ---------- Panel 1: Deteccion ----------
$P1 = New-Object System.Windows.Forms.Panel
$P1.Location = New-Object System.Drawing.Point(20, 160)
$P1.Size = New-Object System.Drawing.Size(960, 440)
$Form.Controls.Add($P1)

$DetectText = New-Object System.Windows.Forms.Label
$DetectText.Location = New-Object System.Drawing.Point(0, 0)
$DetectText.Size = New-Object System.Drawing.Size(950, 400)
$DetectText.Font = New-Object System.Drawing.Font("Consolas", 9.5)
$P1.Controls.Add($DetectText)

$DetectButton = New-Object System.Windows.Forms.Button
$DetectButton.Text = "Volver a analizar el hardware"
$DetectButton.Location = New-Object System.Drawing.Point(0, 405)
$DetectButton.Size = New-Object System.Drawing.Size(220, 30)
$DetectButton.Add_Click({ $Form.Cursor = "WaitCursor"; try { Invoke-TapeOSDetection } catch { Write-TapeOSLog "ERROR deteccion: $_" } finally { $Form.Cursor = "Default" } })
$P1.Controls.Add($DetectButton)
# ---------- Panel 2: Edicion ----------
$P2 = New-Object System.Windows.Forms.Panel
$P2.Location = New-Object System.Drawing.Point(20, 160)
$P2.Size = New-Object System.Drawing.Size(960, 440)
$P2.Visible = $false
$Form.Controls.Add($P2)

$RadioAuto = New-Object System.Windows.Forms.RadioButton
$RadioAuto.Text = "Automatica (recomendada segun el hardware detectado)"
$RadioAuto.Location = New-Object System.Drawing.Point(0, 10)
$RadioAuto.Size = New-Object System.Drawing.Size(900, 28)
$RadioAuto.Checked = $true
$P2.Controls.Add($RadioAuto)

$RadioFree = New-Object System.Windows.Forms.RadioButton
$RadioFree.Text = "TapeOS Free - sin Google (Bliss OS / Android-x86, MBR Legacy + UEFI)"
$RadioFree.Location = New-Object System.Drawing.Point(0, 45)
$RadioFree.Size = New-Object System.Drawing.Size(900, 28)
$P2.Controls.Add($RadioFree)

$RadioIgpu = New-Object System.Windows.Forms.RadioButton
$RadioIgpu.Text = "TapeOS Integrada - graficos integrados Intel/AMD (multi-recovery oficial)"
$RadioIgpu.Location = New-Object System.Drawing.Point(0, 80)
$RadioIgpu.Size = New-Object System.Drawing.Size(900, 28)
$P2.Controls.Add($RadioIgpu)

$RadioDgpu = New-Object System.Windows.Forms.RadioButton
$RadioDgpu.Text = "TapeOS Dedicada - NVIDIA NVK / AMD RADV / Intel Arc (recovery moonstone R6)"
$RadioDgpu.Location = New-Object System.Drawing.Point(0, 115)
$RadioDgpu.Size = New-Object System.Drawing.Size(900, 28)
$P2.Controls.Add($RadioDgpu)

$EditionNote = New-Object System.Windows.Forms.Label
$EditionNote.Location = New-Object System.Drawing.Point(20, 160)
$EditionNote.Size = New-Object System.Drawing.Size(930, 120)
$EditionNote.ForeColor = [System.Drawing.Color]::FromArgb(90, 90, 90)
$P2.Controls.Add($EditionNote)

$EditionWarn = New-Object System.Windows.Forms.Label
$EditionWarn.Location = New-Object System.Drawing.Point(20, 290)
$EditionWarn.Size = New-Object System.Drawing.Size(930, 60)
$EditionWarn.ForeColor = [System.Drawing.Color]::FromArgb(180, 120, 0)
$P2.Controls.Add($EditionWarn)
# ---------- Panel 3: Medio ----------
$P3 = New-Object System.Windows.Forms.Panel
$P3.Location = New-Object System.Drawing.Point(20, 160)
$P3.Size = New-Object System.Drawing.Size(960, 440)
$P3.Visible = $false
$Form.Controls.Add($P3)

$UsbLabel = New-Object System.Windows.Forms.Label
$UsbLabel.Text = "Pendrive USB de destino (se borrara por completo):"
$UsbLabel.Location = New-Object System.Drawing.Point(0, 10)
$UsbLabel.Size = New-Object System.Drawing.Size(950, 24)
$P3.Controls.Add($UsbLabel)

$UsbCombo = New-Object System.Windows.Forms.ComboBox
$UsbCombo.Location = New-Object System.Drawing.Point(0, 36)
$UsbCombo.Size = New-Object System.Drawing.Size(780, 26)
$UsbCombo.DropDownStyle = "DropDownList"
$P3.Controls.Add($UsbCombo)

$UsbRefresh = New-Object System.Windows.Forms.Button
$UsbRefresh.Text = "Buscar pendrives"
$UsbRefresh.Location = New-Object System.Drawing.Point(790, 34)
$UsbRefresh.Size = New-Object System.Drawing.Size(150, 30)
$UsbRefresh.Add_Click({ $Form.Cursor = "WaitCursor"; try { Invoke-TapeOSUsbRefresh } catch { Write-TapeOSLog "ERROR: $_" } finally { $Form.Cursor = "Default" } })
$P3.Controls.Add($UsbRefresh)

$DownloadOnly = New-Object System.Windows.Forms.CheckBox
$DownloadOnly.Text = "Solo descargar / usar la imagen (.img) sin grabar en pendrive"
$DownloadOnly.Location = New-Object System.Drawing.Point(0, 80)
$DownloadOnly.Size = New-Object System.Drawing.Size(950, 26)
$P3.Controls.Add($DownloadOnly)

$ImageLabel = New-Object System.Windows.Forms.Label
$ImageLabel.Text = "Imagen: (se buscara al continuar)"
$ImageLabel.Location = New-Object System.Drawing.Point(0, 120)
$ImageLabel.Size = New-Object System.Drawing.Size(950, 60)
$ImageLabel.ForeColor = [System.Drawing.Color]::FromArgb(90, 90, 90)
$P3.Controls.Add($ImageLabel)

# ---------- Panel 4: Ejecucion ----------
$P4 = New-Object System.Windows.Forms.Panel
$P4.Location = New-Object System.Drawing.Point(20, 160)
$P4.Size = New-Object System.Drawing.Size(960, 440)
$P4.Visible = $false
$Form.Controls.Add($P4)

$Script:ProgressBar = New-Object System.Windows.Forms.ProgressBar
$Script:ProgressBar.Location = New-Object System.Drawing.Point(0, 10)
$Script:ProgressBar.Size = New-Object System.Drawing.Size(950, 26)
$P4.Controls.Add($Script:ProgressBar)

$Script:ProgressLabel = New-Object System.Windows.Forms.Label
$Script:ProgressLabel.Text = "Preparado"
$Script:ProgressLabel.Location = New-Object System.Drawing.Point(0, 42)
$Script:ProgressLabel.Size = New-Object System.Drawing.Size(950, 24)
$P4.Controls.Add($Script:ProgressLabel)

$Script:LogBox = New-Object System.Windows.Forms.TextBox
$Script:LogBox.Multiline = $true
$Script:LogBox.ReadOnly = $true
$Script:LogBox.ScrollBars = "Vertical"
$Script:LogBox.Location = New-Object System.Drawing.Point(0, 72)
$Script:LogBox.Size = New-Object System.Drawing.Size(950, 300)
$Script:LogBox.Font = New-Object System.Drawing.Font("Consolas", 9)
$P4.Controls.Add($Script:LogBox)

# ---------- Navegacion ----------
$PrevButton = New-Object System.Windows.Forms.Button
$PrevButton.Text = "Anterior"
$PrevButton.Location = New-Object System.Drawing.Point(20, 640)
$PrevButton.Size = New-Object System.Drawing.Size(150, 34)
$Form.Controls.Add($PrevButton)

$NextButton = New-Object System.Windows.Forms.Button
$NextButton.Text = "Siguiente"
$NextButton.Location = New-Object System.Drawing.Point(830, 640)
$NextButton.Size = New-Object System.Drawing.Size(150, 34)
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
    if ($Index -eq 3) { $NextButton.Text = "Descargar, Parchear y Grabar" }
    else { $NextButton.Text = "Siguiente" }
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
    try {
        $Script:UiControls | ForEach-Object { $_.Enabled = $false }
        $Script:Edition = Resolve-TapeOSEdition -Preference (Resolve-TapeOSUiEdition) -Hardware $Script:Hw
        $Script:DownloadOnly = $DownloadOnly.Checked
        Write-TapeOSLog "Edicion elegida: $($Script:Edition)"

        Set-TapeOSProgress 5 "Localizando la imagen ..."
        $Script:ImagePath = Resolve-TapeOSImagePath -Edition $Script:Edition -RepoRoot (Split-Path -Parent (Split-Path -Parent $Here)) `
            -ProgressCallback { param($pct, $recv, $tot) Set-TapeOSProgress ([math]::Max(10, [int]($pct * 0.7))) ("Descargando imagen: $([math]::Round($recv / 1MB, 0)) MB") }
        $ImageLabel.Text = "Imagen: $($Script:ImagePath)"
        Write-TapeOSLog "Imagen lista: $($Script:ImagePath)"

        if ($Script:DownloadOnly) {
            Set-TapeOSProgress 100 "Imagen lista (no se graba en ningun pendrive)"
            Write-TapeOSLog "Modo solo descarga: la imagen queda en $($Script:ImagePath)"
            [System.Windows.Forms.MessageBox]::Show("Imagen lista:`n$($Script:ImagePath)", "TapeOS", "OK", "Information") | Out-Null
            $NextButton.Text = "Cerrar"
            return
        }

        if ($UsbCombo.SelectedItem -eq $null) {
            throw "Selecciona un pendrive USB de destino (Paso 3)."
        }
        $Script:TargetDrive = $UsbCombo.SelectedItem

        Set-TapeOSProgress 75 "Grabando en $($Script:TargetDrive.DeviceID) ..."
        $res = Invoke-TapeOSFlashAndConfigure -ImagePath $Script:ImagePath -PhysicalDriveId $Script:TargetDrive.DeviceID `
            -Edition $Script:Edition -OptionsCsv $Script:Hw.OptionsCsv -Profiles $Script:Hw.Profiles `
            -ProgressCallback { param($pct, $speed, $recv, $tot) Set-TapeOSProgress ([int](75 + $pct * 0.25)) ("Grabando: $pct % ($speed MB/s)") }
        Write-TapeOSLog "Grabacion completada en $($Script:TargetDrive.DeviceID)"

        Set-TapeOSProgress 100 "Listo. Reinicia el equipo y arranca desde el pendrive (F12/F11/ESC)."
        Write-TapeOSLog "PERFILES aplicados: $($res.BootConfig.Profiles)"
        [System.Windows.Forms.MessageBox]::Show(
            "TapeOS $($Script:Edition) quedo grabado y configurado en $($Script:TargetDrive.DeviceID).`n`nReinicia el equipo y arranca desde el pendrive (F12/F11/ESC).",
            "TapeOS - Completado", "OK", "Information") | Out-Null
        $NextButton.Text = "Cerrar"
    } catch {
        Set-TapeOSProgress 0 "Error: $($_.Exception.Message)"
        Write-TapeOSLog "ERROR: $($_.Exception.Message)"
        [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, "TapeOS - Error", "OK", "Error") | Out-Null
    } finally {
        $Script:UiControls | ForEach-Object { $_.Enabled = $true }
    }
}
$PrevButton.Add_Click({
    if ($Script:StepIndex -eq 0) { return }
    Set-TapeOSStep ($Script:StepIndex - 1)
})

$NextButton.Add_Click({
    switch ($Script:StepIndex) {
        0 {
            if ($null -eq $Script:Hw) {
                [System.Windows.Forms.MessageBox]::Show("Espera a que termine el analisis de hardware.", "TapeOS", "OK", "Information") | Out-Null
                return
            }
            Set-TapeOSStep 1
        }
        1 { Invoke-TapeOSUsbRefresh; Set-TapeOSStep 2 }
        2 { Set-TapeOSStep 3 }
        3 {
            if ($NextButton.Text -eq "Cerrar") { $Form.Close(); return }
            Invoke-TapeOSPipeline
        }
    }
})

$Form.Add_Shown({
    $Form.Cursor = "WaitCursor"
    try { Invoke-TapeOSDetection } catch { Write-TapeOSLog "ERROR deteccion: $_" } finally { $Form.Cursor = "Default" }
})

$Script:UiControls.AddRange(@($PrevButton, $NextButton, $RadioAuto, $RadioFree, $RadioIgpu, $RadioDgpu, $DownloadOnly, $UsbCombo, $UsbRefresh, $DetectButton))
Set-TapeOSStep 0
$null = $Form.ShowDialog()




