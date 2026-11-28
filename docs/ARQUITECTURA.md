# Arquitectura de TapeOS v2

> Estado: documento técnico actualizado a `v2.0.0-alpha.2` (28-11-2026). Refleja la arquitectura real implementada en `framework/` y `tools/`, con tres paquetes compilados del kernel Linux 6.18.21 y 67 perfiles modulares de hardware.

## 1. Principio general: Late-Binding en tres variantes

TapeOS **no aloja ni redistribuye imágenes monolíticas** de varios gigabytes. El modelo de distribución es **Late-Binding**:

- Las **imágenes base** se descargan automáticamente limpias en el equipo del usuario (catalogadas en [`framework/bases/catalog.json`](../framework/bases/catalog.json) y resueltas en vivo por `BaseDownloader.psm1` y [`tools/fetch_base.py`](../tools/fetch_base.py)) desde cuatro ecosistemas oficiales:
  - **Google (`dl.google.com`)**: feed oficial `production_recovery.json` con soporte multi-recovery de **GoogleBook OS / Aluminium OS** (**`moonstone` R6**, Lenovo `ruby`, ASUS `lapis`, Dell `mica` y HP `quartz`), extrayendo en flujo `super.img` + `super.layout` (`liblp` v10).
  - **cros.tech (`https://cros.tech/googlebook/<board>/`)**: índice dinámico en vivo (`cros.tech/search.json` `platform=googlebook`) para descubrir y obtener los recoveries oficiales de **GoogleBook OS** (`moonstone`, `ruby`, `lapis`, `mica`, `quartz` y futuros modelos publicados), extrayendo igualmente `super.img` + `super.layout`.
  - **FydeOS / openFyde (`fydeos.io` / `download.fydeos.io` / GitHub Releases)**: variantes `intel-iris`, `apu`, `intel-slim`, `intel-hd` (con verificación SHA-256 oficial) y `openfyde` FOSS (`.bin.zip` / `.img.xz`), extrayendo `ROOT-A` -> `rootfs.img`.
  - **Android-x86 / Bliss OS FOSS (`sourceforge.net` / OSDN)**: **Android-x86 9.0-r2** (`system.sfs` + `ramdisk.img`), **CM-x86 14.1-r5** y **Bliss OS 16 FOSS** (`system.efs` EROFS).
- TapeOS mantiene y distribuye el instalador y **tres paquetes ligeros del Framework** (`framework/editions/{free,igpu,dgpu}/`), cada uno con su kernel Linux `6.18.21`, `stage0.cpio`, árbol completo de módulos `.ko` y plantillas GRUB/`tapeos.cfg`.
- El instalador analiza el hardware destino mediante [`framework/profiles/catalog.json`](../framework/profiles/catalog.json), elige uno de los tres paquetes e inyecta en `grub.cfg` (`options=...`) y `tapeos.cfg` (`PROFILES="..."`) la lista exacta de scripts de configuración del kernel.

## 2. Los tres paquetes del Framework (`framework/editions/`)

### 2.1 `free` (`6.18.21-tapeos-free` — ~2.334 módulos)
- **Objetivo**: máxima cobertura histórica (2004-2026), sin servicios de Google y sin requisito de instrucciones `AVX2`.
- **Arranque dual**: BIOS MBR Legacy (`mbr_boot.bin` + `core_gap.bin` embebibles en los primeros sectores MBR) y UEFI x64 (`BOOTX64.EFI`).
- **Subsistemas**: `EROFS`, `SquashFS` (xz/zstd/lz4/lzo), `ISO9660`, `UDF` y `OverlayFS` integrados en el kernel (`=y`) para montar tanto el contenedor moderno **`system.efs` (EROFS)** de Bliss OS 16 / Zenith FOSS como `system.sfs` o `system.img`. Incluye controladoras PATA/IDE clásicas, SATA1/2/AHCI, PCMCIA/CardBus, FireWire, lectores Sony MemoryStick (`platform-sony-vaio-legacy`), tarjetas de sonido AC'97 y PCI clásicas, gráficas Intel GMA500/`i915`/Radeon TeraScale/Nouveau, cámaras GSPCA, Wi-Fi clásico (`b43`, `ath5k`, `ath9k`, `iwlegacy`, `rt2x00`, `rtl818x`) y tarjetas Ethernet PCI clásicas (`3c59x`, `forcedeth`, `via-rhine`, `sis900`), además de todo el soporte moderno NVMe y Wi-Fi 6/7.

