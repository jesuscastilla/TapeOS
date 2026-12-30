# Compatibilidad de Hardware — TapeOS

> Estado: matriz reescrita el 06-12-2026 para la linea v2.5 (`v2.5.0-alpha.2`). **Dos ediciones oficiales del Framework** (**TapeOS Free `free`** sin servicios de Google y **TapeOS Completa `full`** con servicios de Google) sobre el kernel Linux `6.18.21` y los 67 perfiles modulares (`framework/base/profiles/catalog.json`). Direccion de la plataforma: [`docs/PLATAFORMA_FREE.md`](PLATAFORMA_FREE.md) y [`docs/ARQUITECTURA.md`](ARQUITECTURA.md).

## Cobertura por edicion del Framework

| Subsistema | **TapeOS Free** (`6.18.21-tapeos-free`) | **TapeOS Completa** (`6.18.21-tapeos-full`) |
|---|---|---|
| **CPU** | Intel Core 2 / Vaio / Atom / Core i y AMD Athlon64 / FX / Ryzen (con o sin AVX2) | Intel Haswell 4.ª gen..Panther Lake y AMD Excavator / Zen..Zen 5 + 3D V-Cache (**requiere AVX2**; GFNI/SHA-NI/VNNI emulados) |
| **Firmware** | **BIOS MBR Legacy** y UEFI x64 | UEFI x64 y MBR Legacy (híbrido) |
| **GPU Intel** | GMA500 (`gma500_gfx`), Gen4..Gen12 (`i915`), Xe (`xe`) | Gen9+ Skylake..Raptor Lake (`i915` + Vulkan ANV), Meteor/Lunar/Arrow/Panther Lake (`xe` Xe2) y **Arc Dedicada Alchemist / Battlemage** (`xe`/`i915` + MEI GSC/PXP/HDCP) |
| **GPU AMD** | TeraScale HD 2000..6000 (`radeon`), GCN y RDNA (`amdgpu`) | **APUs Radeon Vega..RDNA3.5** (Strix Point / Strix Halo) y **Radeon RX GCN 1.0/1.1/1.2, Polaris, Vega y RDNA 1/2/3/4** (`amdgpu` + `si_support`/`cik_support` + Vulkan **RADV**) |
| **GPU NVIDIA** | Fermi / Kepler / Maxwell / Pascal (`nouveau` KMS + `gbm_hack` en nodo `renderD*` + firmware) | **GeForce GTX 900/1000 (Maxwell/Pascal) y RTX 20/30/40 (Turing/Ampere/Ada)**: `nouveau` sin *tearing* + GSP + `minigbm` + Vulkan nativo **Mesa NVK** (`SkiaVk`) |
| **NPU / IA** | N/A | Intel NPU (`intel_vpu`) y AMD Ryzen AI (`amdxdna`) |
| **Wi-Fi** | Clásico (`b43`, `ath5k`, `ath9k`, `iwlegacy`, `rt2x00`, `rtl818x`) + Wi-Fi 5/6/6E/7 | Intel Wi-Fi 5/6/6E/7 (`iwlmvm`/`iwlmld`), Qualcomm `ath10k`/`ath11k`/`ath12k` (WCN7850), Realtek `rtw88`/`rtw89` (8922AE), MediaTek `mt7921`/`mt7925`, Broadcom |
| **Bluetooth** | USB/UART (`btusb`, `ath3k`, `btintel`, `btrtl`, `btqca`, `btbcm`, `btmtk`) | Todos los perfiles BT 4.0..5.4 (`btintel_pcie`, `btusb`, `hci_uart`) + quirk USB `0489:e10a` (Qualcomm FastConnect 7800) |
| **Ethernet** | Clásica PCI (`3c59x`, `forcedeth`, `via-rhine`, `sis900`, `tulip`, `sky2`, `atl1c`) + 1G/2.5G + USB | **1G / 2.5G / 5G / 10G / 25G** (`r8169` + PHY `realtek`, `e1000e`, `igc`, `ixgbe`, `i40e`, `atlantic`, `mlx5`, Killer/Broadcom) + USB |
| **Audio** | AC'97, PCI clásicas (SoundBlaster/CMI/VIA), HDA, SOF y USB | Intel/AMD HDA (con exclusión de `Line Out` frente a auriculares), SOF IPC3/IPC4, SoundWire (`ACP6.3`/`ACP7.0`), smart amps, USB DACs y `SW_LID=0` |
| **Almacenamiento** | PATA/IDE, SATA1/2/AHCI, NVMe/VMD, eMMC/SD, FireWire, Sony MemoryStick | NVMe, Intel VMD, SATA AHCI, RAID/HBA (`megaraid_sas`, `mpt3sas`, `md_mod`), UFS, eMMC/SDHCI y USB/UAS |
| **Entrada y Plataforma** | PS/2 (`i8042`), Synaptics/ALPS/Elan, Sony Vaio (`sony-laptop`), ThinkPad/Dell/HP/ASUS | Touchpads I2C-HID/RMI4, pantallas táctiles 2-en-1, Intel ISH/THC, AMD SFH, mandos Force-Feedback, brillo **VESA DDC/CI**, densidad **EDID** y **modo sobremesa sin UI de batería** |

