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

function Get-TapeOSWiFiAdapterInfo {
    param(
        [string]$FriendlyName,
        [string]$InstanceId,
        [string]$Status = "OK"
    )
    $nm = [string]$FriendlyName
    $id = [string]$InstanceId
    $vid = ""
    $did = ""
    if ($id -match 'VEN_([0-9A-Fa-f]{4})') { $vid = $Matches[1].ToUpper() }
    elseif ($id -match 'VID_([0-9A-Fa-f]{4})') { $vid = $Matches[1].ToUpper() }
    if ($id -match 'DEV_([0-9A-Fa-f]{4})') { $did = $Matches[1].ToUpper() }
    elseif ($id -match 'PID_([0-9A-Fa-f]{4})') { $did = $Matches[1].ToUpper() }

    $prof = ""
    $btProf = ""
    $drvFamily = "generic"
    $drvMods = @()
    $gen = "Wi-Fi"
    $score = 40

    if ($id -match 'VEN_17CB&DEV_1107' -or $id -match 'VID_0489&PID_E10A' -or $nm -match 'FastConnect 7800|WCN785|QCNCM865') {
        $prof = 'wifi-qualcomm-ath12k'; $btProf = 'bt-qualcomm'
        $drvFamily = 'ath12k'; $drvMods = @('ath12k')
        $gen = 'Wi-Fi 7'; $score = 75
    } elseif ($vid -eq '8086' -and ($did -match '^(272B|A840|7740|7F70|E340|E440)' -or $nm -match 'BE20|Wi-Fi 7')) {
        $prof = 'wifi-intel-ax-be'; $btProf = 'bt-intel'
        $drvFamily = 'iwlwifi'; $drvMods = @('iwlwifi', 'iwlmvm', 'iwlmld', 'iwldvm', 'btintel_pcie')
        $gen = 'Wi-Fi 7'; $score = 74
    } elseif (($vid -eq '14C3' -and $did -match '^(7925|0717)') -or $nm -match 'MT7925|RZ717|Filogic 380') {
        $prof = 'wifi-mediatek-mt792x'; $btProf = 'bt-mediatek'
        $drvFamily = 'mt792x'; $drvMods = @('mt7925e', 'mt7925u', 'mt7925_common', 'mt7921e', 'mt7921u', 'mt7921s', 'mt7921_common', 'mt792x_lib', 'mt792x_usb')
        $gen = 'Wi-Fi 7'; $score = 73
    } elseif (($vid -eq '10EC' -and $did -match '^8922') -or $nm -match '8922') {
        $prof = 'wifi-realtek-rtw89'; $btProf = 'bt-realtek'
        $drvFamily = 'rtw89'; $drvMods = @('rtw89_8922ae', 'rtw89_8922a', 'rtw89_pci', 'rtw89_usb', 'rtw89_core')
        $gen = 'Wi-Fi 7'; $score = 72
    } elseif ($vid -eq '17CB' -and ($did -eq '1103' -or $nm -match 'WCN685|FastConnect 6900|FastConnect 6700')) {
        $prof = 'wifi-qualcomm-ath11k'; $btProf = 'bt-qualcomm'
        $drvFamily = 'ath11k'; $drvMods = @('ath11k_pci', 'ath11k')
        $gen = 'Wi-Fi 6E'; $score = 66
    } elseif ($vid -eq '8086' -and ($did -match '^(2725|51F0|51F1|54F0|7A70|7AF0)' -or $nm -match 'AX210|AX211|AX411|Wi-Fi 6E')) {
        $prof = 'wifi-intel-ax-be'; $btProf = 'bt-intel'
        $drvFamily = 'iwlwifi'; $drvMods = @('iwlwifi', 'iwlmvm', 'iwlmld', 'iwldvm', 'btintel_pcie')
        $gen = 'Wi-Fi 6E'; $score = 65
    } elseif (($vid -eq '14C3' -and $did -match '^(7922|0616)') -or $nm -match 'MT7922|RZ616') {
        $prof = 'wifi-mediatek-mt792x'; $btProf = 'bt-mediatek'
        $drvFamily = 'mt792x'; $drvMods = @('mt7921e', 'mt7921u', 'mt7921s', 'mt7921_common', 'mt7925e', 'mt7925u', 'mt7925_common', 'mt792x_lib', 'mt792x_usb')
        $gen = 'Wi-Fi 6E'; $score = 64
    } elseif (($vid -eq '10EC' -and $did -match '^C852') -or $nm -match '8852CE') {
        $prof = 'wifi-realtek-rtw89'; $btProf = 'bt-realtek'
        $drvFamily = 'rtw89'; $drvMods = @('rtw89_8852ce', 'rtw89_8852c', 'rtw89_pci', 'rtw89_usb', 'rtw89_core')
        $gen = 'Wi-Fi 6E'; $score = 63
    } elseif ($vid -eq '17CB' -or $nm -match 'QCA639|FastConnect 6') {
        $prof = 'wifi-qualcomm-ath11k'; $btProf = 'bt-qualcomm'
        $drvFamily = 'ath11k'; $drvMods = @('ath11k_pci', 'ath11k')
        $gen = 'Wi-Fi 6'; $score = 62
    } elseif ($vid -eq '8086' -and ($did -match '^(2723|02F0|06F0|34F0|3DF0|43F0|4DF0|A0F0)' -or $nm -match 'AX20|AX10|Wi-Fi 6')) {
        $prof = 'wifi-intel-ax-be'; $btProf = 'bt-intel'
        $drvFamily = 'iwlwifi'; $drvMods = @('iwlwifi', 'iwlmvm', 'iwlmld', 'iwldvm', 'btintel_pcie')
        $gen = 'Wi-Fi 6'; $score = 60
    } elseif ($vid -eq '14C3' -or $nm -match 'MT79|RZ6') {
        $prof = 'wifi-mediatek-mt792x'; $btProf = 'bt-mediatek'
        $drvFamily = 'mt792x'; $drvMods = @('mt7921e', 'mt7921u', 'mt7921s', 'mt7921_common', 'mt792x_lib', 'mt792x_usb')
        $gen = 'Wi-Fi 6'; $score = 59
    } elseif ($vid -eq '10EC' -and ($did -match '^(885|B85)' -or $nm -match '8851|8852')) {
        $prof = 'wifi-realtek-rtw89'; $btProf = 'bt-realtek'
        $drvFamily = 'rtw89'; $drvMods = @('rtw89_pci', 'rtw89_usb', 'rtw89_core')
        $gen = 'Wi-Fi 6'; $score = 58
    } elseif ($vid -eq '168C' -and ($did -match '^(003E|004|005)' -or $nm -match 'QCA9377|QCA6174|QCA988')) {
        $prof = 'wifi-qualcomm-ath10k'; $btProf = 'bt-qualcomm'
        $drvFamily = 'ath10k'; $drvMods = @('ath10k_pci', 'ath10k_usb', 'ath10k_sdio', 'ath10k_core')
        $gen = 'Wi-Fi 5'; $score = 52
    } elseif ($vid -eq '8086' -and $nm -match 'AC |Dual Band|726|826|926|956|316') {
        $prof = 'wifi-intel-ac-n'; $btProf = 'bt-intel'
        $drvFamily = 'iwlwifi'; $drvMods = @('iwlwifi', 'iwlmvm', 'iwldvm')
        $gen = 'Wi-Fi 5'; $score = 50
    } elseif ($vid -eq '10EC' -and $nm -match '8821C|8822|8723D|8812A|8814A') {
        $prof = 'wifi-realtek-rtw88'; $btProf = 'bt-realtek'
        $drvFamily = 'rtw88'; $drvMods = @('rtw88_pci', 'rtw88_usb', 'rtw88_sdio', 'rtw88_core')
        $gen = 'Wi-Fi 5'; $score = 48
    } elseif ($vid -eq '14E4') {
        $prof = 'wifi-broadcom'; $btProf = 'bt-broadcom-apple'
        $drvFamily = 'brcm'; $drvMods = @('brcmfmac', 'brcmsmac', 'b43', 'b43legacy')
        $gen = 'Wi-Fi 5'; $score = 46
    } elseif ($vid -match '^(11AB|1B4B)$') {
        $prof = 'wifi-marvell-other'; $btProf = ''
        $drvFamily = 'mwifiex'; $drvMods = @('mwifiex_pcie', 'mwifiex_usb', 'mwifiex_sdio', 'mwifiex', 'mwl8k')
        $gen = 'Wi-Fi 5'; $score = 45
    } elseif ($vid -eq '168C') {
        $prof = 'wifi-atheros-legacy'; $btProf = 'bt-qualcomm'
        $drvFamily = 'ath9k'; $drvMods = @('ath9k', 'ath9k_htc', 'ath5k', 'carl9170', 'ath6kl_usb', 'ath6kl_sdio')
        $gen = 'Wi-Fi 4'; $score = 35
    } elseif ($vid -eq '8086') {
        $prof = 'wifi-intel-legacy'; $btProf = 'bt-intel'
        $drvFamily = 'iwllegacy'; $drvMods = @('iwl4965', 'iwl3945', 'iwllegacy', 'iwldvm', 'iwlwifi')
        $gen = 'Wi-Fi 4'; $score = 32
    } elseif ($vid -eq '1814') {
        $prof = 'wifi-mediatek-ralink-legacy'; $btProf = ''
        $drvFamily = 'rt2x00'; $drvMods = @('rt2800pci', 'rt2800usb', 'rt2x00pci', 'rt2x00usb', 'mt7601u', 'mt76x2e', 'mt76x2u')
        $gen = 'Wi-Fi 4'; $score = 30
    } elseif ($vid -eq '10EC') {
        $prof = 'wifi-realtek-legacy'; $btProf = 'bt-realtek'
        $drvFamily = 'rtlwifi'; $drvMods = @('rtl8192ce', 'rtl8192ee', 'rtl8723be', 'rtl8188ee', 'rtl8xxxu', 'rtlwifi')
        $gen = 'Wi-Fi 4'; $score = 28
    }

    if ($Status -and $Status -ne 'OK') {
        $score -= 20
    }

    return [PSCustomObject]@{
        Name          = $nm
        InstanceId    = $id
        Status        = $Status
        VendorId      = $vid
        DeviceId      = $did
        Profile       = $prof
        BtProfile     = $btProf
        DriverFamily  = $drvFamily
        DriverModules = $drvMods
        Generation    = $gen
        Score         = $score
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

    # 6. Red (WiFi con seleccion automatica de la mas moderna y bloqueo de secundarias, Ethernet y Bluetooth)
    $wifiList       = @()
    $blockedWifi    = @()
    $primaryWifi    = $null
    $blockedModules = New-Object System.Collections.Generic.List[string]
    $btList         = @()
    $netDevs        = @(Get-PnpDevice -Class Net -PresentOnly -ErrorAction SilentlyContinue)
    foreach ($nd in $netDevs) {
        $nm = [string]$nd.FriendlyName
        $id = [string]$nd.InstanceId
        $st = [string]$nd.Status
        if ($nm -match 'Wi-Fi|Wireless|802\.11|WLAN|Centrino|FastConnect|RZ6|RZ7|MT79|Filogic|Killer\(R\) Wi-Fi') {
            $wifiList += (Get-TapeOSWiFiAdapterInfo -FriendlyName $nm -InstanceId $id -Status $st)
        } elseif ($id -match 'VEN_10EC') {
            $profiles.Add('net-realtek')
        } elseif ($id -match 'VEN_8086') {
            $profiles.Add('net-intel')
        } elseif ($id -match 'VEN_(1969|168C|11AB|14E4|1D6A|15B3)') {
            $profiles.Add('net-qualcomm-marvell-broadcom')
        }
    }

    if ($wifiList.Count -gt 0) {
        $sortedWifi  = @($wifiList | Sort-Object -Property Score -Descending)
        $primaryWifi = $sortedWifi[0]
        if ($primaryWifi.Profile)   { $profiles.Add($primaryWifi.Profile) }
        if ($primaryWifi.BtProfile) { $profiles.Add($primaryWifi.BtProfile) }

        if ($sortedWifi.Count -gt 1) {
            $blockedWifi = @($sortedWifi | Select-Object -Skip 1)
            foreach ($bw in $blockedWifi) {
                if ($bw.DriverFamily -ne $primaryWifi.DriverFamily) {
                    foreach ($bm in @($bw.DriverModules)) {
                        if ($bm -and -not $blockedModules.Contains($bm)) {
                            $blockedModules.Add($bm)
                        }
                    }
                }
            }
        }
    }

    $btPnp = @(Get-PnpDevice -Class Bluetooth -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.FriendlyName -notmatch 'Enumerator|Enumerador|Service|Servicio|Protocol|RFCOMM|Transport|Perfil|Profile' })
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
        GPU            = $gpus
        Network        = [PSCustomObject]@{
            WiFi        = $wifiList
            PrimaryWiFi = $primaryWifi
            BlockedWiFi = $blockedWifi
            Bluetooth   = $btList
        }
        Audio          = $audioList
        Touchscreen    = $touchList
        Profiles       = $uniqueProfiles
        OptionsCsv     = ($uniqueProfiles -join ",")
        BlockedModules = @($blockedModules)
        Recommendations = [PSCustomObject]@{
            Edition          = $recEdition
            RecoveryCodename = $recRecovery
            KernelRelease    = "6.18.21-tapeos-$recEdition"
        }
    }
}

Export-ModuleMember -Function Get-TapeOSHardwareReport
