# Sistema Modular de Perfiles de Hardware y Módulos del Kernel (`framework/base/profiles/`)

Este directorio contiene **58 scripts modulares de configuración y carga de módulos** organizados en 9 subsistemas (`cpu/`, `gpu/`, `wifi/`, `bt/`, `net/`, `storage/`, `audio/`, `input/`, `platform/`), junto con el catálogo legible por máquina [`catalog.json`](./catalog.json) para el instalador/grabador externo.

## 1. Las 2 Ediciones Oficiales de Kernel + Módulos (`framework/flavors/`)

Generadas mediante `sh framework/kernel/build_editions.sh`:

| Edición | Ruta del paquete | Kernel Release | Hardware objetivo |
|---|---|---|---|
| **`free`** | `framework/flavors/free/` | `6.18.21-tapeos-free` | **TapeOS Free (sin servicios de Google: Bliss OS 16 / Android-x86 AOSP)**, MBR Legacy BIOS y UEFI, CPUs sin o con AVX2, soporte automático de GPUs integradas y dedicadas (`i915`/`xe`, `amdgpu`/`radeon`, `nouveau`), hardware clásico y moderno. Incluye `SquashFS` + `EROFS` + `ISO9660` + `OverlayFS` en el kernel. |
| **`full`** | `framework/flavors/full/` | `6.18.21-tapeos-full` | **TapeOS Completa (con servicios de Google y Play Store)**, UEFI y MBR, CPUs x86_64 con AVX2, soporte unificado automático de gráficos integrados (Intel Gen7.5..Xe2 + NPU `intel_vpu`, AMD Vega..Strix Point/Halo RDNA3.5 + NPU `amdxdna`) y dedicados (NVIDIA Maxwell..Ada con GSP + NVK, AMD Radeon RX GCN..RDNA4 + RADV, Intel Arc Alchemist/Battlemage), Wi-Fi 7 (`iwlmld`/`ath12k`/`rtw89`/`mt7925`), SoundWire Intel/AMD + SOF IPC4 + ACP7.0, NVMe/VMD/UFS, LAN 2.5G..25G y periféricos gaming. |

## 2. Cómo conecta el Instalador/Grabador con el Sistema

Tras analizar el hardware del PC destino, el instalador selecciona la edición (`free` o `full`, aceptando `igpu`/`dgpu` como alias heredados de `full`) consultando `catalog.json` y pasa la lista de perfiles detectados por **cualquiera de estas dos vías (o ambas)**:

### Vía A — Línea de comandos del kernel / `grub.cfg` (Late-Binding)
```text
options=cpu-amd-zen,storage-nvme-vmd,gpu-nvidia-maxwell-pascal,wifi-qualcomm-ath12k,bt-qualcomm,net-realtek,audio-intel-hda,platform-desktop-pc
```
(También acepta `tapeos.profiles=...` o `nomodeset` que activa automáticamente `gpu-vesa-safe`).

### Vía B — Archivo de configuración `tapeos/tapeos.cfg` (o `tapeos/profiles.conf`) en la partición FAT32/ext4
```sh
EDITION=full
PROFILES="cpu-amd-zen storage-nvme-vmd gpu-nvidia-maxwell-pascal wifi-qualcomm-ath12k bt-qualcomm net-realtek audio-intel-hda platform-desktop-pc"
PROFILES_AUTO=1
```
- Con `PROFILES_AUTO=1` (por defecto), los perfiles indicados por el instalador se ejecutan **primero y con prioridad**, y el sistema completa en caliente cualquier controlador adicional si el USB se conecta en otro equipo.
- Con `PROFILES_AUTO=0`, se cargan exclusivamente los perfiles indicados por el instalador más el barrido `modalias` estándar.

## 3. Fases de ejecución (`framework/base/runtime/load_profiles.sh`)

Cada script de perfil responde a 4 fases del arranque:
1. `early`: Antes de buscar la partición raíz en `stage0` (controladoras NVMe/VMD, PATA/IDE, SATA legacy, eMMC/UFS/SD/MemoryStick, sistemas de archivos).
2. `modopts`: Genera `/etc/modprobe.d/tapeos-profiles.conf` con parámetros óptimos y `blacklist` de controladores rivales antes del sondeo PCI/USB.
3. `load`: Carga explícitamente las cadenas ordenadas de módulos (`crypto` -> `bus/MHI/QRTR/SoundWire` -> `PHY/codecs` -> `controlador`).
4. `post`: Ajustes posteriores al coldplug (desbloqueo `rfkill`, `op_mode` inalámbricos, tuberías auxiliares).
