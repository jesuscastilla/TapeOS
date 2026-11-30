<div align="center">

<img src="docs/assets/diplotech-logo.png" alt="DiploTech" width="180" />

# TapeOS

### Android de êccritorio en tu PC, con identidá andaluça

**Trêh paquetê der Framework que el îttaladôh elihe çegún tu hardware y tû preferençiâ - TapeOS Free (çin Google), TapeOS Integrá y TapeOS Dedicá - con çû imáhenê .img henerâh por tools/make_tapeos_image.sh.**

[![License: GPL v3](https://img.shields.io/badge/License-GPL_v3-blue.svg)](LICENSE)
[![Free: Bliss OS FOSS (AOSP 13/14)](https://img.shields.io/badge/Free-Bliss%20OS%20FOSS%20(AOSP%2013%2F14)-brightgreen.svg)]()
[![iGPU: Multi-Recovery](https://img.shields.io/badge/iGPU-Intel%20%2F%20AMD%20Integrada-informational.svg)]()
[![dGPU: Dedicada](https://img.shields.io/badge/dGPU-NVIDIA%20NVK%20%2F%20AMD%20RADV%20%2F%20Arc-blueviolet.svg)]()
[![Estado: v2.0.0-alpha.5](https://img.shields.io/badge/Estado-v2.0.0--alpha.5-orange.svg)]()

[Êttao](#êttao-der-proyêtto) •
[Biçión Henerâh](#biçión-henerâh) •
[Lâ trêh bariantê](#lâ-trêh-bariantê) •
[Ediçión Gráfica Dedicá](#ediçión-gráfica-dedicá) •
[Arquitêttura y Perfilê](#arquitêttura-y-perfilê) •
[Îttaladôh Windows](#îttaladôh-windows) •
[Requiçitô](#requiçitô) •
[Êttao y roâmmâh](#êttao-y-roâmmâh) •
[Êttrûttura](#êttrûttura-del-repoçitorio) •
[Créditô y liçençiâ](#créditô-y-liçençiâ)

</div>

> **Idioma / Lengua:** [Andalûh (EPA)](README.md) · [Español](README.es.md)

---

## Êttao der proyêtto

> **TapeOS v2.0.0-alpha.5 (30-11-2026).** Er Framework de arranque con **Linux 6.18.21**, lô **67 perfilê modularê de hardware** (`framework/profiles/`) y lô trêh paquetê compiláô (**Free**, **Gráficô Integráô** y **Gráficô Dedicáô** con Vulkan natibo NVK/RADV) ya êttán côttruíô, publicáô en GitHub Releaçê e integráô en el repoçitorio. El îttaladôh de Windows v2 (GUI/CLI/EXE) ya êttá conêttao ar catálogo de hardware y a lâ trêh ediçionê; çe publica en cá commit en GitHub Releaçê.

---

## Biçión Henerâh

**TapeOS** êh un çîttema operatibo propio naçío en Andaluçía, publicao como çôttware libre (GPLv3). Combierte ordenadorê x86_64 — dêdde portátilê cláçicô con BIOS MBR âtta equipô de çobremeça y êttaçionê gaming de úrtima heneraçión — en equipô **Android de êccritorio** con bentanâ librê, murtitarea y aplicaçionê natibâ, organiçao en trêh paquetê der Framework que el îttaladôh/grabadôh elihe automáticamente al analiçâh tu hardware:

- **TapeOS Free (`free`)**: baçe AOSP modênna **Bliss OS 16 / Bliss OS Zenith FOSS** (Android 13 / 14 AOSP pa x86_64, Apache 2.0, `system.efs` EROFS), 100 % libre de çerbiçiô de Google (cuenta locâh, êccritorio con barra de tareâ y bentanâ librê, F-Droid y Aurora Droid), con reçerba automática a Android-x86 cláçico en proçeçadorê anteriorê a `SSE4.2`. Arranca tanto en **BIOS MBR Legacy** como en **UEFI x64** çin requerîh `AVX2`.
- **TapeOS Gráficô Integráô (`igpu`)**: baçe **Aluminium OS / GoogleBook OS** con **çelêççión multi-recovery ofiçiâh** (`moonstone`, `ruby` Lenovo, `lapis` ASUS, `mica` Dell XPS y `quartz` HP), Google Play y Gemini, ôttimiçá pa portátilê, combertiblê 2-en-1 y mini-PCs con gráficâ integrâh **Intel** (`i915` / `xe` Xe2) o **AMD Radeon APU** (`amdgpu` Vega..RDNA3.5), NPUs de IA, SoundWire/SOF y Wi-Fi 7.
- **TapeOS Gráficô Dedicáô (`dgpu`)**: nuêttra bariante abançá con **recovery `moonstone` (buird R6) por defêtto** (o cuarquiera de lô çinco recoveries ofiçialê a elêççión) pa **PCs de çobremeça, êttaçionê de trabaho y portátilê gaming íbridô (Optimus / MUX)** con tarhetâ dedicâh **NVIDIA GeForce GTX/RTX** (HAL Vulkan natibo **Mesa NVK**), **AMD Radeon RX** (HAL Vulkan **Mesa RADV**) e **Intel Arc**, ocurtaçión automática de batería en çobremeça y çoporte completo de periféricô y redê de arto rendimiento.

Tôh lô componentê propiô de TapeOS (îttaladôh, kernels, initramfs, perfilê de hardware, parxê y erramientâ) çon çôttware libre baho GPLv3. Lô componentê de Google çon propietariô de Google y **çolo çe dêccargan limpiô de çû fuentê ofiçialê en el equipo del uçuario; TapeOS no lô aloha, no lô redîttribuye ni êttá afiliao a Google**.

---

## Lâ trêh bariantê

| Carâtteríttica | **TapeOS Free** (`free`) | **TapeOS Integrá** (`igpu`) | **TapeOS Dedicá** (`dgpu`) |
|---|---|---|---|
| **Kernel** | `6.18.21-tapeos-free` (~2.334 módulô) | `6.18.21-tapeos-igpu` (~1.995 módulô) | `6.18.21-tapeos-dgpu` (~2.126 módulô) |
| **Baçe der çîttema** | [Bliss OS FOSS](https://blissos.org/) (Android 13/14 AOSP, Apache 2.0; reçerba Android-x86 pre-SSE4.2) | Murti-recovery ofiçiâh: **`moonstone`**, Lenovo `ruby`, ASUS `lapis`, Dell `mica`, HP `quartz` | Murti-recovery ofiçiâh (**`moonstone` R6** por defêtto en çobremeça/`dgpu`) |
| **Çerbiçiô de Google** | Ninguno (cuenta locâh, Aurora Store, F-Droid) | Google Play Store, Gemini y çerbiçiô Google | Google Play Store, Gemini y çerbiçiô Google |
| **Firmware de arranque** | **BIOS MBR Legacy** + UEFI x64 | UEFI x64 (+ íbrido MBR) | UEFI x64 (+ íbrido MBR) |
| **Requiçito de CPU** | Cuarquiêh x86_64 (çin requiçito AVX2) | x86_64 con **AVX2** (ISA reçiente emulá) | x86_64 con **AVX2** (ISA reçiente emulá) |
| **Gráficâ cubiertâ** | Intel GMA500/i915/Xe, Radeon TeraScale/GCN, Nouveau, VESA | Intel UHD/Iris Xe/Arc iGPU (`i915`/`xe`), AMD APU Vega..RDNA3.5 | **NVIDIA Maxwell..Ada (`nouveau` + NVK)**, **AMD RX (`amdgpu` + RADV)**, **Intel Arc** |
| **Público ôhhetibo** | Portátilê rêccatáô (Vaio MBR, Core 2), çoberanía dihitâh | Portátilê modênnô, ultrabooks, 2-en-1 y mini-PCs | PCs de çobremeça, torrê gaming, workstations y portátilê Optimus |

Lâ trêh bariantê comparten er mîmmo modelo **Late-Binding**: TapeOS únicamente dîttribuye çu Framework lihero (GRUB + kernel + `stage0` initramfs + árbô de módulô + scripts de perfilao y parxê en bibo), mientrâ que la imahen baçe çe dêccarga intâtta de çu çerbidôh ofiçiâh.

---

## Ediçión Gráfica Dedicá

La bariante **`dgpu`** incorpora un trabaho profundo de inheniería en kernel, *gralloc* y drivers Vulkan pa ehecutâh el êccritorio Android açelerao por hardware en ordenadorê de çobremeça y portátilê con GPU dedicá, donde la imahen orihinâh çolo contemplaba gráficâ integrâh Intel:

- **NVIDIA GeForce GTX 900 / 1000 y RTX 20 / 30 / 40 (`nouveau` + Mesa NVK)**:
  - **HAL Vulkan natibo `vulkan.nvk.so`**: compilao dêdde Mesa pa Android 17 con çincroniçaçión êpplíçita de bayâ DMA-BUF (`SYNC_FD` import/export en WSI headless) y renderiçao natibo **SkiaVk** (`skiavkthreaded`) con triple *buffering*, eliminando la tradûççión intermedia OpenGL ES -> ANGLE.
  - **Açînnadôh gráfico `minigbm` natibo pa `nouveau`**: `libminigbm_gralloc.nouveau.so` y `libgbm.nouveau.so` con dîttribuçión *block-linear* óttima en VRAM y permiçô `DRM_RENDER_ALLOW` çobre nodô de renderiçao.
  - **Pipeline KMS çin artefâttô ni *tearing***: trâppaço limpio dêdde `sysfb`/`simpledrm`, deçâttibaçión der plano overlay pre-Volta `ovly507e` (que cauçaba cortê de imahen y rêttángulô negrô por `OPAQUE_SUSPEND_BASE`), manteniendo er plano primario con VSync y er curçôh por hardware 256x256 çin latençia.
  - **Modo intelihente 1080p@60Hz en Maxwell/Pascal**: lâ GPUs GTX çerie 900 çin reclocking dinámico PMU fihan automáticamente çalidâ HDMI/DP êttênnâ a 1920x1080@60Hz pa murtiplicâh por cuatro la fluidêh frente a 4K@30Hz (dêbbloqueable dêdde la entrá 4K der menú GRUB con `nouveau.tapeos_cap_1080p=0`). En Turing, Ampere y Ada (RTX 20/30/40) çe âttiba er firmware ofiçiâh **NVIDIA GSP** con reclocking completo.
- **AMD Radeon RX (`amdgpu` + Mesa RADV)**:
  - Çoporte dêdde **GCN 1.0/1.1** (`si_support=1`, `cik_support=1` con bloqueo automático der driver legao `radeon`) paçando por Polaris y Vega âtta **RDNA 1 / 2 / 3 / 4**, acompañao der HAL Vulkan natibo **`vulkan.radv.so`** y `minigbm` lineâh.
- **Intel Arc Dedicá (`xe` / `i915`)**:
  - Çoporte pa tarhetâ dedicâh Alchemist (çerie A) y Battlemage (çerie B), incluyendo módulô `mei_gsc`, `mei_pxp`, `mei_hdcp` y telemetría Intel PMT.
- **Êpperiençia reâh de PC de çobremeça**:
  - **Çin interfâh de batería en torrê y mini-PCs**: `hook.sh` detêtta çi el equipo tiene xaçî DMI de çobremeça o careçe de batería de çîttema (înnorando bateríâ no preçentê `present=0` y periféricô USB/HID/Bluetooth) e inyêtta trêh overlays êttáticô RRO firmáô (`tapeos-nobattery-*.apk`, incluyendo `status_bar_composable_battery_icon_height=0dp` çobre `UnifiedBattery`) que ocurtan el icono en `DesktopStatusBar` y Quick Settings, er menú Batería en Ahûttê y lô abiçô de batería baha.
  - **Audio de çobremeça dêbbloqueao**: er demonio lihero `tapeos_lid_open` êppone un interrûttôh birtuâh de tapa abierta (`SW_LID=0`) en placâ baçe de êccritorio pa impedîh que er hêttôh de êccritorio çilençie lâ çalidâ analóhicâ, USB o Bluetooth, mientrâ `audio/gen_config.sh` çelêççiona automáticamente er códê de la placa baçe frente a lô nodô HDMI de la gráfica dedicá.
  - **Wi-Fi 7 con arbitrahe intelihente murti-tarheta, LAN 2.5G/10G y periféricô gaming**: çoporte completo pa Qualcomm FastConnect 7800 (`ath12k` + Bluetooth USB `0489:e10a`), Intel BE200 (`iwlmld`), Realtek `rtw89` / `r8169` 2.5G-5G, mandô con bibraçión Force-Feedback y çençorê térmicô `hwmon` de placâ baçe y refriheraçionê líquidâ; çi el equipo preçenta dôh tarhetâ Wi-Fi (p. eh. CNVi integrá + módulo Wi-Fi 7 M.2/PCIe), TapeOS âttiba automáticamente la mâh modênna y bloquea la çecundaria pa ebitâh conflîttô en `wlan0`.

---

## Arquitêttura y Perfilê

```text
  [ 1. Detección ]   [ 2. Edición + Perfiles ]   [ 3. Descarga ]   [ 4. Inyección ]    [ 5. Grabación ]
  PCI / USB / DMI     free | igpu | dgpu          Base oficial      Framework TapeOS    USB o .img listo
  CPU / BIOS-UEFI     + options=perfil1,perfil2   (sin modificar)   (GRUB+kernel+init)  (MBR o GPT/UEFI)
```

1. **Análiçî de hardware**: el îttaladôh îppêççiona lô IDs PCI/USB, flags de CPU (`sse4_2`, `avx2`), fabricante/xaçî DMI y firmware (BIOS MBR o UEFI x64), contrâttándolô contra [`framework/profiles/catalog.json`](framework/profiles/catalog.json) y er catálogo de baçê y recoveries [`framework/bases/catalog.json`](framework/bases/catalog.json).
2. **Çelêççión de imahen, recovery y perfilê**: êccohe er paquete óttimo (`free`, `igpu` o `dgpu`), recomienda er recovery ofiçiâh mâh êttable pa el equipo (**`moonstone` R6** por defêtto en çobremeça y `dgpu`, o `ruby`/`lapis`/`mica`/`quartz` çegún fabricante, çiempre elehible por el uçuario) — o **Bliss OS 16/Zenith FOSS** en `free` — y côttruye la lîtta êççâtta de perfilê entre lô **67 scripts dîpponiblê** en `framework/profiles/`.
3. **Dêccarga automática murti-çerbidôh**: er propio îttaladôh conçurta en bibo y dêccarga de forma berificá (SHA-256 / SHA-1 / MD5 con reanudaçión HTTP Range) la imahen baçe limpia dêdde **Google (`dl.google.com`)**, **cros.tech**, **FydeOS / openFyde (`fydeos.io` / GitHub)** o **Android-x86 / Bliss OS FOSS (`sourceforge.net` / OSDN)** çin arterâl-la.
4. **Côttrûççión der Framework e inyêççión Late-Binding**: el îttaladôh êtttrae en fluho er çîttema de la imahen dêccargá (`super.img`, `rootfs.img` de `ROOT-A` o `system.efs`/`.sfs` + `ramdisk.img`) y côttruye ençima er Framework completo de TapeOS (GRUB duâh MBR+UEFI, kernel `6.18.21-tapeos-*` con `stage0` embebío, árbô de módulô, firmware, drivers Vulkan y `options=...` / `PROFILES="..."`), henerando dirêttamente er pendrive arrancable o un arxibo `.img` çin neçeçitâh WSL ni Docker.
5. **Arranque en 4 façê**: durante el arranque, [`load_profiles.sh`](framework/runtime/load_profiles.sh) ehecuta lâ façê `early` (armaçenamiento antê de montâh raîh), `modopts` (parámetrô y *blacklists* en `/etc/modprobe.d`), `load` (cadena ordená de dependençiâ de módulô) y `post` (`op_mode`, dêbbloqueo `rfkill` y ahûttê finalê), rêppardao por autodetêççión en bibo çobre `/sys` (`PROFILES_AUTO=1`).

### Cadena de arranque

```text
TapeOS Free (Bliss OS 16 / Zenith FOSS — Android 13/14 AOSP)
  BIOS MBR / UEFI x64  ->  GRUB TapeOS (options=...)  ->  6.18.21-tapeos-free + stage0 (system.efs)  ->  Android AOSP sin Google

TapeOS Integrada (igpu — Multi-Recovery: moonstone / ruby / lapis / mica / quartz)
  UEFI x64             ->  GRUB TapeOS (options=...)  ->  6.18.21-tapeos-igpu + stage0  ->  hook.sh  ->  Android de escritorio

TapeOS Dedicada (dgpu — moonstone R6 por defecto + NVK / RADV / Arc)
  UEFI x64             ->  GRUB TapeOS (options=...)  ->  6.18.21-tapeos-dgpu + stage0  ->  hook.sh  ->  Android de escritorio
```

Nota çobre CPUs en `igpu` y `dgpu`: lâ builds de êccritorio de Google emplean îttrûççionê reçientê (`GFNI`, `AVX-VNNI`, `SHA-NI`, `VAES`, `VPCLMULQDQ`, `AVX-IFMA`). Er kernel de TapeOS incluye un emuladôh en er hêttôh `#UD` y parxê binariô ancláô por SHA-256 pa arrancâh también en proçeçadorê anteriorê a 2021 que dîppongan de **AVX2** (Intel Haswell 4.ª hen+ / AMD Excavator y Zen+). Pa equipô mâh antiguô çin AVX2, el îttaladôh çelêççiona automáticamente **TapeOS Free**. Detayê ténnicô: [`docs/ARQUITECTURA.md`](docs/ARQUITECTURA.md).

---

## Îttaladôh Windows

El îttaladôh analiça er hardware del equipo, dêccarga automáticamente la imahen baçe ofiçiâh der çerbidôh elehío (**Google**, **cros.tech**, **FydeOS / openFyde** o **Android-x86**) y côttruye ençima er Framework de TapeOS dirêttamente en er pendrive o en un arxibo `.img`, çin requerîh WSL ni Docker:

```text
installer/windows/
  Run-Installer.cmd         # lançadôh con elebaçión automática de permiçô (UAC)
  TapeOS-Installer.ps1      # GUI interâttiba redimençionable (Windows Forms)
  TapeOS-CLI.ps1            # açîttente por conçola (TUI)
  modules/
    InstallerCore.psm1      # orquêttaçión completa de dêccarga, côttrûççión y grabaçión
    FrameworkBuilder.psm1   # êtttrâççión en fluho (.zip/.xz/.iso) y côttrûççión natiba der Framework
    HardwareDetector.psm1   # êccaneo PCI/USB/CPU/DMI y cruçe con catalog.json
    BaseDownloader.psm1     # conçurta en bibo y dêccarga berificá (Google, cros.tech, FydeOS, Android-x86)
    ImagePatcher.psm1       # localiçaçión de .img êççîttentê y âttualiçaçión de grub.cfg + tapeos.cfg
    UsbFlasher.psm1         # grabaçión çêttôh a çêttôh (MBR Legacy o GPT/UEFI)
    BootManager.psm1        # heneraçión de grub.cfg (incl. mode=install) y tapeos.cfg
```

Gía paço a paço: [`docs/INSTALACION_WINDOWS.md`](docs/INSTALACION_WINDOWS.md).

---

## Requiçitô

| Requiçito | **TapeOS Free** (`free`) | **TapeOS Integrá** (`igpu`) | **TapeOS Dedicá** (`dgpu`) |
|---|---|---|---|
| **CPU** | x86_64 Intel/AMD (con o çin AVX2) | x86_64 con **AVX2** | x86_64 con **AVX2** |
| **Firmware** | BIOS MBR Legacy o UEFI x64 | UEFI x64 o BIOS MBR Legacy | UEFI x64 o BIOS MBR Legacy |
| **RAM** | 2 GB mínimo (4 GB recomendao) | 4 GB mínimo (8 GB recomendao) | 8 GB mínimo (16 GB recomendao) |
| **Armaçenamiento** | USB 8 GB / Dîcco 16 GB | USB 16 GB / Dîcco 32 GB | USB 16 GB / Dîcco 32 GB |
| **Gráfica** | Intel GMA500/i915/Xe, AMD Radeon/AMDGPU, NVIDIA Nouveau, VESA | Intel Gen9+ (`i915`/`xe`), AMD APU (`amdgpu`) | NVIDIA GTX 900..RTX 40 (`NVK`), AMD RX (`RADV`), Intel Arc |
| **Secure Boot** | Deçâttibao | Deçâttibao | Deçâttibao |

Conçurta er dêggloçe completo de familiâ de hardware çoportâh en [`docs/COMPATIBILIDAD.md`](docs/COMPATIBILIDAD.md).

---

## Êttao y roâmmâh

| Componente | Êttao |
|---|---|
| Documentaçión v2 (README ES/EPA, arquitêttura, îttalaçión, compatibilidá) | Completao |
| Catálogo `catalog.json` + 67 scripts modularê de perfilê de hardware | Completao (7/7 tests) |
| Paquete **Framework Free** (`6.18.21-tapeos-free`, MBR + UEFI, 2.334 módulô) | Compilao |
| Paquete **Framework Integrá** (`6.18.21-tapeos-igpu`, Intel/AMD iGPU, 1.995 módulô) | Compilao |
| Paquete **Framework Dedicá** (`6.18.21-tapeos-dgpu`, NVIDIA NVK + AMD RADV + Arc, 2.126 módulô) | Compilao |
| Hooks de çobremeça (ocurtaçión de batería RRO, tapa birtuâh abierta, audio dinámico) | Completao |
| Îttaladôh Windows v2 conêttao a `catalog.json` y lâ 3 ediçionê | Completao |

- [x] Framework Free: kernel Linux 6.18.21 + arranque duâh MBR Legacy / UEFI + çoporte de hardware cláçico y âttuâh.
- [x] Framework Integrá (`igpu`): kernel Linux 6.18.21 con emulaçión ISA + Intel `i915`/`xe` + AMD APU + SoundWire/SOF + Wi-Fi 7.
- [x] Framework Dedicá (`dgpu`): NVIDIA `nouveau` çin *tearing* + Vulkan **NVK** + `minigbm` + AMD **RADV** + Intel Arc + modo çobremeça çin batería.
- [x] Çuite de 67 perfilê modularê de carga der kernel (`options=` / `PROFILES=`) y berificadôh automatiçao (`tools/test_profiles.sh`).
- [x] Îttaladôh Windows (GUI/CLI/EXE) conêttao a `catalog.json` y a lô trêh paquetê der Framework.
- [ ] Identidá biçuâh andaluça integrá en el êccritorio (fondô, açîttente de biembenida).

---

## Êttrûttura del repoçitorio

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

*(Lô binariô peçáô compiláô locarmente — `BOOTX64.EFI`, `stage0.cpio`, árbolê `.ko`, firmware y libreríâ `.so` — permaneçen înnoráô en Git y çe empaquetan como artefâttô de release der Framework).*

---

## Créditô y liçençiâ

- **Bliss OS / Android-x86**: proyêttô comunitariô ([BlissRoms / Bliss OS](https://blissos.org/) y [Chih-Wei Huang / Android-x86](https://www.android-x86.org/)) que portan AOSP modênno (Android 13/14 FOSS) y cláçico a x86_64 baho liçençia Apache 2.0, uçáô como baçê limpiâ en **TapeOS Free**.
- **AOSP**: Android Open Source Project (Apache 2.0 / GPLv2).
- **Aluminium OS / GoogleBook OS**: çîttema de êccritorio Android de Google, uçao como baçe dêccargá en orihen pa lâ bariantê **Integrá** y **Dedicá**. TapeOS êh un proyêtto independiente, **no afiliao a ni rêppardao por Google**, y no redîttribuye componentê propietariô de Google.
- **Mesa 3D (`NVK`, `RADV`, `ANV`) / minigbm / Linux Kernel**: drivers gráficô Vulkan/KMS, açînnadôh de memoria gráfica y núcleo der çîttema (MIT / BSD / GPLv2).
- **AndaluGeeks / [andaluh-py](https://github.com/andalugeeks/andaluh-py)**: trâl-literaçión êppañôh -> andalûh (EPA) empleá en la documentaçión.
- **DiploTech**: marca perçonâh de Jesús Castilla, autora der proyêtto TapeOS.

---

## Liçençia

TapeOS (código propio: îttaladôh, framework, perfilê de hardware, parxê y documentaçión) çe dîttribuye baho **GNU GPLv3**. Cá çîttema baçe conçerba çu liçençia orihinâh: Apache 2.0 pa Android-x86/AOSP; lô componentê de Google êttán çuhetô a lô términô de Google.
