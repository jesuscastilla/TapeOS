# Compatibilidad de Hardware — TapeOS v2

> Estado: matriz actualizada a `v2.0.0-alpha.2` (28-11-2026) con las tres paquetes compilados del Framework (**Free**, **Integrada `igpu`** y **Dedicada `dgpu`**) sobre el kernel Linux `6.18.21` y los 67 perfiles modulares (`framework/profiles/catalog.json`).

## Cobertura por variante del Framework

| Subsistema | **TapeOS Free** (`6.18.21-tapeos-free`) | **TapeOS Integrada** (`6.18.21-tapeos-igpu`) | **TapeOS Dedicada** (`6.18.21-tapeos-dgpu`) |
|---|---|---|---|
| **CPU** | Intel Core 2 / Vaio / Atom / Core i y AMD Athlon64 / FX / Ryzen (con o sin AVX2) | Intel Haswell 4.ª gen..Panther Lake y AMD Excavator / Zen..Zen 5 (**requiere AVX2**; GFNI/SHA-NI/VNNI emulados) | Intel Haswell..Arrow Lake y AMD Zen..Zen 5 + 3D V-Cache (**requiere AVX2**; GFNI/SHA-NI/VNNI emulados) |
| **Firmware** | **BIOS MBR Legacy** y UEFI x64 | UEFI x64 y MBR Legacy (hibrido) | UEFI x64 y MBR Legacy (hibrido) |
| **GPU Intel** | GMA500 (`gma500_gfx`), Gen4..Gen12 (`i915`), Xe (`xe`) | Gen9+ Skylake..Raptor Lake (`i915` + Vulkan ANV), Meteor/Lunar/Arrow/Panther Lake (`xe` Xe2), Gen7.5/8 (SwiftShader) | **Intel Arc A-Series Alchemist y B-Series Battlemage** (`xe`/`i915` + MEI GSC/PXP/HDCP) + iGPUs Intel |
| **GPU AMD** | TeraScale HD 2000..6000 (`radeon`), GCN y RDNA (`amdgpu`) | APUs Radeon Vega, RDNA2, RDNA3 y RDNA3.5 Strix Point / Strix Halo (`amdgpu` + Vulkan **RADV**) | **Radeon RX GCN 1.0/1.1/1.2, Polaris, Vega y RDNA 1/2/3/4** (`amdgpu` + `si_support`/`cik_support` + Vulkan **RADV**) |
| **GPU NVIDIA** | Fermi / Kepler / Maxwell (`nouveau`, KMS sin aceleracion completa) | N/A (usar edición **Dedicada** si hay dGPU NVIDIA) | **GeForce GTX 900/1000 (Maxwell/Pascal) y RTX 20/30/40 (Turing/Ampere/Ada)**: `nouveau` sin *tearing* + GSP + `minigbm` + Vulkan nativo **Mesa NVK** (`SkiaVk`) |
| **NPU / IA** | N/A | Intel NPU (`intel_vpu`) y AMD Ryzen AI (`amdxdna`) | Intel NPU (`intel_vpu`) y AMD Ryzen AI (`amdxdna`) |
| **Wi-Fi** | Clásico (`b43`, `ath5k`, `ath9k`, `iwlegacy`, `rt2x00`, `rtl818x`) + Wi-Fi 5/6/6E/7 | Intel Wi-Fi 5/6/6E/7 (`iwlmvm`/`iwlmld`), Qualcomm `ath10k`/`ath11k`/`ath12k`, Realtek `rtw88`/`rtw89`, MediaTek `mt7921`/`mt7925`, Broadcom | Igual que `igpu`, incluyendo placas entusiastas Wi-Fi 7 (`ath12k` WCN7850, Intel BE200, MediaTek `mt7925`, Realtek 8922AE) |
| **Bluetooth** | USB/UART (`btusb`, `ath3k`, `btintel`, `btrtl`, `btqca`, `btbcm`, `btmtk`) | Todos los perfiles BT 4.0..5.4 (`btintel_pcie`, `btusb`, `hci_uart`) | Todos los perfiles BT 4.0..5.4 + quirk USB `0489:e10a` (Qualcomm FastConnect 7800) |
| **Ethernet** | Clásica PCI (`3c59x`, `forcedeth`, `via-rhine`, `sis900`, `tulip`, `sky2`, `atl1c`) + 1G/2.5G + USB | 1G/2.5G/5G (`r8169` + PHY `realtek`, `e1000e`, `igc`, `r8152`) + tethering USB | **1G / 2.5G / 5G / 10G / 25G** (`r8169`, `igc`, `ixgbe`, `i40e`, `atlantic`, `mlx5`, Killer/Broadcom) + USB |
| **Audio** | AC'97, PCI clásicas (SoundBlaster/CMI/VIA), HDA, SOF y USB | Intel/AMD HDA, SOF IPC3/IPC4, SoundWire (`ACP6.3`/`ACP7.0`), smart amps y USB | HDA de placa base con mapeo automático frente a HDMI de dGPU, USB DACs/headsets, SoundWire y interruptor virtual `SW_LID=0` |
| **Almacenamiento** | PATA/IDE, SATA1/2/AHCI, NVMe/VMD, eMMC/SD, FireWire, Sony MemoryStick | NVMe, Intel VMD, SATA AHCI, UFS, eMMC/SDHCI (Realtek/Genesys/O2) y USB/UAS | NVMe, Intel VMD, SATA AHCI, RAID/HBA (`megaraid_sas`, `mpt3sas`, `md_mod`), UFS/SD y USB/UAS |
| **Entrada y Plataforma** | PS/2 (`i8042`), Synaptics/ALPS/Elan, Sony Vaio (`sony-laptop`), ThinkPad/Dell/HP/ASUS | Touchpads I2C-HID/RMI4, pantallas táctiles 2-en-1, Intel ISH, Intel THC (`QuickI2C`/`QuickSPI`), AMD SFH, Surface/Framework/Handhelds | Todo lo anterior + mandos y volantes con Force-Feedback, teclados gaming, sensores `hwmon` de placa/AIO y **modo sobremesa sin UI de batería** |