## Notas específicas sobre GPUs dedicadas y monitores de escritorio

- **NVIDIA Maxwell (serie GTX 900, p. ej. GTX 970 / 980)**: tanto `TapeOS Completa` como `TapeOS Free` activan `nouveau.modeset=1 nouveau.atomic=1 nouveau.tapeos_cap_1080p=0 nouveau.pstate=1` junto con el montaje de `/sys/kernel/debug`, habilitando resolución nativa 4K y cálculo automático de densidad física (`wm density`) a partir del bloque EDID del monitor.
- **NVIDIA Turing, Ampere y Ada (series RTX 20, GTX 16, RTX 30 y RTX 40)**: el perfil `gpu-nvidia-turing-ada` activa `NVreg_EnableGpuFirmware=1` para cargar el procesador GSP oficial con gestión completa de frecuencias y energía junto con **Mesa NVK**.
- **AMD GCN 1.0 y 1.1 (HD 7000/8000, R7/R9 200/300)**: el perfil `gpu-amd-gcn-si-cik` bloquea automáticamente el módulo clásico `radeon` y activa `amdgpu.si_support=1 amdgpu.cik_support=1` para habilitar Vulkan vía **Mesa RADV**.
- **Monitores externos y DDC/CI**: `tapeos_ddcci` detecta en el arranque si el monitor soporta el estándar VESA DDC/CI (`0x37`, VCP `0x10`); si lo admite, el deslizador de brillo del sistema ajusta el brillo real del panel, y si no lo admite, oculta automáticamente el control redundante.

## Direccion de la plataforma Free (linea v2.5 -> v3)

- **Hoy**: `free` se monta sobre **Bliss OS 16 / Zenith FOSS** (Android 13/14 AOSP) con reserva **Android-x86 9.0-r2** para CPUs sin `SSE4.2`.
- **Futuro**: `free` se compilara desde **AOSP + Android-Generic** (`system.efs` + `vendor.efs` + `product.efs`), manteniendo la misma cobertura de hardware y la compatibilidad MBR + UEFI. La matriz anterior seguira siendo valida: los perfiles y el kernel no cambian, solo el origen del payload. Detalles: [`docs/PLATAFORMA_FREE.md`](PLATAFORMA_FREE.md).
- **`full`** se mantiene sobre GoogleBook OS descargado limpio en destino.

## Requisitos mínimos recomendados

| Parámetro | **TapeOS Free (`free`)** | **TapeOS Completa (`full`)** |
|---|---|---|
| **RAM** | 2 GB (4 GB recomendado) | 4 GB mínimo en iGPU / 8 GB recomendado en dGPU |
| **Medio USB / Disco** | 8 GB USB / 16 GB disco | 16 GB USB / 32 GB disco |
| **CPU** | x86_64 | x86_64 + AVX2 |
| **Firmware** | BIOS MBR Legacy o UEFI x64 | UEFI x64 o BIOS MBR Legacy |

## Cómo reportar pruebas en tu equipo

Abre un issue adjuntando:
1. Modelo exacto de placa base o portátil, procesador y tarjeta gráfica.
2. Edición empleada (`free` o `full`) y modo de arranque (BIOS MBR o UEFI).
3. Salida de `tools/detect_hardware.sh --json` o los archivos `logs/boot-N/hwdetect.txt` y `logs/boot-N/stage0-dmesg.txt` generados automáticamente en la partición `TAPEOS`.