### 2.2 `igpu` (`6.18.21-tapeos-igpu` — ~1.995 módulos)
- **Objetivo**: portátiles, convertibles 2-en-1, tablets x86 y mini-PCs modernos hasta generaciones recién lanzadas (2025/2026) con gráficos integrados Intel o AMD.
- **Gráficos e IA**: Intel `i915` (Haswell..Raptor Lake) + `xe` (Meteor Lake, Lunar Lake Xe2, Arrow Lake y Panther Lake) + NPU `intel_vpu`; AMD `amdgpu` (APUs Vega, RDNA2, RDNA3 y RDNA3.5 Strix Point / Strix Halo) + NPU Ryzen AI `amdxdna`, con HAL Vulkan **RADV** para APUs AMD.
- **Plataforma portátil**: audio Intel/AMD SOF (IPC3/IPC4) + SoundWire (`CONFIG_SOUNDWIRE_AMD`, `ACP6.3`, `ACP7.0`) y amplificadores inteligentes Cirrus/Maxim/Realtek/TI; Wi-Fi 6/6E/7 (`iwlmld`, `ath12k`, `rtw89`, `mt7925`); cámaras MIPI Intel IPU6; hubs sensores Intel ISH, Intel THC (`QuickI2C`/`QuickSPI`) y AMD SFH; USB4/Thunderbolt, Type-C UCSI y todos los drivers WMI/EC de fabricantes OEM.

### 2.3 `dgpu` (`6.18.21-tapeos-dgpu` — ~2.126 módulos)
- **Objetivo**: ordenadores de sobremesa, estaciones de trabajo y portátiles gaming híbridos (Optimus / MUX) con tarjeta gráfica dedicada. Incorpora todo el soporte de `igpu` más la pila dedicada completa:
- **NVIDIA Maxwell, Pascal, Volta, Turing, Ampere y Ada (`nouveau` + Mesa NVK)**:
  - **Parches de kernel en `nouveau` y DRM**:
    1. `drivers/firmware/sysfb.c`: liberación inmediata del framebuffer `simpledrm`/EFI cuando `nouveau`, `amdgpu` o `xe` toman el control de la GPU.
    2. `drivers/gpu/drm/drm_ioctl.c`: habilitación de `DRM_RENDER_ALLOW` en `CREATE_DUMB`, `MAP_DUMB` y `DESTROY_DUMB` para asignación segura desde `minigbm`.
    3. `drivers/gpu/drm/nouveau/dispnv50/head.c`: desactivación del plano overlay pre-Volta `ovly507e`/`ovly907e` (cuyos modos `BEGIN_MODE_ASAP` y `OPAQUE_SUSPEND_BASE` provocaban *tearing* y huecos negros rectangulares en `drm_hwcomposer`), conservando el plano primario sincronizado por VSync y el cursor por hardware 256x256.
    4. `drivers/gpu/drm/nouveau/nouveau_connector.c`: parámetro `nouveau.tapeos_cap_1080p` (`-1` automático por defecto) que limita conectores externos HDMI/DP a 1920x1080@60Hz en GPUs Maxwell/Pascal sin reclocking dinámico PMU, multiplicando por cuatro el margen de ancho de banda frente a 4K@30Hz (desactivable en GRUB con `nouveau.tapeos_cap_1080p=0`).
  - **Espacio de usuario gráfico**: `libminigbm_gralloc.nouveau.so` y `libgbm.nouveau.so` con *tiling* block-linear (`tools/minigbm-nouveau/`) + HAL Vulkan nativo **`vulkan.nvk.so`** (`tools/nvk-android/`) parcheado con importación/exportación explícita de `SYNC_FD` sobre DMA-BUF y activación de `SkiaVk` (`debug.renderengine.backend=skiavkthreaded`, `ro.hwui.use_vulkan=true`, triple *buffering*). En RTX 20/30/40 se activa automáticamente `NVreg_EnableGpuFirmware=1` con firmware GSP oficial.
- **AMD Radeon RX (`amdgpu` + Mesa RADV)**:
  - Soporte desde GCN 1.0/1.1 (`si_support=1`, `cik_support=1` y bloqueo automático de `radeon` en `gpu-amd-gcn-si-cik.sh`) hasta RDNA 4, P2P DMA (`HSA_AMD_P2P`), `libminigbm_gralloc.amdgpu.so` y HAL Vulkan **`vulkan.radv.so`** (`tools/radv-android/`).
- **Intel Arc Dedicada (`xe` / `i915`)**:
  - Tarjetas Alchemist (DG2) y Battlemage (BMG) con módulos `mei_gsc`, `mei_gsc_proxy`, `mei_pxp`, `mei_hdcp` e Intel PMT (`gpu-intel-arc-dgpu.sh`).
