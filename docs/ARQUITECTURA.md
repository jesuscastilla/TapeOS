# Arquitectura de TapeOS v2

> Estado: documento técnico actualizado a `v2.0.0-alpha.7` (06-12-2026). Refleja la arquitectura real implementada en `framework/`, `installer/` y `tools/`, con **dos ediciones oficiales unificadas** (`free` y `full`) sobre el kernel Linux `6.18.21`, 67 perfiles modulares de hardware, 7 overlays RRO firmados y demonios nativos de escritorio.

## 1. Principio general: Late-Binding en dos ediciones oficiales

TapeOS **no aloja ni redistribuye imágenes monolíticas** de varios gigabytes. El modelo de distribución es **Late-Binding**:

- Las **imágenes base** se descargan automáticamente limpias en el equipo del usuario (catalogadas en [`framework/bases/catalog.json`](../framework/bases/catalog.json) y resueltas en vivo por `BaseDownloader.psm1` y [`tools/fetch_base.py`](../tools/fetch_base.py)) desde cuatro ecosistemas oficiales:
  - **Google (`dl.google.com`)**: feed oficial `production_recovery.json` con soporte multi-recovery de **GoogleBook OS / Aluminium OS** (**`moonstone` R6**, Lenovo `ruby`, ASUS `lapis`, Dell `mica` y HP `quartz`), extrayendo en flujo `super.img` + `super.layout` (`liblp` v10).
  - **cros.tech (`https://cros.tech/googlebook/<board>/`)**: índice dinámico en vivo (`cros.tech/search.json` `platform=googlebook`) para descubrir y obtener los recoveries oficiales de **GoogleBook OS** (`moonstone`, `ruby`, `lapis`, `mica`, `quartz` y futuros modelos publicados), extrayendo igualmente `super.img` + `super.layout`.
  - **FydeOS / openFyde (`fydeos.io` / `download.fydeos.io` / GitHub Releases)**: variantes `intel-iris`, `apu`, `intel-slim`, `intel-hd` (con verificación SHA-256 oficial) y `openfyde` FOSS (`.bin.zip` / `.img.xz`), extrayendo `ROOT-A` -> `rootfs.img`.
  - **Android-x86 / Bliss OS FOSS (`sourceforge.net` / OSDN)**: **Bliss OS 16 / Zenith FOSS** (`system.efs` EROFS) y **Android-x86 9.0-r2 / 8.1-r6** (`system.sfs` + `ramdisk.img`).
- TapeOS mantiene y distribuye el instalador y **dos paquetes ligeros del Framework** (`framework/editions/{free,full}/`, aceptando `igpu` y `dgpu` como alias retrocompatibles de `full`), cada uno con su kernel Linux `6.18.21`, `stage0.cpio`, árbol completo de módulos `.ko` y plantillas GRUB/`tapeos.cfg`.
- El instalador analiza el hardware destino mediante [`framework/profiles/catalog.json`](../framework/profiles/catalog.json), elige la edición adecuada e inyecta en `grub.cfg` (`options=...`) y `tapeos.cfg` (`PROFILES="..."`) la lista exacta de scripts de configuración del kernel.

## 2. Los dos paquetes del Framework (`framework/editions/`)

### 2.1 `free` — TapeOS Free (`6.18.21-tapeos-free` — ~2.334 módulos)
- **Objetivo**: edición libre **sin servicios de Google**, con máxima cobertura histórica (2004-2026), soporte automático de gráfica integrada o dedicada y sin requisito de instrucciones `AVX2`.
- **Arranque dual**: BIOS MBR Legacy (`mbr_boot.bin` + `core_gap.bin` embebibles en los primeros sectores MBR) y UEFI x64 (`grubx64.efi` -> `KERNELX64.EFI`).
- **Subsistemas y GPU**: `EROFS`, `SquashFS` (xz/zstd/lz4/lzo), `ISO9660`, `UDF` y `OverlayFS` integrados en el kernel (`=y`) para montar tanto el contenedor moderno **`system.efs` (EROFS)** de Bliss OS 16 / Zenith FOSS como `system.sfs` o `system.img`. En equipos con tarjeta NVIDIA dedicada (`nouveau`), `stage0_init.sh` y `hook.sh` separan el nodo maestro KMS (`hwc.drm.device=/dev/dri/card*`) del nodo de renderizado (`gralloc.gbm.device=/dev/dri/renderD*`), activan `HWC=drm` con `MULTI_PLANE=0` y exponen `/postinstall/tapeos/firmware` para evitar bloqueos de permisos en `SystemUI`.

