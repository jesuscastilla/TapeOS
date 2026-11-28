#Requires -Version 5.1
<#
.SYNOPSIS
    Modulo de Deteccion de Hardware y Perfiles Modulares para TapeOS v2
.DESCRIPTION
    Analiza CPU (AVX2 / SSE4.2), GPUs integradas y dedicadas (Intel / AMD / NVIDIA),
    WiFi, Bluetooth, audio, pantalla tactil, chasis DMI, UEFI/BIOS, TPM y BitLocker.
    Deriva la edicion optima (free, igpu o dgpu), el recovery recomendado (moonstone R6
    por defecto en sobremesa/dgpu) y la cadena options= de perfiles del kernel.
#>

function Test-TapeOSCpuFeature {
    param([int]$FeatureCode)
    try {
        if (-not ("TapeOSCpuNative" -as [type])) {
            Add-Type -TypeDefinition @"
using System.Runtime.InteropServices;
public static class TapeOSCpuNative {
    [DllImport("kernel32.dll")]
    public static extern bool IsProcessorFeaturePresent(uint ProcessorFeature);
}
"@ -ErrorAction SilentlyContinue
        }
        return [TapeOSCpuNative]::IsProcessorFeaturePresent([uint32]$FeatureCode)
    } catch {
        # Fail-safe: sin deteccion fiable se asume que NO esta disponible
        return $false
    }
}