- **Adaptaciones de sobremesa y estaciones gaming**:
  - **Ocultación automática de batería (`HIDE_BATTERY=auto`)**: cuando no existe batería de sistema en `/sys/class/power_supply` (excluyendo periféricos inalámbricos `scope=Device`), `hook.sh` monta tres overlays estáticos RRO firmados con esquema APK v2 (`es.diplotech.tapeos.overlay.nobattery.{settings,systemui,framework}`) y `optimize.sh` añade `battery` a `icon_blacklist`.
  - **Tapa virtual abierta (`tapeos_lid_open`)**: demonio `uinput` (`tools/lid-open/lid_open.c`) que publica `SW_LID=0` en PCs sin sensor de tapa para evitar que `DesktopAudioVolumeService` silencie el audio maestro al iniciar.
  - **Audio de placa base con dGPU**: `audio/gen_config.sh` filtra los códecs HDMI/DisplayPort de la tarjeta gráfica dedicada y mapea dinámicamente los conectores `Front Headphone`, `Line Out` y `Front/Rear Mic` de placas base ATX/ITX.
  - **Redes, RAID y periféricos**: LAN 2.5G/5G/10G/25G (`realtek` PHY + `r8169`, `igc`, `ixgbe`, `atlantic`, `mlx5`), Wi-Fi 7 Qualcomm `ath12k` + quirk Bluetooth `0489:e10a`, HBA/RAID (`megaraid_sas`, `mpt3sas`, `md_mod`), sensores `hwmon` Super-I/O y refrigeraciones líquidas AIO, `amd_3d_vcache` y mandos con Force-Feedback.

## 3. Sistema de Perfiles Modulares (`framework/profiles/`)

Los **67 scripts POSIX `sh`** repartidos en 9 categorías (`cpu/`, `gpu/`, `wifi/`, `bt/`, `net/`, `storage/`, `audio/`, `input/`, `platform/`) son invocados por [`framework/runtime/load_profiles.sh`](../framework/runtime/load_profiles.sh) en cuatro fases estrictas:

1. **`early`**: ejecutada desde el `stage0.cpio` embebido antes de buscar la partición de sistema; carga controladoras NVMe/VMD, AHCI, PATA/IDE, SDHCI/UFS y microcódigo/CPU.
2. **`modopts`**: genera `/etc/modprobe.d/tapeos-profiles.conf` y `/etc/modprobe.conf` con parámetros finos (`enable_guc`, `ppfeaturemask`, `si_support=1`, `disable_clc=1`, `enable_autosuspend=0`) y *blacklists* de drivers conflictivos antes del sondeo PCI/USB.
3. **`load`**: tras enlazar `/lib/modules/$(uname -r)`, carga las cadenas de módulos en orden determinista (por ejemplo `realtek` antes de `r8169`, o `michael_mic` + `qrtr_mhi` antes de `ath12k`).
4. **`post`**: carga sub-módulos `op_mode` anunciados por firmware (`iwlmld`/`iwlmvm`), buses auxiliares, desbloquea `rfkill` por software y aplica ajustes post-sonda.

## 4. Emulación ISA y Seguridad en `igpu` y `dgpu`

- **Emulación ISA**: las builds de escritorio de Google compilan espacio de usuario con instrucciones `GFNI`, `AVX-VNNI`, `SHA-NI`, `VAES`, `VPCLMULQDQ` y `AVX-IFMA`. El parche `framework/kernel/patches/isa_emu_patch` las emula en el manejador `#UD` del kernel, complementado con parches binarios verificados por SHA-256 para `SHA-NI` en rutas críticas (`patched/MANIFEST`). Se requiere **AVX2** en la CPU para `igpu` y `dgpu`.
- **Seguridad declarada**: al no existir el chip físico GSC/Titan en un PC estándar, `hook.sh` sustituye Gatekeeper (`soft_gk`) y KeyMint por implementaciones en software, oculta StrongBox/Weaver/Secretkeeper en VINTF y opera con SELinux permisivo. No debe considerarse un enclave criptográfico certificado por hardware.

## 5. Estructura del repositorio

```text
TapeOS/
  docs/                        # ARQUITECTURA.md, COMPATIBILIDAD.md, INSTALACION_WINDOWS.md
  framework/
    editions/{free,igpu,dgpu}/ # EDITION.json, MODULES.txt, tapeos.cfg, grub/grub.cfg (+ binarios locales)
    kernel/                    # configure_editions.py, make_edition_initramfs.py, build_editions.sh, patches/
    profiles/                  # catalog.json + 67 scripts .sh en 9 subdirectorios
    runtime/                   # stage0_init.sh, load_profiles.sh, hwdetect.sh, hook.sh, optimize.sh, audio/, display/
  tools/                       # detect_hardware.sh, test_profiles.sh, epa-translate.py, nvk-android/, radv-android/, minigbm-nouveau/
  installer/windows/           # [en adaptación] suite GUI/CLI PowerShell 5.1 sin WSL para el usuario final
```

## 6. Licencias

- Código propio de TapeOS (framework, scripts de perfiles, parches de kernel, utilidades e instalador): **GNU GPLv3**.
- Android-x86 / AOSP: **Apache 2.0**.
- Mesa 3D / minigbm / Linux Kernel: **MIT / BSD / GPLv2**.
- Componentes de Google: propietarios de Google, descargados directamente de fuentes oficiales por el usuario final; TapeOS no los redistribuye ni está afiliado a Google.
