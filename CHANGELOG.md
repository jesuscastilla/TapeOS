# Historial de Cambios (Changelog) — TapeOS

Todas las modificaciones notables de este proyecto se documentarán en este archivo.
El historial completo de la v1 (ChromeOS/Brunch/openFyde, hasta v1.0.0-alpha.56) permanece
en Git bajo los tags `v1.0.0-alpha.*`.

## [2.0.0-alpha.2] — 28-11-2026

### Framework Linux 6.18.21 en 3 variantes, edición Dedicada (NVK/RADV/Arc) y 67 perfiles modulares
- **Tres paquetes compilados del Framework (`framework/editions/{free,igpu,dgpu}/`)**:
  - **`free` (`6.18.21-tapeos-free`)**: 2.334 módulos compilados, arranque dual **BIOS MBR Legacy**
    (`mbr_boot.bin` + `core_gap.bin`) y UEFI x64, `SquashFS` + `ISO9660` + `OverlayFS` integrados,
    sin requisito `AVX2` y soporte completo para hardware clásico (PATA/IDE, SATA1/2, PCMCIA,
    FireWire, Sony Vaio MemoryStick, sonido AC'97/PCI, GMA500/Radeon/Nouveau, Wi-Fi y LAN clásicos)
    además de hardware actual.
  - **`igpu` (`6.18.21-tapeos-igpu`)**: 1.995 módulos compilados con emulación ISA (`GFNI`,
    `AVX-VNNI`, `SHA-NI`, `VAES`, `VPCLMULQDQ`, `AVX-IFMA`) para portátiles, 2-en-1 y mini-PCs con
    gráficos integrados Intel (`i915` + `xe` Xe2 + NPU `intel_vpu`) o AMD Radeon APU (`amdgpu`
    Vega..RDNA3.5 + NPU `amdxdna` + Vulkan **RADV**), audio SOF IPC3/IPC4 + SoundWire (`ACP6.3`/
    `ACP7.0`), cámaras IPU6, táctil Intel ISH/THC/AMD SFH, USB4/Thunderbolt y Wi-Fi 7.
  - **`dgpu` (`6.18.21-tapeos-dgpu`)**: 2.126 módulos compilados para PCs de sobremesa,
    workstations y portátiles gaming híbridos (Optimus/MUX):
    - **NVIDIA Maxwell..Ada**: kernel `nouveau` con handoff `sysfb`, `DRM_RENDER_ALLOW`, eliminación
      del plano overlay pre-Volta `ovly507e` (cero *tearing* ni huecos negros), modo automático
      1080p@60Hz en GPUs sin reclocking (`nouveau.tapeos_cap_1080p`), firmware GSP en RTX 20/30/40,
      `minigbm` block-linear y HAL **Vulkan nativo Mesa NVK** (`vulkan.nvk.so`) con sincronización
      `SYNC_FD` y `SkiaVk`.
    - **AMD Radeon RX (GCN 1.0..RDNA 4)**: `amdgpu` (`si_support=1`, `cik_support=1` y *blacklist*
      automática de `radeon`) + HAL **Vulkan nativo Mesa RADV** (`vulkan.radv.so`).
    - **Intel Arc Dedicada (Alchemist y Battlemage)**: `xe` / `i915` + MEI GSC/PXP/HDCP + PMT.
    - **Modo sobremesa**: ocultación automática de UI de batería mediante tres RRO firmados
      (`es.diplotech.tapeos.overlay.nobattery.*`), interruptor virtual de tapa abierta
      (`tapeos_lid_open`) para evitar el silenciamiento de audio, selección dinámica de tarjeta
      ALSA frente a salidas HDMI de la dGPU, Wi-Fi 7 Qualcomm `ath12k` (`0489:e10a`), LAN 2.5G-25G,
      RAID/HBA, sensores `hwmon` de placas/AIO y periféricos gaming con Force-Feedback.
- **Catálogo de bases modernas y soporte multi-recovery (`framework/bases/catalog.json` + `tools/fetch_base.py`)**:
  - **TapeOS Free actualizada a AOSP moderno**: adopción de **Bliss OS 16 / Bliss OS Zenith FOSS**
    (Android 13/14 AOSP, Apache 2.0, sin Google, contenedor `system.efs` EROFS soportado en
    `stage0_init.sh`), manteniendo Android-x86 9.0-r2 únicamente como reserva para CPUs sin `SSE4.2`.
  - **Soporte multi-recovery oficial en `igpu` y `dgpu`**: integración de los cinco recoveries
    oficiales (**`moonstone` R6** [por defecto en sobremesa y `dgpu`], `ruby` Lenovo, `lapis` ASUS,
    `mica` Dell XPS y `quartz` HP) con sincronización en vivo desde `production_recovery.json`.
- **Suite de 67 perfiles modulares de hardware (`framework/profiles/` + `catalog.json`)**:
  - Catálogo JSON v2.0 para el instalador/grabador y despachador `load_profiles.sh` en 4 fases
    (`early`, `modopts`, `load`, `post`) compatible con `options=` en `grub.cfg`, `PROFILES=` en
    `tapeos.cfg` y autodetección en vivo sobre `/sys`.
  - Herramientas `tools/detect_hardware.sh` (`--json`) y `tools/test_profiles.sh` (7/7 pruebas).
- **Documentación actualizada**: `README.es.md`, `README.md` (EPA), `docs/ARQUITECTURA.md`,
  `docs/COMPATIBILIDAD.md` y `docs/INSTALACION_WINDOWS.md` actualizados con las tres variantes y la
  edición dedicada completa.

## [2.0.0-alpha.3] — 28-11-2026

### Instaladores multiplataforma, arranque fiable y saneamiento

- **Instalador Windows reconstruido (solo espanol, PS 5.1, sin WSL)**: GUI `TapeOS-Installer.ps1`, CLI `TapeOS-CLI.ps1`, lanzador elevado `Run-Installer.cmd`, orquestador `InstallerCore.psm1` y empaquetador EXE `tools/build-exe.ps1` (ps2exe + icono + ZIP).
- **Nuevos instaladores Linux y macOS (universal)**: `installer/linux/tapeos-installer.sh` y `installer/macos/tapeos-installer.sh` con deteccion de hardware, seleccion de edicion, descarga con SHA-256 y grabacion segura con confirmacion.
- **Imagenes anteriores retiradas** de `dist/` (pre-fusion); nuevo catalogo `installer/assets/images.json` + `tapeos-config.json` (imagesBaseUrl) para las 3 ediciones.
- **MODE fiable en stage0**: `boot|live|ask` arrancan Android; `install` ejecuta `install.sh` con error explicito si falta. `make_tapeos_image.sh --persist N_GB` crea la particion ext4 `TAPEOS_DATA` y `--looper` la exige.
- **Instalador a disco interno nuevo** (`framework/runtime/install.sh`): GPT/UEFI (completo o dual-boot con `sfdisk --append`) y MBR Legacy con sector GRUB, confirmacion por identificador de disco, copia verificada y entrada `efibootmgr`.
- **ImagePatcher estricto**: sin fallbacks silenciosos a otras ediciones; asignacion automatica de letra a la ESP y escritura de `grub.cfg`/`tapeos.cfg` con los perfiles detectados.
- **Deteccion y descargas corregidas**: HardwareDetector con CPUID fail-safe, firmware UEFI/BIOS via registro + bcdedit + Get-ComputerInfo, clasificacion AMD por Device ID, almacenamiento derivado de controladores y MBR soportado por las tres ediciones; descargas con reanudacion (HTTP Range) y verificacion SHA-256/MD5 en PowerShell y Python.
- **Base Free construible**: `tools/iso_extract.py` (ISO9660 puro sin dependencias) y `tools/fetch_base.py` extrae `system.efs/.sfs/.img` y registra/verifica SHA-256.
- **Documentacion**: recuentos reales de modulos (2.334/1.995/2.126), MBR en las tres ediciones, sin restos de branding ajeno, `test_profiles.sh` exige 67 perfiles y nuevo `docs/MODULOS.md` generado por `tools/gen_module_report.py` (modulos faltantes por edicion).
- **CI de release continua**: `.github/workflows/release.yml` compila el EXE, empaqueta Windows/Linux/macOS y publica ejecutables + CHANGELOG en GitHub Releases en cada commit a `main` (tag `latest-build`).
- **Marca**: logos de `images/` integrados (banner, icono, bandeja) en GUI, EXE y documentacion.

## [2.0.0-alpha.1] — 27-11-2026

### Cambio de base y reconstrucción del repositorio
- **Reset total del repositorio**: se elimina el código y la documentación de la v1
  (ChromeOS / Brunch / openFyde), conservando el historial en Git, la licencia GPLv3 y el
  material de firma local.
- **Nueva base de la edición Free**: Android-x86 (AOSP para x86, Apache 2.0), sin Google.
- **Nueva base de la edición estándar**: Aluminium OS / GoogleBook OS (sistema de escritorio
  Android de Google).
- **Documentación v2 reescrita**: README (español + andalûh EPA), `docs/ARQUITECTURA.md`,
  `docs/INSTALACION_WINDOWS.md`, `docs/COMPATIBILIDAD.md`, REGLAS y CONTEXT actualizados.
