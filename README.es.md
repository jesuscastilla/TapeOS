<div align="center">

<img src="docs/assets/tapeos-logo.png" alt="TapeOS" width="140" />

# TapeOS

### Android de escritorio en tu PC, con identidad andaluza

<img src="docs/assets/tapeos-banner.png" alt="TapeOS Banner" width="760" />

**Tres paquetes del Framework que el instalador elige segun tu hardware y tus preferencias - TapeOS Free (sin Google), TapeOS Integrada y TapeOS Dedicada - con sus imagenes .img generadas por tools/make_tapeos_image.sh.**

[![License: GPL v3](https://img.shields.io/badge/License-GPL_v3-blue.svg)](LICENSE)
[![Free: Bliss OS FOSS (AOSP 13/14)](https://img.shields.io/badge/Free-Bliss%20OS%20FOSS%20(AOSP%2013%2F14)-brightgreen.svg)]()
[![iGPU: Multi-Recovery](https://img.shields.io/badge/iGPU-Intel%20%2F%20AMD%20Integrada-informational.svg)]()
[![dGPU: Dedicada](https://img.shields.io/badge/dGPU-NVIDIA%20NVK%20%2F%20AMD%20RADV%20%2F%20Arc-blueviolet.svg)]()
[![Estado: v2.0.0-alpha.5](https://img.shields.io/badge/Estado-v2.0.0--alpha.5-orange.svg)]()

[Estado](#estado-del-proyecto) •
[Visión General](#visión-general) •
[Las tres variantes](#las-tres-variantes) •
[Edición Gráfica Dedicada](#edición-gráfica-dedicada) •
[Arquitectura y Perfiles](#arquitectura-y-perfiles) •
[Instalador Windows](#instalador-windows) •
[Requisitos](#requisitos) •
[Estado y roadmap](#estado-y-roadmap) •
[Estructura](#estructura-del-repositorio) •
[Créditos y licencias](#créditos-y-licencias)

</div>

> **Idioma / Lengua:** [Andalûh (EPA)](README.md) · [Español](README.es.md)

---

## Estado del proyecto

> **TapeOS v2.0.0-alpha.5 (30-11-2026).** El Framework de arranque con **Linux 6.18.21**, los **67 perfiles modulares de hardware** (`framework/profiles/`) y los tres paquetes compilados (**Free**, **Gráficos Integrados** y **Gráficos Dedicados** con Vulkan nativo NVK/RADV) ya están construidos, publicados en GitHub Releases e integrados en el repositorio. El instalador de Windows v2 (GUI/CLI/EXE) ya esta conectado al catalogo de hardware y a las tres ediciones; se publica en cada commit en GitHub Releases.

---

## Visión General

**TapeOS** es un sistema operativo propio nacido en Andalucía, publicado como software libre (GPLv3). Convierte ordenadores x86_64 — desde portátiles clásicos con BIOS MBR hasta equipos de sobremesa y estaciones gaming de última generación — en equipos **Android de escritorio** con ventanas libres, multitarea y aplicaciones nativas, organizado en tres paquetes del Framework que el instalador/grabador elige automaticamente al analizar tu hardware:

- **TapeOS Free (`free`)**: base AOSP moderna **Bliss OS 16 / Bliss OS Zenith FOSS** (Android 13 / 14 AOSP para x86_64, Apache 2.0, `system.efs` EROFS), 100 % libre de servicios de Google (cuenta local, escritorio con barra de tareas y ventanas libres, F-Droid y Aurora Droid), con reserva automática a Android-x86 clásico en procesadores anteriores a `SSE4.2`. Arranca tanto en **BIOS MBR Legacy** como en **UEFI x64** sin requerir `AVX2`.
- **TapeOS Gráficos Integrados (`igpu`)**: base **Aluminium OS / GoogleBook OS** con **selección multi-recovery oficial** (`moonstone`, `ruby` Lenovo, `lapis` ASUS, `mica` Dell XPS y `quartz` HP), Google Play y Gemini, optimizada para portátiles, convertibles 2-en-1 y mini-PCs con gráficas integradas **Intel** (`i915` / `xe` Xe2) o **AMD Radeon APU** (`amdgpu` Vega..RDNA3.5), NPUs de IA, SoundWire/SOF y Wi-Fi 7.
- **TapeOS Gráficos Dedicados (`dgpu`)**: nuestra variante avanzada con **recovery `moonstone` (build R6) por defecto** (o cualquiera de los cinco recoveries oficiales a elección) para **PCs de sobremesa, estaciones de trabajo y portátiles gaming híbridos (Optimus / MUX)** con tarjetas dedicadas **NVIDIA GeForce GTX/RTX** (HAL Vulkan nativo **Mesa NVK**), **AMD Radeon RX** (HAL Vulkan **Mesa RADV**) e **Intel Arc**, ocultación automática de batería en sobremesa y soporte completo de periféricos y redes de alto rendimiento.

Todos los componentes propios de TapeOS (instalador, kernels, initramfs, perfiles de hardware, parches y herramientas) son software libre bajo GPLv3. Los componentes de Google son propietarios de Google y **solo se descargan limpios de sus fuentes oficiales en el equipo del usuario; TapeOS no los aloja, no los redistribuye ni está afiliado a Google**.

---

## Las tres variantes

| Característica | **TapeOS Free** (`free`) | **TapeOS Integrada** (`igpu`) | **TapeOS Dedicada** (`dgpu`) |
|---|---|---|---|
| **Kernel** | `6.18.21-tapeos-free` (~2.334 módulos) | `6.18.21-tapeos-igpu` (~1.995 módulos) | `6.18.21-tapeos-dgpu` (~2.126 módulos) |
| **Base del sistema** | [Bliss OS FOSS](https://blissos.org/) (Android 13/14 AOSP, Apache 2.0; reserva Android-x86 pre-SSE4.2) | Multi-recovery oficial: **`moonstone`**, Lenovo `ruby`, ASUS `lapis`, Dell `mica`, HP `quartz` | Multi-recovery oficial (**`moonstone` R6** por defecto en sobremesa/`dgpu`) |
| **Servicios de Google** | Ninguno (cuenta local, Aurora Store, F-Droid) | Google Play Store, Gemini y servicios Google | Google Play Store, Gemini y servicios Google |
| **Firmware de arranque** | **BIOS MBR Legacy** + UEFI x64 | UEFI x64 (+ híbrido MBR) | UEFI x64 (+ híbrido MBR) |
| **Requisito de CPU** | Cualquier x86_64 (sin requisito AVX2) | x86_64 con **AVX2** (ISA reciente emulada) | x86_64 con **AVX2** (ISA reciente emulada) |
| **Gráficas cubiertas** | Intel GMA500/i915/Xe, Radeon TeraScale/GCN, Nouveau, VESA | Intel UHD/Iris Xe/Arc iGPU (`i915`/`xe`), AMD APU Vega..RDNA3.5 | **NVIDIA Maxwell..Ada (`nouveau` + NVK)**, **AMD RX (`amdgpu` + RADV)**, **Intel Arc** |
| **Público objetivo** | Portátiles rescatados (Vaio MBR, Core 2), soberanía digital | Portátiles modernos, ultrabooks, 2-en-1 y mini-PCs | PCs de sobremesa, torres gaming, workstations y portátiles Optimus |

Las tres variantes comparten el mismo modelo **Late-Binding**: TapeOS únicamente distribuye su Framework ligero (GRUB + kernel + `stage0` initramfs + árbol de módulos + scripts de perfilado y parches en vivo), mientras que la imagen base se descarga intacta de su servidor oficial.

---

## Edición Gráfica Dedicada

La variante **`dgpu`** incorpora un trabajo profundo de ingeniería en kernel, *gralloc* y drivers Vulkan para ejecutar el escritorio Android acelerado por hardware en ordenadores de sobremesa y portátiles con GPU dedicada, donde la imagen original solo contemplaba gráficas integradas Intel:

- **NVIDIA GeForce GTX 900 / 1000 y RTX 20 / 30 / 40 (`nouveau` + Mesa NVK)**:
  - **HAL Vulkan nativo `vulkan.nvk.so`**: compilado desde Mesa para Android 17 con sincronización explícita de vallas DMA-BUF (`SYNC_FD` import/export en WSI headless) y renderizado nativo **SkiaVk** (`skiavkthreaded`) con triple *buffering*, eliminando la traducción intermedia OpenGL ES -> ANGLE.
  - **Asignador gráfico `minigbm` nativo para `nouveau`**: `libminigbm_gralloc.nouveau.so` y `libgbm.nouveau.so` con distribución *block-linear* óptima en VRAM y permisos `DRM_RENDER_ALLOW` sobre nodos de renderizado.
  - **Pipeline KMS sin artefactos ni *tearing***: traspaso limpio desde `sysfb`/`simpledrm`, desactivación del plano overlay pre-Volta `ovly507e` (que causaba cortes de imagen y rectángulos negros por `OPAQUE_SUSPEND_BASE`), manteniendo el plano primario con VSync y el cursor por hardware 256x256 sin latencia.
  - **Modo inteligente 1080p@60Hz en Maxwell/Pascal**: las GPUs GTX serie 900 sin reclocking dinámico PMU fijan automáticamente salidas HDMI/DP externas a 1920x1080@60Hz para multiplicar por cuatro la fluidez frente a 4K@30Hz (desbloqueable desde la entrada 4K del menú GRUB con `nouveau.tapeos_cap_1080p=0`). En Turing, Ampere y Ada (RTX 20/30/40) se activa el firmware oficial **NVIDIA GSP** con reclocking completo.
- **AMD Radeon RX (`amdgpu` + Mesa RADV)**:
  - Soporte desde **GCN 1.0/1.1** (`si_support=1`, `cik_support=1` con bloqueo automático del driver legado `radeon`) pasando por Polaris y Vega hasta **RDNA 1 / 2 / 3 / 4**, acompañado del HAL Vulkan nativo **`vulkan.radv.so`** y `minigbm` lineal.
- **Intel Arc Dedicada (`xe` / `i915`)**:
  - Soporte para tarjetas dedicadas Alchemist (serie A) y Battlemage (serie B), incluyendo módulos `mei_gsc`, `mei_pxp`, `mei_hdcp` y telemetría Intel PMT.
- **Experiencia real de PC de sobremesa**:
  - **Sin interfaz de batería en torres y mini-PCs**: `hook.sh` detecta si el equipo tiene chasis DMI de sobremesa o carece de batería de sistema (ignorando baterías no presentes `present=0` y periféricos USB/HID/Bluetooth) e inyecta tres overlays estáticos RRO firmados (`tapeos-nobattery-*.apk`, incluyendo `status_bar_composable_battery_icon_height=0dp` sobre `UnifiedBattery`) que ocultan el icono en `DesktopStatusBar` y Quick Settings, el menú Batería en Ajustes y los avisos de batería baja.
  - **Audio de sobremesa desbloqueado**: el demonio ligero `tapeos_lid_open` expone un interruptor virtual de tapa abierta (`SW_LID=0`) en placas base de escritorio para impedir que el gestor de escritorio silencie las salidas analógicas, USB o Bluetooth, mientras `audio/gen_config.sh` selecciona automáticamente el códec de la placa base frente a los nodos HDMI de la gráfica dedicada.
  - **Wi-Fi 7 con arbitraje inteligente multi-tarjeta, LAN 2.5G/10G y periféricos gaming**: soporte completo para Qualcomm FastConnect 7800 (`ath12k` + Bluetooth USB `0489:e10a`), Intel BE200 (`iwlmld`), Realtek `rtw89` / `r8169` 2.5G-5G, mandos con vibración Force-Feedback y sensores térmicos `hwmon` de placas base y refrigeraciones líquidas; si el equipo presenta dos tarjetas Wi-Fi (p. ej. CNVi integrada + módulo Wi-Fi 7 M.2/PCIe), TapeOS activa automáticamente la más moderna y bloquea la secundaria para evitar conflictos en `wlan0`.

---

## Arquitectura y Perfiles

```text
  [ 1. Detección ]   [ 2. Edición + Perfiles ]   [ 3. Descarga ]   [ 4. Inyección ]    [ 5. Grabación ]
  PCI / USB / DMI     free | igpu | dgpu          Base oficial      Framework TapeOS    USB o .img listo
  CPU / BIOS-UEFI     + options=perfil1,perfil2   (sin modificar)   (GRUB+kernel+init)  (MBR o GPT/UEFI)
```

1. **Análisis de hardware**: el instalador inspecciona los IDs PCI/USB, flags de CPU (`sse4_2`, `avx2`), fabricante/chasis DMI y firmware (BIOS MBR o UEFI x64), contrastándolos contra [`framework/profiles/catalog.json`](framework/profiles/catalog.json) y el catálogo de bases y recoveries [`framework/bases/catalog.json`](framework/bases/catalog.json).
2. **Selección de imagen, recovery y perfiles**: escoge el paquete óptimo (`free`, `igpu` o `dgpu`), recomienda el recovery oficial más estable para el equipo (**`moonstone` R6** por defecto en sobremesa y `dgpu`, o `ruby`/`lapis`/`mica`/`quartz` según fabricante, siempre elegible por el usuario) — o **Bliss OS 16/Zenith FOSS** en `free` — y construye la lista exacta de perfiles entre los **67 scripts disponibles** en `framework/profiles/`.
3. **Descarga automática multi-servidor**: el propio instalador consulta en vivo y descarga de forma verificada (SHA-256 / SHA-1 / MD5 con reanudación HTTP Range) la imagen base limpia desde **Google (`dl.google.com`)**, **cros.tech**, **FydeOS / openFyde (`fydeos.io` / GitHub)** o **Android-x86 / Bliss OS FOSS (`sourceforge.net` / OSDN)** sin alterarla.
4. **Construcción del Framework e inyección Late-Binding**: el instalador extrae en flujo el sistema de la imagen descargada (`super.img`, `rootfs.img` de `ROOT-A` o `system.efs`/`.sfs` + `ramdisk.img`) y construye encima el Framework completo de TapeOS (GRUB dual MBR+UEFI, kernel `6.18.21-tapeos-*` con `stage0` embebido, árbol de módulos, firmware, drivers Vulkan y `options=...` / `PROFILES="..."`), generando directamente el pendrive arrancable o un archivo `.img` sin necesitar WSL ni Docker.
5. **Arranque en 4 fases**: durante el arranque, [`load_profiles.sh`](framework/runtime/load_profiles.sh) ejecuta las fases `early` (almacenamiento antes de montar raíz), `modopts` (parámetros y *blacklists* en `/etc/modprobe.d`), `load` (cadena ordenada de dependencias de módulos) y `post` (`op_mode`, desbloqueo `rfkill` y ajustes finales), respaldado por autodetección en vivo sobre `/sys` (`PROFILES_AUTO=1`).

### Cadena de arranque

```text
TapeOS Free (Bliss OS 16 / Zenith FOSS — Android 13/14 AOSP)
  BIOS MBR / UEFI x64  ->  GRUB TapeOS (options=...)  ->  6.18.21-tapeos-free + stage0 (system.efs)  ->  Android AOSP sin Google

TapeOS Integrada (igpu — Multi-Recovery: moonstone / ruby / lapis / mica / quartz)
  UEFI x64             ->  GRUB TapeOS (options=...)  ->  6.18.21-tapeos-igpu + stage0  ->  hook.sh  ->  Android de escritorio

TapeOS Dedicada (dgpu — moonstone R6 por defecto + NVK / RADV / Arc)
  UEFI x64             ->  GRUB TapeOS (options=...)  ->  6.18.21-tapeos-dgpu + stage0  ->  hook.sh  ->  Android de escritorio
```

Nota sobre CPUs en `igpu` y `dgpu`: las builds de escritorio de Google emplean instrucciones recientes (`GFNI`, `AVX-VNNI`, `SHA-NI`, `VAES`, `VPCLMULQDQ`, `AVX-IFMA`). El kernel de TapeOS incluye un emulador en el gestor `#UD` y parches binarios anclados por SHA-256 para arrancar también en procesadores anteriores a 2021 que dispongan de **AVX2** (Intel Haswell 4.ª gen+ / AMD Excavator y Zen+). Para equipos más antiguos sin AVX2, el instalador selecciona automáticamente **TapeOS Free**. Detalles técnicos: [`docs/ARQUITECTURA.md`](docs/ARQUITECTURA.md).

---

## Instalador Windows

El instalador analiza el hardware del equipo, descarga automáticamente la imagen base oficial del servidor elegido (**Google**, **cros.tech**, **FydeOS / openFyde** o **Android-x86**) y construye encima el Framework de TapeOS directamente en el pendrive o en un archivo `.img`, sin requerir WSL ni Docker:

```text
installer/windows/
  Run-Installer.cmd         # lanzador con elevacion automatica de permisos (UAC)
  TapeOS-Installer.ps1      # GUI interactiva redimensionable (Windows Forms)
  TapeOS-CLI.ps1            # asistente por consola (TUI)
  modules/
    InstallerCore.psm1      # orquestacion completa de descarga, construccion y grabacion
    FrameworkBuilder.psm1   # extraccion en flujo (.zip/.xz/.iso) y construccion nativa del Framework
    HardwareDetector.psm1   # escaneo PCI/USB/CPU/DMI y cruce con catalog.json
    BaseDownloader.psm1     # consulta en vivo y descarga verificada (Google, cros.tech, FydeOS, Android-x86)
    ImagePatcher.psm1       # localizacion de .img existentes y actualizacion de grub.cfg + tapeos.cfg
    UsbFlasher.psm1         # grabacion sector a sector (MBR Legacy o GPT/UEFI)
    BootManager.psm1        # generacion de grub.cfg (incl. mode=install) y tapeos.cfg
```

Guía paso a paso: [`docs/INSTALACION_WINDOWS.md`](docs/INSTALACION_WINDOWS.md).

---

## Requisitos

| Requisito | **TapeOS Free** (`free`) | **TapeOS Integrada** (`igpu`) | **TapeOS Dedicada** (`dgpu`) |
|---|---|---|---|
| **CPU** | x86_64 Intel/AMD (con o sin AVX2) | x86_64 con **AVX2** | x86_64 con **AVX2** |
| **Firmware** | BIOS MBR Legacy o UEFI x64 | UEFI x64 o BIOS MBR Legacy | UEFI x64 o BIOS MBR Legacy |
| **RAM** | 2 GB mínimo (4 GB recomendado) | 4 GB mínimo (8 GB recomendado) | 8 GB mínimo (16 GB recomendado) |
| **Almacenamiento** | USB 8 GB / Disco 16 GB | USB 16 GB / Disco 32 GB | USB 16 GB / Disco 32 GB |
| **Gráfica** | Intel GMA500/i915/Xe, AMD Radeon/AMDGPU, NVIDIA Nouveau, VESA | Intel Gen9+ (`i915`/`xe`), AMD APU (`amdgpu`) | NVIDIA GTX 900..RTX 40 (`NVK`), AMD RX (`RADV`), Intel Arc |
| **Secure Boot** | Desactivado | Desactivado | Desactivado |

Consulta el desglose completo de familias de hardware soportadas en [`docs/COMPATIBILIDAD.md`](docs/COMPATIBILIDAD.md).

---

## Estado y roadmap

| Componente | Estado |
|---|---|
| Documentación v2 (README ES/EPA, arquitectura, instalación, compatibilidad) | Completado |
| Catálogo `catalog.json` + 67 scripts modulares de perfiles de hardware | Completado (7/7 tests) |
| Paquete **Framework Free** (`6.18.21-tapeos-free`, MBR + UEFI, 2.334 módulos) | Compilado |
| Paquete **Framework Integrada** (`6.18.21-tapeos-igpu`, Intel/AMD iGPU, 1.995 módulos) | Compilado |
| Paquete **Framework Dedicada** (`6.18.21-tapeos-dgpu`, NVIDIA NVK + AMD RADV + Arc, 2.126 módulos) | Compilado |
| Hooks de sobremesa (ocultación de batería RRO, tapa virtual abierta, audio dinámico) | Completado |
| Instalador Windows v2 conectado a `catalog.json` y las 3 ediciones | Completado |

- [x] Framework Free: kernel Linux 6.18.21 + arranque dual MBR Legacy / UEFI + soporte de hardware clásico y actual.
- [x] Framework Integrada (`igpu`): kernel Linux 6.18.21 con emulación ISA + Intel `i915`/`xe` + AMD APU + SoundWire/SOF + Wi-Fi 7.
- [x] Framework Dedicada (`dgpu`): NVIDIA `nouveau` sin *tearing* + Vulkan **NVK** + `minigbm` + AMD **RADV** + Intel Arc + modo sobremesa sin batería.
- [x] Suite de 67 perfiles modulares de carga del kernel (`options=` / `PROFILES=`) y verificador automatizado (`tools/test_profiles.sh`).
- [x] Instalador Windows (GUI/CLI/EXE) conectado a `catalog.json` y a los tres paquetes del Framework.
- [ ] Identidad visual andaluza integrada en el escritorio (fondos, asistente de bienvenida).

---

## Estructura del repositorio

```text
TapeOS/
  docs/                        # arquitectura, instalación y matriz de compatibilidad
    assets/                    # logotipos y recursos gráficos
  framework/
    bases/                     # catalog.json (Bliss OS 16/Zenith FOSS + 5 recoveries oficiales: ruby, lapis, moonstone, mica, quartz)
    editions/                  # manifiestos, listas de módulos y plantillas GRUB (free, igpu, dgpu)
    kernel/                    # configurador Kconfig de las 3 ediciones, parches GPL y constructor stage0
    profiles/                  # catalog.json + 67 scripts modulares (cpu, gpu, wifi, bt, net, storage, audio, input, platform)
    runtime/                   # stage0_init.sh, load_profiles.sh, hwdetect.sh, hook.sh, optimize.sh, audio/ y overlays RRO
  tools/                       # fetch_base.py, make_tapeos_image.sh, detect_hardware.sh, test_profiles.sh, epa-translate.py y constructores NVK/RADV/minigbm/RRO
  README.md                    # documentación principal en andalûh (EPA)
  README.es.md                 # documentación maestra en español
  CHANGELOG.md
  LICENSE                      # GPLv3
```

*(Los binarios pesados compilados localmente — `BOOTX64.EFI`, `stage0.cpio`, árboles `.ko`, firmware y librerías `.so` — permanecen ignorados en Git y se empaquetan como artefactos de release del Framework).*

---

## Créditos y licencias

- **Bliss OS / Android-x86**: proyectos comunitarios ([BlissRoms / Bliss OS](https://blissos.org/) y [Chih-Wei Huang / Android-x86](https://www.android-x86.org/)) que portan AOSP moderno (Android 13/14 FOSS) y clásico a x86_64 bajo licencia Apache 2.0, usados como bases limpias en **TapeOS Free**.
- **AOSP**: Android Open Source Project (Apache 2.0 / GPLv2).
- **Aluminium OS / GoogleBook OS**: sistema de escritorio Android de Google, usado como base descargada en origen para las variantes **Integrada** y **Dedicada**. TapeOS es un proyecto independiente, **no afiliado a ni respaldado por Google**, y no redistribuye componentes propietarios de Google.
- **Mesa 3D (`NVK`, `RADV`, `ANV`) / minigbm / Linux Kernel**: drivers gráficos Vulkan/KMS, asignador de memoria gráfica y núcleo del sistema (MIT / BSD / GPLv2).
- **AndaluGeeks / [andaluh-py](https://github.com/andalugeeks/andaluh-py)**: transliteración español -> andalûh (EPA) empleada en la documentación.
- **DiploTech**: marca personal de Jesús Castilla, autora del proyecto TapeOS.

<p align="center">
  <img src="docs/assets/diplotech-logo.png" alt="DiploTech" width="120" />
</p>

---

## Licencia

TapeOS (código propio: instalador, framework, perfiles de hardware, parches y documentación) se distribuye bajo **GNU GPLv3**. Cada sistema base conserva su licencia original: Apache 2.0 para Android-x86/AOSP; los componentes de Google están sujetos a los términos de Google.