### 2.2 `full` — TapeOS Completa (`6.18.21-tapeos-full` — ~2.126 módulos)
- **Objetivo**: edición unificada **con servicios de Google y Play Store** para todo equipo con CPU `AVX2`, abarcando desde ultrabooks, convertibles 2-en-1 y mini-PCs con gráficos integrados hasta PCs de sobremesa 4K, estaciones de trabajo y portátiles gaming híbridos (Optimus / MUX) con tarjeta gráfica dedicada:
- **Gráficos integrados, IA y plataforma portátil**:
  - Intel `i915` (Haswell..Raptor Lake) + `xe` (Meteor Lake, Lunar Lake Xe2, Arrow Lake y Panther Lake) + NPU `intel_vpu`; AMD `amdgpu` (APUs Vega, RDNA2, RDNA3 y RDNA3.5 Strix Point / Strix Halo) + NPU Ryzen AI `amdxdna`, con HAL Vulkan **RADV** para APUs AMD.
  - Audio Intel/AMD SOF (IPC3/IPC4) + SoundWire (`CONFIG_SOUNDWIRE_AMD`, `ACP6.3`, `ACP7.0`) y amplificadores inteligentes Cirrus/Maxim/Realtek/TI; Wi-Fi 6/6E/7 (`iwlmld`, `ath12k`, `rtw89`, `mt7925`); cámaras MIPI Intel IPU6; hubs sensores Intel ISH, Intel THC (`QuickI2C`/`QuickSPI`) y AMD SFH; USB4/Thunderbolt y Type-C UCSI.
- **NVIDIA Maxwell, Pascal, Volta, Turing, Ampere y Ada (`nouveau` + Mesa NVK)**:
  - **Parches de kernel en `nouveau` y DRM**: liberación inmediata de `sysfb` (`simpledrm`), `DRM_RENDER_ALLOW` en ioctls `DUMB` para `minigbm`, eliminación del plano overlay pre-Volta `ovly507e`/`ovly907e` (cero *tearing*) y parámetro `nouveau.tapeos_cap_1080p` (`0` por defecto para 4K nativo) junto con `nouveau.pstate=1` y montaje de `/sys/kernel/debug`.
  - **Espacio de usuario gráfico**: `libminigbm_gralloc.nouveau.so` y `libgbm.nouveau.so` *block-linear* (`tools/minigbm-nouveau/`) + HAL Vulkan nativo **`vulkan.nvk.so`** (`tools/nvk-android/`) con sincronización explícita `SYNC_FD` sobre DMA-BUF y `SkiaVk` (`skiavkthreaded`). En RTX 20/30/40 se activa automáticamente `NVreg_EnableGpuFirmware=1` con firmware GSP oficial.
- **AMD Radeon RX (`amdgpu` + Mesa RADV)** e **Intel Arc Dedicada (`xe` / `i915`)**:
  - Soporte desde GCN 1.0/1.1 (`si_support=1`, `cik_support=1` con bloqueo automático de `radeon`) hasta RDNA 4 + **`vulkan.radv.so`** (`tools/radv-android/`), y tarjetas dedicadas Intel Arc Alchemist (DG2) y Battlemage (BMG) con `mei_gsc`, `mei_pxp`, `mei_hdcp` e Intel PMT.
- **Servicios nativos y pulido de escritorio 4K**:
  - **Certificación Play Store e identidad `TapeOS`**: conserva intacto `ro.product.model` y la huella del recovery base para `DroidGuard`/GSF (evitando el error `DF-DFERH-01`), fuerza NTP y lanza `CheckinService` en User `0`/`10`, mostrando `TapeOS` mediante `ro.product.marketname`, `device_name` y `bluetooth_name`.
  - **Densidad EDID y brillo VESA DDC/CI (`tapeos_ddcci`)**: lectura del tamaño físico milimétrico en `/sys/class/drm/*/edid` para fijar `wm density` real, y demonio `tapeos_ddcci` (`tools/ddcci/`) que traduce el brillo de Android a órdenes I2C `0x37` VCP `0x10` en monitores compatibles u oculta el deslizador (`tapeos_patch_diag --hide-titan-brightness` + `tapeos-nobrightness-systemui.apk`) cuando no lo son.
  - **Ocultación completa de batería en sobremesa (`HIDE_BATTERY=auto`)**: cuando no existe batería de sistema, `hook.sh` inyecta cuatro overlays RRO firmados v2 (`tapeos-nobattery-{settings,systemui,framework,diagnostics}.apk`) y ejecuta `tapeos_patch_diag` (`tools/patch-diag/`) sobre `DiagnosticsPrebuilt.apk` preservando su firma APK v2/v3.
  - **Audio de placa base y `Line Out`**: `tapeos_lid_open` (`SW_LID=0`) evita el silenciamiento maestro y `audio/gen_config.sh` excluye `Line Out` de la detección de auriculares para eliminar el falso icono permanente en altavoces de escritorio.
  - **Arranque silencioso, tema propio y navegación de 3 botones**: `tapeos_splash` (`tools/splash/`) pinta `bootsplash.rle` sobre `/dev/fb0` (salvo que se pase `-v` en GRUB), enlazando con `bootanimation.zip`, tema oscuro esmeralda (`tapeos-theme-{framework,systemui}.apk`), `default_wallpaper.png`, barra de 3 botones (`navigation_mode=0`) e inglés `en-US` en el primer arranque.

