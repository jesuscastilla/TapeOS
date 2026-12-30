<div align="center">

<img src="docs/assets/tapeos-logo.png" alt="TapeOS" width="140" />

# TapeOS

### Android de escritorio en tu PC, con identidad andaluza

<img src="docs/assets/tapeos-banner.png" alt="TapeOS Banner" width="760" />

**Dos ediciones oficiales que configuran automaticamente tu grafica integrada o dedicada segun tu hardware - TapeOS Free (sin servicios de Google) y TapeOS Completa (con servicios de Google) - con instalador nativo y generador framework/assemble/make_tapeos_image.sh.**

[![License: GPL v3](https://img.shields.io/badge/License-GPL_v3-blue.svg)](LICENSE)
[![Free: sin Google](https://img.shields.io/badge/Free-Sin%20Google-brightgreen.svg)]()
[![Full: con Google (NVK/RADV/Arc)](https://img.shields.io/badge/Full-Con%20Google%20(NVK%2FRADV%2FArc)-blueviolet.svg)]()
[![Estado: v2.5.0-alpha.2](https://img.shields.io/badge/Estado-v2.5.0--alpha.2-orange.svg)]()

[Estado](#estado-del-proyecto) ·
[Vision General](#visión-general) ·
[Las dos ediciones](#las-dos-ediciones) ·
[Gráficos y Escritorio 4K](#gráficos-y-escritorio-4k) ·
[Arquitectura y direccion](#arquitectura-y-dirección) ·
[Instalador Windows](#instalador-windows) ·
[Requisitos](#requisitos) ·
[Estado y roadmap](#estado-y-roadmap) ·
[Estructura](#estructura-del-repositorio) ·
[Créditos y licencias](#créditos-y-licencias)

</div>

> **Idioma / Lengua:** [Andalûh (EPA)](README.md) · [Español](README.es.md)

---

## Estado del proyecto

> **TapeOS v2.0.0-alpha.7 lanzada (06-12-2026) y linea v2.5 iniciada (Fase 0, `v2.5.0-alpha.1`).** El Framework de arranque con **Linux 6.18.21**, los **67 perfiles modulares de hardware** (`framework/base/profiles/`), los **7 overlays RRO firmados**, los demonios nativos de escritorio (`tapeos_splash`, `tapeos_ddcci`, `tapeos_patch_diag`, `tapeos_lid_open`) y las **dos ediciones unificadas** (**TapeOS Free** sin servicios de Google y **TapeOS Completa** con servicios de Google y Vulkan nativo NVK/RADV) estan construidos e integrados con el asistente de instalacion de Windows en 3 pasos. La linea v2.5 aporta la **nueva arquitectura por capas**, el **modelo hibrido** (Free compilado desde AOSP + Android-Generic, Full sobre GoogleBook OS) y la **integritad de artefactos validada automaticamente**.

---

## Visión General

**TapeOS** es un sistema operativo propio nacido en Andalucía, publicado como software libre (GPLv3). Convierte ordenadores x86_64 — desde portátiles clásicos con BIOS MBR hasta equipos de sobremesa 4K y estaciones gaming de última generación — en equipos **Android de escritorio** con ventanas libres, multitarea y aplicaciones nativas, organizado en **dos ediciones oficiales** que configuran automáticamente la tarjeta gráfica integrada o dedicada al analizar tu hardware:

- **TapeOS Free (`free`)**: edición libre **sin servicios de Google**. Hoy basada en AOSP moderno **Bliss OS 16 / Bliss OS Zenith FOSS** (Android 13/14 AOSP para x86_64, Apache 2.0, `system.efs` EROFS), con cuenta local, F-Droid y Aurora Droid, y reserva automática a Android-x86 clásico en procesadores anteriores a `SSE4.2`. Arranca tanto en **BIOS MBR Legacy** como en **UEFI x64** sin requerir `AVX2`. Direccion aprobada: compilarse desde **AOSP + Android-Generic** como plataforma propia 100 % FOSS (ver [Arquitectura y direccion](#arquitectura-y-dirección)).
- **TapeOS Completa (`full`)**: edición completa **con servicios de Google, Play Store y Gemini** sobre base **Aluminium OS / GoogleBook OS** con **selección multi-recovery oficial** (**`moonstone` R6** por defecto en sobremesa y GPU dedicada, Lenovo `ruby`, ASUS `lapis`, Dell XPS `mica` y HP `quartz`). Unifica en un único paquete tanto equipos con gráficas integradas **Intel** (`i915` / `xe` Xe2) o **AMD Radeon APU** (`amdgpu` Vega..RDNA3.5), NPUs de IA, SoundWire/SOF y Wi-Fi 7, como PCs de sobremesa, estaciones de trabajo y portátiles gaming híbridos (Optimus / MUX) con tarjetas dedicadas **NVIDIA GeForce GTX/RTX** (HAL Vulkan nativo **Mesa NVK**), **AMD Radeon RX** (HAL Vulkan **Mesa RADV**) e **Intel Arc** (aceptando `igpu` y `dgpu` como alias retrocompatibles).

Todos los componentes propios de TapeOS (instalador, kernels, initramfs, perfiles de hardware, demonios, parches y herramientas) son software libre bajo GPLv3. Los componentes de Google son propietarios de Google y **solo se descargan limpios de sus fuentes oficiales en el equipo del usuario; TapeOS no los aloja, no los redistribuye ni está afiliado a Google**.

---

## Las dos ediciones

| Característica | **TapeOS Free** (`free`) | **TapeOS Completa** (`full`) |
|---|---|---|
| **Kernel** | `6.18.21-tapeos-free` (~2.334 módulos) | `6.18.21-tapeos-full` (~2.126 módulos) |
| **Base del sistema** | **Bliss OS FOSS** (Android 13/14 AOSP; reserva Android-x86 pre-SSE4.2). En transicion a **AOSP + Android-Generic** | Multi-recovery oficial: **`moonstone` R6** (sobremesa/dGPU), Lenovo `ruby`, ASUS `lapis`, Dell `mica`, HP `quartz` |
| **Servicios de Google** | Ninguno (cuenta local, Aurora Store, F-Droid) | Google Play Store, Gemini y servicios Google |
| **Firmware de arranque** | **BIOS MBR Legacy** + UEFI x64 | UEFI x64 (+ híbrido MBR) |
| **Requisito de CPU** | Cualquier x86_64 (sin requisito AVX2) | x86_64 con **AVX2** (ISA reciente emulada) |
| **Gráficas cubiertas** | Intel GMA500/i915/Xe, AMD Radeon/AMDGPU, NVIDIA Nouveau, VESA | **Intel UHD/Iris Xe/Arc (`i915`/`xe`)**, **AMD APU y RX (`amdgpu` + RADV)**, **NVIDIA Maxwell..Ada (`nouveau` + NVK)** |
| **Público objetivo** | Equipos sin Google, soberanía digital y portátiles clásicos o actuales | Portátiles modernos, 2-en-1, mini-PCs, PCs de sobremesa 4K, workstations y gaming |

> Nota: el paquete actual de `full` conserva el kernel heredado `6.18.21-tapeos-dgpu` compilado antes de la unificacion; la Fase 1 lo recompila como `6.18.21-tapeos-full`. `framework/flavors/full/EDITION.json` refleja siempre el binario real.

Ambas ediciones comparten el mismo modelo **Late-Binding** hoy: TapeOS únicamente distribuye su Framework ligero (GRUB + kernel + `stage0` initramfs + árbol de módulos + scripts de perfilado y parches en vivo), mientras que la imagen base se descarga intacta de su servidor oficial. Con la plataforma AOSP, `free` publicara ademas sus propios payloads de sistema.

---

## Gráficos y Escritorio 4K

El Framework de TapeOS incorpora ingeniería específica en kernel, *gralloc*, drivers Vulkan y servicios nativos para ofrecer una experiencia real de ordenador de escritorio tanto con gráficas integradas como con GPU dedicada:

- **NVIDIA GeForce GTX 900 / 1000 y RTX 20 / 30 / 40 (`nouveau` + Mesa NVK)**:
  - **HAL Vulkan nativo `vulkan.nvk.so` en `full`**: compilado desde Mesa con sincronización explícita de vallas DMA-BUF (`SYNC_FD` import/export en WSI headless) y renderizado nativo **SkiaVk** (`skiavkthreaded`) con triple *buffering*, eliminando la traducción intermedia OpenGL ES -> ANGLE.
  - **Asignador gráfico `minigbm` y separación KMS/Render en `free`**: `libminigbm_gralloc.nouveau.so` y `libgbm.nouveau.so` con distribución *block-linear* en VRAM, permisos `DRM_RENDER_ALLOW` y separación estricta entre el nodo maestro KMS (`card*`) y el nodo de renderizado (`renderD*`) para arrancar sin bloqueos en `TapeOS Free`.
  - **Pipeline KMS sin artefactos, 4K nativo y reclocking**: traspaso limpio desde `sysfb`/`simpledrm`, eliminación del plano overlay pre-Volta `ovly507e` (cero *tearing*), resolución nativa 4K desbloqueada (`nouveau.tapeos_cap_1080p=0`), soporte `nouveau.pstate=1` con `debugfs` en Maxwell y firmware oficial **NVIDIA GSP** en Turing, Ampere y Ada (RTX 20/30/40).
- **AMD Radeon APU y RX (`amdgpu` + Mesa RADV)** e **Intel Iris Xe / Arc (`i915` / `xe`)**:
  - Soporte completo desde **GCN 1.0/1.1** (`si_support=1`, `cik_support=1`) hasta **RDNA 1 / 2 / 3 / 4** y APUs Strix Point con HAL Vulkan **`vulkan.radv.so`**, más gráficas Intel integradas hasta Lunar/Panther Lake Xe2 y tarjetas dedicadas **Intel Arc** Alchemist y Battlemage (`mei_gsc`, `mei_pxp`, `mei_hdcp`), incluyendo NPUs `intel_vpu` y `amdxdna`.
- **Experiencia pulida de PC de sobremesa**:
  - **Densidad automática por EDID y brillo externo DDC/CI**: cálculo automático de `wm density` a partir de los milímetros físicos reales del monitor en `/sys/class/drm/*/edid`, y control real del brillo de monitores externos mediante **VESA DDC/CI** (`tapeos_ddcci` sobre VCP `0x10`), ocultando automáticamente el deslizador cuando el monitor no lo soporta.
  - **Sin interfaz de batería en torres y mini-PCs**: detección por chasis DMI y `/sys/class/power_supply` que activa overlays RRO firmados (`tapeos-nobattery-*.apk`) y `tapeos_patch_diag` para ocultar cualquier indicador de batería en la barra de estado, Ajustes y la app *Diagnóstico*, respetando siempre los portátiles.
  - **Audio de placa base sin falso icono de auriculares**: `tapeos_lid_open` mantiene `SW_LID=0` para evitar silenciamientos, mientras `audio/gen_config.sh` prioriza el códec analógico frente al HDMI de la dGPU y excluye `Line Out` de la detección de auriculares para no mostrar un icono permanente con altavoces de escritorio.
  - **Arranque silencioso, tema propio y navegación de escritorio**: arranque gráfico limpio con `tapeos_splash` y `bootanimation.zip` (reservando los mensajes del kernel al parámetro `-v` en GRUB), tema oscuro esmeralda con fondo oficial `default_wallpaper.png`, barra clásica de 3 botones sin gestos táctiles forzados, desactivación de giro automático en PCs sin acelerómetro y arbitraje inteligente multi-tarjeta en redes **Wi-Fi 7** (`ath12k`, `iwlmld`, `rtw89`, `mt7925`) y LAN 2.5G-25G.

---## Arquitectura y dirección

TapeOS evoluciona hacia una **arquitectura en cuatro capas ortogonales** con **modelo hibrido**:

1. **Base comun inmutable**: el runtime completo (`stage0_init.sh`, `hook.sh`, `load_profiles.sh`, demonios nativos, overlays RRO) es el mismo para ambas ediciones; la diferenciacion se hace por deteccion en vivo.
2. **Flavors ligeros**: `framework/flavors/{free,full}/` declaran solo las diferencias (manifiesto, modulos, fragmento de kernel, configuracion de arranque).
3. **Kernel desacoplado**: un unico `base.config` + `free.fragment` / `full.fragment` fusionados con `merge_config.sh`.
4. **Ensamblador independiente**: un unico generador de imagen consume el **contrato comun de artefactos** (payload + kernel + firmware + runtime + arranque), sin importar el origen del payload.

| Artefacto | `free` | `full` |
|---|---|---|
| Payload de sistema | `system.efs` + `vendor.efs` + `product.efs` (AOSP/Android-Generic) o Bliss OS | `super.img` extraido de GoogleBook OS |
| Kernel | `BOOTX64.EFI`, `stage0.cpio`, `modules/`, `EDITION.json` | Identico |
| Firmware | `firmware_free.efs` | `firmware_full.efs` |
| Runtime | stage0, hook, perfiles, demonios, RRO | Identico |
| Arranque | MBR Legacy + UEFI x64 | UEFI x64 (+ MBR opcional) |

- **`free`** pasara de Late-Binding (Bliss OS) a **platform build propio** (AOSP + Android-Generic), 100 % FOSS y con control total del sistema. Guia del entorno: [`docs/PLATAFORMA_FREE.md`](docs/PLATAFORMA_FREE.md).
- **`full`** se mantiene sobre **GoogleBook OS** descargado limpio en destino, preservando Play Store y certificacion sin redistribuir GMS.
- Numeracion: **v2.5** (capas, integridad y fuentes unicas) -> **v2.6** (free AOSP reproducible) -> **v3.0** (consolidacion). Detalles: [`docs/ARQUITECTURA.md`](docs/ARQUITECTURA.md).

### Pipeline de instalacion (Late-Binding)

```text
  [ 1. Detección ]   [ 2. Edición + Perfiles ]   [ 3. Descarga ]   [ 4. Inyección ]    [ 5. Grabación ]
  PCI / USB / DMI     free | full                 Base oficial      Framework TapeOS    USB o .img listo
  CPU / BIOS-UEFI     + options=perfil1,perfil2   (sin modificar)   (GRUB+kernel+init)  (MBR o GPT/UEFI)
```

1. **Análisis de hardware**: el instalador inspecciona los IDs PCI/USB, flags de CPU (`sse4_2`, `avx2`), fabricante/chasis DMI y firmware (BIOS MBR o UEFI x64), contrastándolos contra [`framework/base/profiles/catalog.json`](framework/base/profiles/catalog.json) y el catálogo de bases y recoveries [`framework/assemble/bases/catalog.json`](framework/assemble/bases/catalog.json).
2. **Selección de edición, recovery y perfiles**: escoge la edición adecuada (`free` o `full`), recomienda el recovery oficial más estable para el equipo (**`moonstone` R6** por defecto en sobremesa y GPU dedicada, o `ruby`/`lapis`/`mica`/`quartz` según fabricante) — o **Bliss OS 16/Zenith FOSS** en `free` — y construye la lista exacta de perfiles entre los **67 scripts disponibles** en `framework/base/profiles/`.
3. **Descarga automática multi-servidor**: el propio instalador consulta en vivo y descarga de forma verificada (SHA-256 / SHA-1 / MD5 con reanudación HTTP Range) la imagen base limpia desde **Google (`dl.google.com`)**, **cros.tech**, **FydeOS / openFyde (`fydeos.io` / GitHub)** o **Android-x86 / Bliss OS FOSS (`sourceforge.net` / OSDN)** sin alterarla.
4. **Construcción del Framework e inyección Late-Binding**: el instalador extrae en flujo el sistema de la imagen descargada (`super.img`, `rootfs.img` de `ROOT-A` o `system.efs`/`.sfs` + `ramdisk.img`) y construye encima el Framework completo de TapeOS (GRUB dual MBR+UEFI, kernel `6.18.21-tapeos-*` con `stage0` embebido, árbol de módulos, firmware, drivers Vulkan y `options=...` / `PROFILES="..."`), generando directamente el pendrive arrancable o un archivo `.img` sin necesitar WSL ni Docker.
5. **Arranque en 4 fases**: durante el arranque, [`load_profiles.sh`](framework/base/runtime/load_profiles.sh) ejecuta las fases `early` (almacenamiento antes de montar raíz), `modopts` (parámetros y *blacklists* en `/etc/modprobe.d`), `load` (cadena ordenada de dependencias de módulos) y `post` (`op_mode`, desbloqueo `rfkill` y ajustes finales), respaldado por autodetección en vivo sobre `/sys` (`PROFILES_AUTO=1`).

### Cadena de arranque

```text
TapeOS Free (sin servicios de Google — Bliss OS 16 / Zenith FOSS AOSP; futuro AOSP + Android-Generic)
  BIOS MBR / UEFI x64  ->  GRUB TapeOS (options=...)  ->  6.18.21-tapeos-free + stage0 (system.efs)  ->  Android AOSP de escritorio

TapeOS Completa (full — con servicios de Google: moonstone / ruby / lapis / mica / quartz + iGPU & NVK/RADV/Arc)
  UEFI x64             ->  GRUB TapeOS (options=...)  ->  6.18.21-tapeos-full + stage0  ->  hook.sh  ->  Android de escritorio
```

Nota sobre CPUs en `full`: las builds de escritorio de Google emplean instrucciones recientes (`GFNI`, `AVX-VNNI`, `SHA-NI`, `VAES`, `VPCLMULQDQ`, `AVX-IFMA`). El kernel de TapeOS incluye un emulador en el gestor `#UD` y parches binarios anclados por SHA-256 para arrancar también en procesadores anteriores a 2021 que dispongan de **AVX2** (Intel Haswell 4.ª gen+ / AMD Excavator y Zen+). Para equipos más antiguos sin AVX2 o usuarios que prefieran un sistema sin Google, el instalador ofrece **TapeOS Free**. Detalles técnicos: [`docs/ARQUITECTURA.md`](docs/ARQUITECTURA.md).

---

## Instalador Windows

El instalador analiza el hardware del equipo, descarga automáticamente la imagen base oficial del servidor elegido (**Google**, **cros.tech**, **FydeOS / openFyde** o **Android-x86**) y construye encima el Framework de TapeOS directamente en el pendrive o en un archivo `.img`, sin requerir WSL ni Docker. En la linea v2.5 pasa a ser **agnostico del proveedor** (`--source=aosp|googlebook|androidx86`), consumiendo el contrato comun de artefactos:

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

| Requisito | **TapeOS Free** (`free`) | **TapeOS Completa** (`full`) |
|---|---|---|
| **CPU** | x86_64 Intel/AMD (con o sin AVX2) | x86_64 con **AVX2** |
| **Firmware** | BIOS MBR Legacy o UEFI x64 | UEFI x64 o BIOS MBR Legacy |
| **RAM** | 2 GB mínimo (4 GB recomendado) | 4 GB mínimo en iGPU / 8 GB recomendado en dGPU |
| **Almacenamiento** | USB 8 GB / Disco 16 GB | USB 16 GB / Disco 32 GB |
| **Gráfica** | Intel GMA500/i915/Xe, AMD Radeon/AMDGPU, NVIDIA Nouveau, VESA | Intel Gen9+/Arc (`i915`/`xe`), AMD APU/RX (`RADV`), NVIDIA GTX 900..RTX 40 (`NVK`) |
| **Secure Boot** | Desactivado | Desactivado |

Consulta el desglose completo de familias de hardware soportadas en [`docs/COMPATIBILIDAD.md`](docs/COMPATIBILIDAD.md).

---

## Estado y roadmap

| Componente | Estado |
|---|---|
| Documentación v2 reescrita para la arquitectura hibrida (README ES/EPA, arquitectura, compatibilidad, instalacion, plataforma Free) | Completado |
| Integridad de artefactos: `EDITION.json` regenerable, `version.json`, `validate_repo.py`, `gen_module_report.py --check` | Completado |
| Catálogo `catalog.json` + 67 scripts modulares de perfiles de hardware | Completado (14/14 tests) |
| Paquete **Framework Free** (`6.18.21-tapeos-free`, MBR + UEFI, 2.334 módulos) | Compilado |
| Paquete **Framework Completa** (kernel heredado `-tapeos-dgpu`; recompilacion como `-tapeos-full` en Fase 1) | Compilado |
| Pulido de escritorio 4K (DDC/CI, EDID DPI, 7 RROs firmados, splash silencioso, tema y fondo TapeOS) | Completado |
| Instalador Windows v2 en 3 pasos conectado a `catalog.json` y a las dos ediciones (`free` y `full`) | Completado |
| Reorganizacion en capas (`base/`, `flavors/`, `kernel/`, `assemble/`) y fragmentos Kbuild | Planificado (Fase 1) |
| Plataforma **TapeOS Free** compilada desde AOSP + Android-Generic (WSL2) | Planificado (Fases 2-3) |
| CI de plataforma, releases de payloads y `v3.0.0` consolidada | Planificado (Fases 4-5) |

- [x] **TapeOS Free (`free`)**: kernel Linux 6.18.21 + arranque dual MBR Legacy / UEFI + soporte automático de GPU integrada y dedicada sin Google.
- [x] **TapeOS Completa (`full`)**: edición unificada con servicios de Google y Play Store + emulación ISA + Intel `i915`/`xe`/Arc + AMD APU/RX (**RADV**) + NVIDIA `nouveau` (**NVK**) + SoundWire/SOF + Wi-Fi 7.
- [x] Suite de 67 perfiles modulares de carga del kernel (`options=` / `PROFILES=`) y verificador automatizado (`tools/test_profiles.sh`).
- [x] Instalador Windows autónomo (GUI/CLI/EXE) en 3 pasos conectado a los paquetes del Framework.
- [x] Identidad visual oficial integrada en el instalador, arranque silencioso (`tapeos_splash`), tema oscuro esmeralda y fondo de escritorio.
- [ ] Arquitectura por capas y fuentes unicas (v2.5, Fase 1).
- [ ] Plataforma Free propia (v2.6, Fases 2-3) y consolidacion (v3.0, Fases 4-5).

---

## Estructura del repositorio

```text
TapeOS/
  docs/                        # arquitectura, compatibilidad, instalación, plataforma Free, inventario de módulos
    assets/                    # logotipos, banner, splash y recursos gráficos limpios
  framework/
    base/
      profiles/                # catalog.json + 67 scripts modulares (cpu, gpu, wifi, bt, net, storage, audio, input, platform)
      runtime/                 # stage0_init.sh, load_profiles.sh, hwdetect.sh, hook.sh, optimize.sh, audio/, display/ y overlays RRO
    flavors/                   # ediciones free y full: manifiestos, listas de módulos y plantillas GRUB
    kernel/                    # configurador Kconfig de las 2 ediciones, parches GPL y constructor stage0
    assemble/                  # render_boot_config.py, make_tapeos_image.sh y bases/catalog.json (Bliss OS 16/Zenith FOSS + 5 recoveries oficiales)
  tools/                       # fetch_base.py, make_tapeos_image.sh, detect_hardware.sh, test_profiles.sh, build_brand_assets.py, build_c_daemons.sh, epa-translate.py, validate_repo.py, refresh_edition_meta.py, gen_module_report.py, check_aosp_prereqs.sh, setup_wsl_aosp.sh y constructores NVK/RADV/minigbm/RRO
  version.json                 # fuente unica de version
  README.md                    # documentación principal en andalûh (EPA)
  README.es.md                 # documentación maestra en español
  CHANGELOG.md
  LICENSE                      # GPLv3
```

*(Los binarios pesados compilados localmente — `BOOTX64.EFI`, `stage0.cpio`, árboles `.ko`, firmware, demonios estáticos y librerías `.so` — permanecen ignorados en Git y se empaquetan como artefactos de release del Framework).*

---

## Créditos y licencias

- **Bliss OS / Android-x86**: proyectos comunitarios ([BlissRoms / Bliss OS](https://blissos.org/) y [Chih-Wei Huang / Android-x86](https://www.android-x86.org/)) que portan AOSP moderno (Android 13/14 FOSS) y clásico a x86_64 bajo licencia Apache 2.0, usados como bases limpias en **TapeOS Free**.
- **AOSP / Android-Generic**: Android Open Source Project (Apache 2.0 / GPLv2) y proyecto de device trees para PCs que sera la base compilada de **TapeOS Free** en la linea v2.6/v3.
- **Aluminium OS / GoogleBook OS**: sistema de escritorio Android de Google, usado como base descargada en origen para **TapeOS Completa (`full`)**. TapeOS es un proyecto independiente, **no afiliado a ni respaldado por Google**, y no redistribuye componentes propietarios de Google.
- **Mesa 3D (`NVK`, `RADV`, `ANV`) / minigbm / Linux Kernel**: drivers gráficos Vulkan/KMS, asignador de memoria gráfica y núcleo del sistema (MIT / BSD / GPLv2).
- **AndaluGeeks / [andaluh-py](https://github.com/andalugeeks/andaluh-py)**: transliteración español -> andalûh (EPA) empleada en la documentación.
- **DiploTech**: marca personal de Jesús Castilla, autora del proyecto TapeOS.

<p align="center">
  <img src="docs/assets/diplotech-logo.png" alt="DiploTech" width="120" />
</p>

---

## Licencia

TapeOS (código propio: instalador, framework, perfiles de hardware, parches y documentación) se distribuye bajo **GNU GPLv3**. Cada sistema base conserva su licencia original: Apache 2.0 para Android-x86/AOSP; los componentes de Google están sujetos a los términos de Google.