## Notas específicas sobre GPUs dedicadas (`dgpu`)

- **NVIDIA Maxwell (serie GTX 900, p. ej. GTX 970 / 980)**: el driver libre `nouveau` opera con los relojes de arranque de la VBIOS al carecer de firmware PMU firmado por NVIDIA. Para garantizar 60 FPS estables y evitar el límite HDMI 1.4 de 30 Hz en televisores/monitores 4K, el kernel de TapeOS selecciona automáticamente **1920x1080@60Hz** en salidas externas. Si deseas usar resolución 4K nativa, elige la entrada *"Alta resolucion 4K sin limite de reloj"* en el menú GRUB (`nouveau.tapeos_cap_1080p=0`).
- **NVIDIA Turing, Ampere y Ada (series RTX 20, GTX 16, RTX 30 y RTX 40)**: el perfil `gpu-nvidia-turing-ada` activa `NVreg_EnableGpuFirmware=1` para cargar el procesador GSP oficial con gestión completa de frecuencias y energía junto con **Mesa NVK**.
- **AMD GCN 1.0 y 1.1 (HD 7000/8000, R7/R9 200/300)**: el perfil `gpu-amd-gcn-si-cik` bloquea automáticamente el módulo clásico `radeon` y activa `amdgpu.si_support=1 amdgpu.cik_support=1` para habilitar Vulkan vía **Mesa RADV**.

## Requisitos mínimos recomendados

| Parámetro | **TapeOS Free** | **TapeOS Integrada (`igpu`)** | **TapeOS Dedicada (`dgpu`)** |
|---|---|---|---|
| **RAM** | 2 GB (4 GB recomendado) | 4 GB (8 GB recomendado) | 8 GB (16 GB recomendado) |
| **Medio USB / Disco** | 8 GB USB / 16 GB disco | 16 GB USB / 32 GB disco | 16 GB USB / 32 GB disco |
| **CPU** | x86_64 | x86_64 + AVX2 | x86_64 + AVX2 |
| **Firmware** | BIOS MBR Legacy o UEFI x64 | UEFI x64 | UEFI x64 |

## Cómo reportar pruebas en tu equipo

Abre un issue adjuntando:
1. Modelo exacto de placa base o portátil, procesador y tarjeta gráfica.
2. Variante empleada (`free`, `igpu` o `dgpu`) y modo de arranque (BIOS MBR o UEFI).
3. Salida de `tools/detect_hardware.sh --json` o los archivos `logs/boot-N/hwdetect.txt` y `logs/boot-N/stage0-dmesg.txt` generados automáticamente en la partición `TAPEOS`.