## 3. Sistema de Perfiles Modulares (`framework/profiles/`)

Los **67 scripts POSIX `sh`** repartidos en 9 categorías (`cpu/`, `gpu/`, `wifi/`, `bt/`, `net/`, `storage/`, `audio/`, `input/`, `platform/`) son invocados por [`framework/runtime/load_profiles.sh`](../framework/runtime/load_profiles.sh) en cuatro fases estrictas:

1. **`early`**: ejecutada desde el `stage0.cpio` embebido antes de buscar la partición de sistema; carga controladoras NVMe/VMD, AHCI, PATA/IDE, SDHCI/UFS y microcódigo/CPU.
2. **`modopts`**: genera `/etc/modprobe.d/tapeos-profiles.conf` y `/etc/modprobe.conf` con parámetros finos (`enable_guc`, `ppfeaturemask`, `si_support=1`, `disable_clc=1`, `enable_autosuspend=0`) y *blacklists* de drivers conflictivos antes del sondeo PCI/USB.
3. **`load`**: tras enlazar `/lib/modules/$(uname -r)`, carga las cadenas de módulos en orden determinista (por ejemplo `realtek` antes de `r8169`, o `michael_mic` + `qrtr_mhi` antes de `ath12k`).
4. **`post`**: carga sub-módulos `op_mode` anunciados por firmware (`iwlmld`/`iwlmvm`), buses auxiliares, desbloquea `rfkill` por software y aplica ajustes post-sonda.

## 4. Emulación ISA y Seguridad en `full`

- **Emulación ISA**: las builds de escritorio de Google compilan espacio de usuario con instrucciones `GFNI`, `AVX-VNNI`, `SHA-NI`, `VAES`, `VPCLMULQDQ` y `AVX-IFMA`. El parche `framework/kernel/patches/isa_emu_patch` las emula en el manejador `#UD` del kernel, complementado con parches binarios verificados por SHA-256 para `SHA-NI` en rutas críticas (`patched/MANIFEST`). Se requiere **AVX2** en la CPU para `full`.
- **Seguridad declarada**: al no existir el chip físico GSC/Titan en un PC estándar, `hook.sh` sustituye Gatekeeper (`soft_gk`) y KeyMint por implementaciones en software, oculta StrongBox/Weaver/Secretkeeper en VINTF y opera con SELinux permisivo. No debe considerarse un enclave criptográfico certificado por hardware.

## 5. Estructura del repositorio

```text
TapeOS/
  docs/                        # ARQUITECTURA.md, COMPATIBILIDAD.md, INSTALACION_WINDOWS.md, MODULOS.md
  framework/
    editions/{free,full}/      # EDITION.json, MODULES.txt, tapeos.cfg, grub/grub.cfg (+ binarios locales)
    kernel/                    # configure_editions.py, make_edition_initramfs.py, build_editions.sh, patches/
    profiles/                  # catalog.json + 67 scripts .sh en 9 subdirectorios
    runtime/                   # stage0_init.sh, load_profiles.sh, hwdetect.sh, hook.sh, optimize.sh, audio/, display/
  tools/                       # detect_hardware.sh, test_profiles.sh, build_brand_assets.py, build_c_daemons.sh, epa-translate.py, nvk-android/, radv-android/, minigbm-nouveau/
  installer/windows/           # suite GUI/CLI PowerShell 5.1 sin WSL ni Docker para el usuario final
```

## 6. Licencias

- Código propio de TapeOS (framework, scripts de perfiles, parches de kernel, utilidades e instalador): **GNU GPLv3**.
- Android-x86 / AOSP: **Apache 2.0**.
- Mesa 3D / minigbm / Linux Kernel: **MIT / BSD / GPLv2**.
- Componentes de Google: propietarios de Google, descargados directamente de fuentes oficiales por el usuario final; TapeOS no los redistribuye ni está afiliado a Google.