function Get-TapeOSHardwareReport {
    [CmdletBinding()]
    param()

    # 1. CPU & ISA
    $cpu = Get-CimInstance -ClassName Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
    $cpuName = if ($cpu -and $cpu.Name) { $cpu.Name.Trim() } else { "x86_64 Processor" }
    $cpuVendor = if ($cpu -and $cpu.Manufacturer -match 'AMD') { 'AMD' } elseif ($cpu -and $cpu.Manufacturer -match 'Intel') { 'Intel' } else { 'Generic' }

    # PF_XMMI64_INSTRUCTIONS_AVAILABLE=10, PF_SSE4_2_INSTRUCTIONS_AVAILABLE=38, PF_AVX2_INSTRUCTIONS_AVAILABLE=40
    $hasSse42 = Test-TapeOSCpuFeature -FeatureCode 38
    $hasAvx2  = Test-TapeOSCpuFeature -FeatureCode 40
    if ($cpuName -match 'Core\(TM\)2|Pentium\(R\) Dual|Athlon\(tm\) 64') {
        $hasAvx2 = $false
    }

    # 2. DMI / Chasis / Fabricante
    $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction SilentlyContinue | Select-Object -First 1
    $enc = Get-CimInstance -ClassName Win32_SystemEnclosure -ErrorAction SilentlyContinue | Select-Object -First 1
    $dmiVendor = if ($cs -and $cs.Manufacturer) { $cs.Manufacturer.Trim() } else { "" }
    $dmiModel  = if ($cs -and $cs.Model) { $cs.Model.Trim() } else { "" }
    $chassisTypes = if ($enc -and $enc.ChassisTypes) { @($enc.ChassisTypes) } else { @(3) }
    $isDesktop = $false
    foreach ($ct in $chassisTypes) {
        if (@(3, 4, 5, 6, 7, 13, 15, 16, 24) -contains [int]$ct) { $isDesktop = $true; break }
    }

    # 3. Firmware UEFI / BIOS, Secure Boot, TPM, BitLocker
    # Firmware UEFI x64 / BIOS Legacy (compatible con PS 5.1: no usa el modulo SecureBoot)
    $isUefi = $null
    try {
        $peFirmware = (Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control" -Name "PEFirmwareType" -ErrorAction SilentlyContinue).PEFirmwareType
        if ($peFirmware -eq 1) { $isUefi = $false }
        elseif ($peFirmware -eq 2) { $isUefi = $true }
    } catch { }
    if ($null -eq $isUefi) {
        try {
            $bcd = & bcdedit.exe /enum "{current}" 2>$null | Out-String
            if ($bcd -match 'winload\.efi') { $isUefi = $true }
            elseif ($bcd -match 'winload\.exe') { $isUefi = $false }
        } catch { }
    }
    if ($null -eq $isUefi) {
        try {
            $ft = (Get-ComputerInfo -Property BiosFirmwareType -ErrorAction Stop).BiosFirmwareType
            if ($ft -eq 'UEFI') { $isUefi = $true }
            elseif ($ft -eq 'Legacy') { $isUefi = $false }
        } catch { }
    }
    if ($null -eq $isUefi) { $isUefi = $true }   # valor por defecto (se avisa en el resumen)

    $secureBoot = $false
    try {
        $sb = (Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State" -Name "UEFISecureBootEnabled" -ErrorAction SilentlyContinue).UEFISecureBootEnabled
        if ($sb -eq 1) { $secureBoot = $true }
    } catch { }

    $tpmPresent = $false
    try {
        $tpm = Get-CimInstance -Namespace "Root\CIMv2\Security\MicrosoftTpm" -ClassName Win32_Tpm -ErrorAction SilentlyContinue
        if ($tpm) { $tpmPresent = $true }
    } catch { }

    $bitLockerActive = $false
    try {
        $bl = Get-CimInstance -Namespace "Root\CIMv2\Security\MicrosoftVolumeEncryption" -ClassName Win32_EncryptableVolume -ErrorAction SilentlyContinue | Where-Object { $_.ProtectionStatus -eq 1 }
        if ($bl) { $bitLockerActive = $true }
    } catch { }

    # 4. GPUs (PCI Vendor & Device IDs)
    $gpus = @()
    $hasNvidiaDgpu = $false
    $hasAmdDgpu    = $false
    $hasIntelArc   = $false
    $profiles = New-Object System.Collections.Generic.List[string]

    if ($cpuVendor -eq 'Intel') {
        if ($hasAvx2) { $profiles.Add('cpu-intel-modern') } else { $profiles.Add('cpu-intel-legacy') }
    } elseif ($cpuVendor -eq 'AMD') {
        if ($hasAvx2) { $profiles.Add('cpu-amd-zen') } else { $profiles.Add('cpu-amd-legacy') }
    }

    $vcList = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction SilentlyContinue)
    foreach ($vc in $vcList) {
        $pnp = [string]$vc.PNPDeviceID
        $vid = ""
        $did = ""
        if ($pnp -match 'VEN_([0-9A-Fa-f]{4})') { $vid = $Matches[1].ToUpper() }
        if ($pnp -match 'DEV_([0-9A-Fa-f]{4})') { $did = $Matches[1].ToUpper() }
        $vname = if ($vc.Name) { $vc.Name.Trim() } else { "GPU" }
        if ($vname -match 'Microsoft Basic|Parsec|Virtual|Remote') { continue }

        $gpus += [PSCustomObject]@{
            Name     = $vname
            VendorId = $vid
            DeviceId = $did
        }

        if ($vid -eq '10DE') {
            $hasNvidiaDgpu = $true
            if ($did -match '^(1E|1F|21|22|24|25|26|27|28|29|2B|2C)') {
                $profiles.Add('gpu-nvidia-turing-ada')
            } elseif ($did -match '^(13|14|15|16|17|1B|1C|1D)') {
                $profiles.Add('gpu-nvidia-maxwell-pascal')
            } else {
                $profiles.Add('gpu-nvidia-legacy')
            }
        } elseif ($vid -eq '1002') {
            # Clasificacion por Device ID (misma tabla que framework/runtime/load_profiles.sh),
            # con el nombre solo como refuerzo para dGPUs modernas sin ID en las tablas.
            if ($did -match '^(678|679|680|681|660|661|664|665|983|985|130|131)') {
                $hasAmdDgpu = $true
                $profiles.Add('gpu-amd-gcn-si-cik')
            } elseif ($did -match '^(688|689|68B|68C|68D|68E|68F|670|671|672|673|674|675|94|95|96|97|71)') {
                $hasAmdDgpu = $true
                $profiles.Add('gpu-amd-radeon-legacy')
            } elseif ($vname -match 'RX |R9 |R7 |Pro W|XTX|XT |GRE' -and $vname -notmatch 'Vega|Radeon\(TM\) Graphics|Renoir|Cezanne|Rembrandt|Phoenix') {
                $hasAmdDgpu = $true
                $profiles.Add('gpu-amd-dgpu-modern')
            } else {
                $profiles.Add('gpu-amd-igpu')
            }
        } elseif ($vid -eq '8086') {
            if ($did -match '^(569|56A|56B|E20|E21)') {
                $hasIntelArc = $true
                $profiles.Add('gpu-intel-arc-dgpu')
            } elseif ($did -match '^(7D|64|E2|B0|A78)') {
                $profiles.Add('gpu-intel-xe')
            } elseif ($did -match '^(01|04|0A|0C|0D|16|0F|22)') {
                $profiles.Add('gpu-intel-i915-legacy')
            } else {
                $profiles.Add('gpu-intel-i915-gen9plus')
            }
        }
    }
    if (($hasNvidiaDgpu -or $hasAmdDgpu) -and ($gpus | Where-Object { $_.VendorId -eq '8086' }) -and (-not $isDesktop)) {
        $profiles.Add('gpu-hybrid-optimus')
    }

    # 5. Almacenamiento (derivado de los controladores presentes, nunca fijo)
    $storPnP = @(Get-PnpDevice -Class SCSIAdapter -PresentOnly -ErrorAction SilentlyContinue) +
               @(Get-PnpDevice -Class HDC -PresentOnly -ErrorAction SilentlyContinue) +
               @(Get-PnpDevice -Class SDHost -PresentOnly -ErrorAction SilentlyContinue)
    $storText = ($storPnP | ForEach-Object { "$($_.FriendlyName) $($_.InstanceId)" }) -join ' '
    if ($storText -match 'NVMe|NVM Express|stornvme|VMD') { $profiles.Add('storage-nvme-vmd') }
    if ($storText -match 'SATA|AHCI|storahci') { $profiles.Add('storage-sata-ahci') }
    if ($storText -match 'SD Host|SDHCI|eMMC|UFS|CardReader|rtsx|BayHub') { $profiles.Add('storage-emmc-ufs-cardreader') }
    if ((-not $isUefi) -or $storText -match 'IDE|PATA|atapi') { $profiles.Add('storage-legacy-ide-pata') }
    $profiles.Add('storage-filesystems')

    # 6. Red (WiFi, Ethernet y Bluetooth)
    $wifiList = @()
    $btList   = @()
    $netDevs  = @(Get-PnpDevice -Class Net -PresentOnly -ErrorAction SilentlyContinue)
    foreach ($nd in $netDevs) {
        $nm = [string]$nd.FriendlyName
        $id = [string]$nd.InstanceId
        if ($nm -match 'Wi-Fi|Wireless|802\.11|WLAN|Centrino|FastConnect|RZ6|MT79|Killer\(R\) Wi-Fi') {
            $wifiList += [PSCustomObject]@{ Name = $nm; InstanceId = $id }
            if ($id -match 'VEN_17CB&DEV_1107' -or $id -match 'VEN_0489&DEV_E10A' -or $nm -match 'FastConnect 7800|WCN785|QCNCM865|Wi-Fi 7') {
                $profiles.Add('wifi-qualcomm-ath12k'); $profiles.Add('bt-qualcomm')
            } elseif ($id -match 'VEN_17CB' -or $nm -match 'WCN685|QCA639|FastConnect 6') {
                $profiles.Add('wifi-qualcomm-ath11k'); $profiles.Add('bt-qualcomm')
            } elseif ($id -match 'VEN_168C') {
                if ($nm -match 'QCA9377|QCA6174') { $profiles.Add('wifi-qualcomm-ath10k') } else { $profiles.Add('wifi-atheros-legacy') }
                $profiles.Add('bt-qualcomm')
            } elseif ($id -match 'VEN_8086') {
                if ($nm -match 'BE20|AX2|AX1|Wi-Fi 6|Wi-Fi 7') { $profiles.Add('wifi-intel-ax-be') }
                elseif ($nm -match 'AC |Dual Band|726|826|926|956|316') { $profiles.Add('wifi-intel-ac-n') }
                else { $profiles.Add('wifi-intel-legacy') }
                $profiles.Add('bt-intel')
            } elseif ($id -match 'VEN_14C3' -or $nm -match 'MT79|RZ6') {
                $profiles.Add('wifi-mediatek-mt792x'); $profiles.Add('bt-mediatek')
            } elseif ($id -match 'VEN_10EC') {
                if ($nm -match '885|892') { $profiles.Add('wifi-realtek-rtw89') }
                elseif ($nm -match '8821C|8822|8723D') { $profiles.Add('wifi-realtek-rtw88') }
                else { $profiles.Add('wifi-realtek-legacy') }
                $profiles.Add('bt-realtek')
            } elseif ($id -match 'VEN_14E4') {
                $profiles.Add('wifi-broadcom'); $profiles.Add('bt-broadcom-apple')
            }
        } elseif ($id -match 'VEN_10EC') {
            $profiles.Add('net-realtek')
        } elseif ($id -match 'VEN_8086') {
            $profiles.Add('net-intel')
        }
    }

    $btPnp = @(Get-PnpDevice -Class Bluetooth -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.FriendlyName -notmatch 'Enumerator|Service|Protocol|RFCOMM|Transport' })
    foreach ($bd in $btPnp) {
        $btList += [PSCustomObject]@{ Name = [string]$bd.FriendlyName; InstanceId = [string]$bd.InstanceId }
    }

    # 7. Audio y Entrada / Plataforma
    $audioList = @()
    $audPnp = @(Get-PnpDevice -Class Media -PresentOnly -ErrorAction SilentlyContinue)
    foreach ($ad in $audPnp) {
        $audioList += [PSCustomObject]@{ Name = [string]$ad.FriendlyName }
    }
    if ($cpuVendor -eq 'AMD') { $profiles.Add('audio-amd-acp') }
    else { $profiles.Add('audio-intel-hda'); $profiles.Add('audio-intel-sof-soundwire') }

    $touchList = @()
    $hidTouch = @(Get-PnpDevice -Class HIDClass -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.FriendlyName -match 'touch screen|pantalla t|touchscreen' })
    foreach ($td in $hidTouch) {
        $touchList += [PSCustomObject]@{ Name = [string]$td.FriendlyName }
        $profiles.Add('input-touchscreen-2in1')
    }
    $profiles.Add('input-touchpad-i2c-rmi')

    if ($isDesktop) {
        $profiles.Add('platform-desktop-pc')
        $profiles.Add('input-gaming-peripherals')
        $profiles.Add('audio-usb-dac')
    }
    if ($dmiVendor -match 'Sony|VAIO|TOSHIBA|Dynabook|FUJITSU') { $profiles.Add('platform-sony-vaio-legacy') }
    elseif ($dmiVendor -match 'Lenovo') { $profiles.Add('platform-lenovo-thinkpad') }
    elseif ($dmiVendor -match 'Dell|Alienware') { $profiles.Add('platform-dell-alienware') }
    elseif ($dmiVendor -match 'HP|Hewlett') { $profiles.Add('platform-hp-omen') }
    elseif ($dmiVendor -match 'ASUS') { $profiles.Add('platform-asus-rog') }
    elseif ($dmiVendor -match 'Acer|MSI|Micro-Star') { $profiles.Add('platform-acer-msi') }
    elseif ($dmiVendor -match 'Microsoft|Surface|Apple|Framework') { $profiles.Add('platform-surface-apple-handheld') }

    $uniqueProfiles = @($profiles | Select-Object -Unique)

    # 8. Seleccionar edicion y recovery recomendados
    $hasDedicatedGpu = ($hasNvidiaDgpu -or $hasAmdDgpu -or $hasIntelArc)
    # Las tres ediciones arrancan tanto en UEFI x64 como en MBR Legacy:
    # la recomendacion depende de CPU y GPU, no del firmware.
    $recEdition = "igpu"
    if (-not $hasAvx2) {
        $recEdition = "free"
    } elseif ($hasDedicatedGpu -or $isDesktop) {
        $recEdition = "dgpu"
    }

    # Recovery por defecto: moonstone (R6) en sobremesa/dgpu/genericos; por fabricante en portatiles igpu
    $recRecovery = "moonstone"
    if ($recEdition -eq "igpu") {
        if ($dmiVendor -match 'Lenovo') { $recRecovery = "ruby" }
        elseif ($dmiVendor -match 'ASUS') { $recRecovery = "lapis" }
        elseif ($dmiVendor -match 'Dell') { $recRecovery = "mica" }
        elseif ($dmiVendor -match 'HP|Hewlett') { $recRecovery = "quartz" }
    }

    return [PSCustomObject]@{
        CPU = [PSCustomObject]@{
            Name         = $cpuName
            Manufacturer = $cpuVendor
            HasAVX2      = $hasAvx2
            HasSSE42     = $hasSse42
        }
        DMI = [PSCustomObject]@{
            Vendor    = $dmiVendor
            Model     = $dmiModel
            IsDesktop = $isDesktop
        }
        Firmware = [PSCustomObject]@{
            Type         = if ($isUefi) { "UEFI x64" } else { "BIOS MBR Legacy" }
            IsLegacyBIOS = (-not $isUefi)
            DiskLayout   = if ($isUefi) { "GPT" } else { "MBR" }
            SecureBoot   = $secureBoot
            TpmPresent   = $tpmPresent
        }
        Security = [PSCustomObject]@{
            BitLockerActive = $bitLockerActive
        }
        GPU         = $gpus
        Network     = [PSCustomObject]@{ WiFi = $wifiList; Bluetooth = $btList }
        Audio       = $audioList
        Touchscreen = $touchList
        Profiles    = $uniqueProfiles
        OptionsCsv  = ($uniqueProfiles -join ",")
        Recommendations = [PSCustomObject]@{
            Edition          = $recEdition
            RecoveryCodename = $recRecovery
            KernelRelease    = "6.18.21-tapeos-$recEdition"
        }
    }
}

Export-ModuleMember -Function Get-TapeOSHardwareReport
