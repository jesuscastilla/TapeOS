<div align="center">

<img src="docs/assets/tapeos-logo.png" alt="TapeOS" width="140" />

# TapeOS

### Android de êccritorio en tu PC, con identidá andaluça

<img src="docs/assets/tapeos-banner.png" alt="TapeOS Banner" width="760" />

**Dôh ediçionê ofiçialê que configuran automaticamente tu grafica integrá o dedicá çegun tu ardware - TapeOS Free (çin çerbiçiô de Google) y TapeOS Completa (con çerbiçiô de Google) - con îttaladôh natibo y heneradôh framework/assemble/make_tapeos_image.sh.**

[![License: GPL v3](https://img.shields.io/badge/License-GPL_v3-blue.svg)](LICENSE)
[![Free: sin Google](https://img.shields.io/badge/Free-Sin%20Google-brightgreen.svg)]()
[![Full: con Google (NVK/RADV/Arc)](https://img.shields.io/badge/Full-Con%20Google%20(NVK%2FRADV%2FArc)-blueviolet.svg)]()
[![Estado: v2.5.0-alpha.1](https://img.shields.io/badge/Estado-v2.5.0--alpha.1-orange.svg)]()

[Êttao](#êttao-del-proyêtto) ·
[Biçion Henerâh](#biçión-henerâh) ·
[Lâ dôh ediçionê](#lâ-dôh-ediçionê) ·
[Gráficô y Êccritorio 4K](#gráficô-y-êccritorio-4k) ·
[Arquitêttura y dirêççion](#arquitêttura-y-dirêççión) ·
[Îttaladôh Windows](#îttaladôh-windows) ·
[Requiçitô](#requiçitô) ·
[Êttao y roâmmâh](#êttao-y-roâmmâh) ·
[Êttrûttura](#êttrûttura-del-repoçitorio) ·
[Créditô y liçençiâ](#créditô-y-liçençiâ)

</div>

> **Idioma / Lengua:** [Andalû (EPA)](README.md) · [Êppañôh](README.êh.md)

---

## Êttao der proyêtto

> **TapeOS v2.0.0-alpha.7 lançá (06-12-2026) y linea v2.5 iniçiá (Façe 0, `v2.5.0-alpha.1`).** Er Framework de arranque con **Linux 6.18.21**, lô **67 perfilê modularê de ardware** (`framework/base/profiles/`), lô **7 obêl-lays RRO firmáô**, lô demoniô natibô de êccritorio (`tapeos_splash`, `tapeos_ddcci`, `tapeos_patch_diag`, `tapeos_lid_open`) y lâ **dôh ediçionê unificâh** (**TapeOS Free** çin çerbiçiô de Google y **TapeOS Completa** con çerbiçiô de Google y Vulkan natibo NVK/RADV) êttan côttruíô e integráô con el açîttente de instalacion de Windows en 3 paçô. La linea v2.5 aporta la **nueba arquitêttura por capâ**, el **modelo ibrío** (Free compilao dêdde AOSP + Android-Generic, Full çobre GoogleBook OS) y la **integritá de artefâttô balidá automaticamente**.

---

## Biçión Henerâh

**TapeOS** êh un çîttema operatibo propio naçío en Andaluçía, publicao como çôttware libre (GPLv3). Combierte ordenadorê x86_64 — dêdde portátilê cláçicô con BIOS MBR âtta equipô de çobremeça 4K y êttaçionê gaming de úrtima heneraçión — en equipô **Android de êccritorio** con bentanâ librê, murtitarea y aplicaçionê natibâ, organiçao en **dôh ediçionê ofiçialê** que configuran automáticamente la tarheta gráfica integrá o dedicá al analiçâh tu ardware:

- **TapeOS Free (`free`)**: ediçión libre **çin çerbiçiô de Google**. Oy baçá en AOSP modênno **Bliss OS 16 / Bliss OS Zenith FOSS** (Android 13/14 AOSP pa x86_64, Apache 2.0, `system.efs` EROFS), con cuenta locâh, F-Droid y Aurora Droid, y reçerba automática a Android-x86 cláçico en proçeçadorê anteriorê a `SSE4.2`. Arranca tanto en **BIOS MBR Legacy** como en **UEFI x64** çin requerîh `AVX2`. Dirêççion aprobá: compilarçe dêdde **AOSP + Android-Generic** como plataforma propia 100 % FOSS (bêh [Arquitêttura y dirêççion](#arquitêttura-y-dirêççión)).
- **TapeOS Completa (`full`)**: ediçión completa **con çerbiçiô de Google, Play Store y Gemini** çobre baçe **Aluminium OS / GoogleBook OS** con **çelêççión murti-recobery ofiçiâh** (**`moonstone` R6** por defêtto en çobremeça y GPU dedicá, Lenovo `ruby`, ASUS `lapis`, Dell XPS `mica` y HP `quartz`). Unifica en un único paquete tanto equipô con gráficâ integrâh **Intel** (`i915` / `xe` Xe2) o **AMD Radeon APU** (`amdgpu` Vega..RDNA3.5), NPU de IA, SoundWire/SOF y Wi-Fi 7, como PCs de çobremeça, êttaçionê de trabaho y portátilê gaming íbridô (Optimus / MUX) con tarhetâ dedicâh **NVIDIA GeForce GTX/RTX** (HAL Vulkan natibo **Mesa NVK**), **AMD Radeon RX** (HAL Vulkan **Mesa RADV**) e **Intel Arc** (açêttando `igpu` y `dgpu` como aliâ retrocompatiblê).

Tôh lô componentê propiô de TapeOS (îttaladôh, kernels, initramfs, perfilê de ardware, demoniô, parxê y erramientâ) çon çôttware libre baho GPLv3. Lô componentê de Google çon propietariô de Google y **çolo çe dêccargan limpiô de çû fuentê ofiçialê en el equipo del uçuario; TapeOS no lô aloha, no lô redîttribuye ni êttá afiliao a Google**.

---

## Lâ dôh ediçionê

| Carâtteríttica | **TapeOS Free** (`free`) | **TapeOS Completa** (`full`) |
|---|---|---|
| **Kernel** | `6.18.21-tapeos-free` (~2.334 módulô) | `6.18.21-tapeos-full` (~2.126 módulô) |
| **Baçe der çîttema** | **Bliss OS FOSS** (Android 13/14 AOSP; reçerba Android-x86 pre-SSE4.2). En trançiçion a **AOSP + Android-Generic** | Murti-recobery ofiçiâh: **`moonstone` R6** (çobremeça/dGPU), Lenovo `ruby`, ASUS `lapis`, Dell `mica`, HP `quartz` |
| **Çerbiçiô de Google** | Ninguno (cuenta locâh, Aurora Store, F-Droid) | Google Play Store, Gemini y çerbiçiô Google |
| **Firmware de arranque** | **BIOS MBR Legacy** + UEFI x64 | UEFI x64 (+ íbrido MBR) |
| **Requiçito de CPU** | Cuarquiêh x86_64 (çin requiçito AVX2) | x86_64 con **AVX2** (ISA reçiente emulá) |
| **Gráficâ cubiertâ** | Intel GMA500/i915/Xe, AMD Radeon/AMDGPU, NVIDIA Nouveau, VESA | **Intel UHD/Iris Xe/Arc (`i915`/`xe`)**, **AMD APU y RX (`amdgpu` + RADV)**, **NVIDIA Maxwell..Ada (`nouveau` + NVK)** |
| **Público ôhhetibo** | Equipô çin Google, çoberanía dihitâh y portátilê cláçicô o âttualê | Portátilê modênnô, 2-en-1, mini-PCs, PCs de çobremeça 4K, workstations y gaming |

> Nota: er paquete âttuâh de `full` conçerba er kernel eredao `6.18.21-tapeos-dgpu` compilao antê de la unificaçion; la Façe 1 lo recompila como `6.18.21-tapeos-full`. `framework/flavors/full/EDITION.json` refleha çiempre er binario reâh.

Ambâ ediçionê comparten er mîmmo modelo **Late-Binding** oy: TapeOS únicamente dîttribuye çu Framework lihero (GRUB + kernel + `stage0` initramfs + árbô de módulô + scrîtts de perfilao y parxê en bibo), mientrâ que la imahen baçe çe dêccarga intâtta de çu çerbidôh ofiçiâh. Con la plataforma AOSP, `free` publicara ademâ çû propiô payloads de çîttema.

---

## Gráficô y Êccritorio 4K

Er Framework de TapeOS incorpora inheniería êppeçífica en kernel, *grayôh*, drivers Vulkan y çerbiçiô natibô pa ofreçêh una êpperiençia reâh de ordenadôh de êccritorio tanto con gráficâ integrâh como con GPU dedicá:

- **NVIDIA GeForce GTX 900 / 1000 y RTX 20 / 30 / 40 (`nouveau` + Mesa NVK)**:
  - **HAL Vulkan natibo `vulkan.nvk.so` en `full`**: compilao dêdde Mesa con çincroniçaçión êpplíçita de bayâ DMA-BUF (`SYNC_FD` import/êpport en WSI eâl-less) y renderiçao natibo **SkiaVk** (`skiavkthreaded`) con triple *bûffering*, eliminando la tradûççión intermedia OpenGL ES -> ANGLE.
  - **Açînnadôh gráfico `minigbm` y çeparaçión KMS/Rendêh en `free`**: `lîmminigbm_grayôh.nouveau.so` y `libgbm.nouveau.so` con dîttribuçión *block-lineâh* en VRAM, permiçô `DRM_RENDER_ALLOW` y çeparaçión êttrîtta entre er nodo maêttro KMS (`card*`) y er nodo de renderiçao (`renderD*`) pa arrancâh çin bloqueô en `TapeOS Free`.
  - **Pipeline KMS çin artefâttô, 4K natibo y reclocking**: trâppaço limpio dêdde `sysfb`/`çimpledrm`, eliminaçión der plano obêl-lay pre-Borta `obly507e` (çero *tearing*), reçoluçión natiba 4K dêbbloqueá (`nouveau.tapeos_cap_1080p=0`), çoporte `nouveau.pstate=1` con `debûffs` en Maxwell y firmware ofiçiâh **NVIDIA GSP** en Turing, Ampere y Ada (RTX 20/30/40).
- **AMD Radeon APU y RX (`amdgpu` + Mesa RADV)** e **Intel Irî Çe / Arc (`i915` / `xe`)**:
  - Çoporte completo dêdde **GCN 1.0/1.1** (`si_support=1`, `cik_support=1`) âtta **RDNA 1 / 2 / 3 / 4** y APÛ Strîh Point con HAL Vulkan **`vulkan.râbb.so`**, mâh gráficâ Intel integrâh âtta Lunâh/Pantêh Lake Xe2 y tarhetâ dedicâh **Intel Arc** Arxemîtt y Bâttlemahe (`mei_gsc`, `mei_pxp`, `mei_dcp`), incluyendo NPU `intel_bpu` y `amdxdna`.
- **Êpperiençia pulida de PC de çobremeça**:
  - **Dençidá automática por EDÎH y briyo êttênno DDC/ÇI**: cárculo automático de `wm dençîyy` a partîh de lô milímetrô fíçicô realê der monitôh en `/sys/class/drm/*/edîh`, y contrôh reâh der briyo de monitorê êttênnô mediante **VESA DDC/ÇI** (`tapeos_ddcci` çobre BCP `0x10`), ocurtando automáticamente er dêl-liçadôh cuando er monitôh no lo çoporta.
  - **Çin interfâh de batería en torrê y mini-PCs**: detêççión por xaçî DMI y `/sys/class/power_supply` que âttiba obêl-lays RRO firmáô (`tapeos-nobattery-*.apk`) y `tapeos_patch_diag` pa ocurtâh cuarquiêh indicadôh de batería en la barra de êttao, Ahûttê y la âpp *Diânnóttico*, rêppetando çiempre lô portátilê.
  - **Audio de placa baçe çin farço icono de auricularê**: `tapeos_lid_open` mantiene `SW_LÎH=0` pa ebitâh çilençiamientô, mientrâ `audio/hen_confîh.s` prioriça er códê analóhico frente ar DMI de la dGPU y êccluye `Line Oûh` de la detêççión de auricularê pa no môttrâh un icono permanente con artaboçê de êccritorio.
  - **Arranque çilençioço, tema propio y nabegaçión de êccritorio**: arranque gráfico limpio con `tapeos_splash` y `bootanimation.çîh` (reçerbando lô mençahê der kernel ar parámetro `-b` en GRUB), tema ôccuro êmmerarda con fondo ofiçiâh `defaurt_waypapêh.png`, barra cláçica de 3 botonê çin hêttô táttilê forçáô, deçâttibaçión de hiro automático en PCs çin açelerómetro y arbitrahe intelihente murti-tarheta en redê **Wi-Fi 7** (`at12k`, `iwrmrd`, `rtw89`, `mt7925`) y LAN 2.5G-25G.

---## Arquitêttura y dirêççión

TapeOS eboluçiona açia una **arquitêttura en cuatro capâ ortogonalê** con **modelo ibrío**:

1. **Baçe comun îmmutable**: el runtime completo (`stage0_inîh.s`, `oôh.s`, `load_profiles.sh`, demoniô natibô, obêl-lays RRO) êh er mîmmo pa ambâ ediçionê; la diferençiaçion çe açe por detêççion en bibo.
2. **Flabors liherô**: `framework/flavors/{free,full}/` declaran çolo lâ diferençiâ (manifiêtto, modulô, frâmmento de kernel, configuraçion de arranque).
3. **Kernel deçacoplao**: un unico `baçe.confîh` + `free.frâmment` / `full.frâmment` fuçionáô con `merhe_confîh.s`.
4. **Ençambladôh independiente**: un unico heneradôh de imahen conçume el **contrato comun de artefâttô** (payloá + kernel + firmware + runtime + arranque), çin importâh el orihen der payloá.

| Artefâtto | `free` | `full` |
|---|---|---|
| Payloá de çîttema | `system.efs` + `bendôh.efs` + `prodûtt.efs` (AOSP/Android-Generic) o Bliss OS | `super.img` êttraío de GoogleBook OS |
| Kernel | `BOOTX64.EFI`, `stage0.cpio`, `modulê/`, `EDITION.json` | Identico |
| Firmware | `firmware_free.efs` | `firmware_full.efs` |
| Runtime | stage0, oôh, perfilê, demoniô, RRO | Identico |
| Arranque | MBR Legacy + UEFI x64 | UEFI x64 (+ MBR ôççionâh) |

- **`free`** paçara de Late-Binding (Bliss OS) a **plâfform buird propio** (AOSP + Android-Generic), 100 % FOSS y con contrôh totâh der çîttema. Gia del entônno: [`docs/PLATAFORMA_FREE.md`](docs/PLATAFORMA_FREE.md).
- **`full`** çe mantiene çobre **GoogleBook OS** dêccargao limpio en dêttino, preçerbando Play Store y çertificaçion çin redîttribuîh GMS.
- Numeraçion: **v2.5** (capâ, integridá y fuentê unicâ) -> **v2.6** (free AOSP reproduçible) -> **v3.0** (conçolidaçion). Detayê: [`docs/ARQUITECTURA.md`](docs/ARQUITECTURA.md).

### Pipeline de instalacion (Late-Binding)

```text
  [ 1. Detección ]   [ 2. Edición + Perfiles ]   [ 3. Descarga ]   [ 4. Inyección ]    [ 5. Grabación ]
  PCI / USB / DMI     free | full                 Base oficial      Framework TapeOS    USB o .img listo
  CPU / BIOS-UEFI     + options=perfil1,perfil2   (sin modificar)   (GRUB+kernel+init)  (MBR o GPT/UEFI)
```

1. **Análiçî de ardware**: el îttaladôh îppêççiona lô IDs PÇI/ÛBB, flags de CPU (`sçe4_2`, `âxx2`), fabricante/xaçî DMI y firmware (BIOS MBR o UEFI x64), contrâttándolô contra [`framework/base/profiles/catalog.json`](framework/base/profiles/catalog.json) y er catálogo de baçê y recoberiê [`framework/assemble/bases/catalog.json`]](framework/assemble/bases/catalog.json).
2. **Çelêççión de ediçión, recobery y perfilê**: êccohe la ediçión adecuá (`free` o `full`), recomienda el recobery ofiçiâh mâh êttable pa el equipo (**`moonstone` R6** por defêtto en çobremeça y GPU dedicá, o `ruby`/`lapis`/`mica`/`quartz` çegún fabricante) — o **Bliss OS 16/Zenith FOSS** en `free` — y côttruye la lîtta êççâtta de perfilê entre lô **67 scrîtts dîpponiblê** en `framework/base/profiles/`.
3. **Dêccarga automática murti-çerbidôh**: er propio îttaladôh conçurta en bibo y dêccarga de forma berificá (SHA-256 / SHA-1 / MD5 con reanudaçión HHTTP Range) la imahen baçe limpia dêdde **Google (`dl.google.com`)**, **cros.tech**, **FydeOS / openFyde (`fydeos.io` / GitHub)** o **Android-x86 / Bliss OS FOSS (`sourceforge.net` / OSDN)** çin arterâl-la.
4. **Côttrûççión der Framework e inyêççión Late-Binding**: el îttaladôh êttrae en fluho er çîttema de la imahen dêccargá (`super.img`, `rootfs.img` de `ROOT-A` o `system.efs`/`.sfs` + `ramdisk.img`) y côttruye ençima er Framework completo de TapeOS (GRUB duâh MBR+UEFI, kernel `6.18.21-tapeos-*` con `stage0` embebío, árbô de módulô, firmware, drivers Vulkan y `options=...` / `PROFILES="..."`), henerando dirêttamente er pendrive arrancable o un arxibo `.img` çin neçeçitâh WSL ni Docker.
5. **Arranque en 4 façê**: durante el arranque, [`load_profiles.sh`](framework/base/runtime/load_profiles.sh) ehecuta lâ façê `early` (armaçenamiento antê de montâh raîh), `modopts` (parámetrô y *blacklîtts* en `/etc/modprobe.d`), `load` (cadena ordená de dependençiâ de módulô) y `post` (`op_mode`, dêbbloqueo `rfkill` y ahûttê finalê), rêppardao por autodetêççión en bibo çobre `/sys` (`PROFILES_AUTO=1`).

### Cadena de arranque

```text
TapeOS Free (sin servicios de Google — Bliss OS 16 / Zenith FOSS AOSP; futuro AOSP + Android-Generic)
  BIOS MBR / UEFI x64  ->  GRUB TapeOS (options=...)  ->  6.18.21-tapeos-free + stage0 (system.efs)  ->  Android AOSP de escritorio

TapeOS Completa (full — con servicios de Google: moonstone / ruby / lapis / mica / quartz + iGPU & NVK/RADV/Arc)
  UEFI x64             ->  GRUB TapeOS (options=...)  ->  6.18.21-tapeos-full + stage0  ->  hook.sh  ->  Android de escritorio
```

Nota çobre CPU en `full`: lâ builds de êccritorio de Google emplean îttrûççionê reçientê (`GFNI`, `AVX-VNNI`, `SHA-NI`, `VAES`, `VPCLMULQDQ`, `AVX-IFMA`). Er kernel de TapeOS incluye un emuladôh en er hêttôh `#UD` y parxê binariô ancláô por SHA-256 pa arrancâh también en proçeçadorê anteriorê a 2021 que dîppongan de **AVX2** (Intel Haswell 4.ª hen+ / AMD Excavator y Zen+). Pa equipô mâh antiguô çin AVX2 o uçuariô que prefieran un çîttema çin Google, el îttaladôh ofreçe **TapeOS Free**. Detayê ténnicô: [`docs/ARQUITECTURA.md`](docs/ARQUITECTURA.md).

---

## Îttaladôh Windows

El îttaladôh analiça el ardware del equipo, dêccarga automáticamente la imahen baçe ofiçiâh der çerbidôh elehío (**Google**, **cros.tech**, **FydeOS / openFyde** o **Android-x86**) y côttruye ençima er Framework de TapeOS dirêttamente en er pendrive o en un arxibo `.img`, çin requerîh WSL ni Docker. En la linea v2.5 paça a çêh **ânnôttico der probeedôh** (`--source=aosp|googlebook|androidx86`), conçumiendo er contrato comun de artefâttô:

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

Gía paço a paço: [`docs/INSTALACION_WINDOWS.md`](docs/INSTALACION_WINDOWS.md).

---

## Requiçitô

| Requiçito | **TapeOS Free** (`free`) | **TapeOS Completa** (`full`) |
|---|---|---|
| **CPU** | x86_64 Intel/AMD (con o çin AVX2) | x86_64 con **AVX2** |
| **Firmware** | BIOS MBR Legacy o UEFI x64 | UEFI x64 o BIOS MBR Legacy |
| **RAM** | 2 GB mínimo (4 GB recomendao) | 4 GB mínimo en iGPU / 8 GB recomendao en dGPU |
| **Armaçenamiento** | ÛBB 8 GB / Dîcco 16 GB | ÛBB 16 GB / Dîcco 32 GB |
| **Gráfica** | Intel GMA500/i915/Xe, AMD Radeon/AMDGPU, NVIDIA Nouveau, VESA | Intel Gen9+/Arc (`i915`/`xe`), AMD APU/RX (`RADV`), NVIDIA GTX 900..RTX 40 (`NVK`) |
| **Secure Boot** | Deçâttibao | Deçâttibao |

Conçurta er dêggloçe completo de familiâ de ardware çoportâh en [`docs/COMPATIBILIDAD.md`](docs/COMPATIBILIDAD.md).

---

## Êttao y roâmmâh

| Componente | Êttao |
|---|---|
| Documentaçión v2 reêccrita pa la arquitêttura ibrida (README ES/EPA, arquitêttura, compatibilidá, instalacion, plataforma Free) | Completao |
| Integridá de artefâttô: `EDITION.json` rehenerable, `version.json`, `validate_repo.py`, `gen_module_report.py --check` | Completao |
| Catálogo `catalog.json` + 67 scrîtts modularê de perfilê de ardware | Completao (14/14 tests) |
| Paquete **Framework Free** (`6.18.21-tapeos-free`, MBR + UEFI, 2.334 módulô) | Compilao |
| Paquete **Framework Completa** (kernel eredao `-tapeos-dgpu`; recompilaçion como `-tapeos-full` en Façe 1) | Compilao |
| Pulío de êccritorio 4K (DDC/ÇI, EDÎH DPI, 7 RRÔ firmáô, splash çilençioço, tema y fondo TapeOS) | Completao |
| Îttaladôh Windows v2 en 3 paçô conêttao a `catalog.json` y a lâ dôh ediçionê (`free` y `full`) | Completao |
| Reorganiçaçion en capâ (`base/`, `flavors/`, `kernel/`, `assemble/`) y frâmmentô Kbuild | Planificao (Façe 1) |
| Plataforma **TapeOS Free** compilá dêdde AOSP + Android-Generic (WSL2) | Planificao (Façê 2-3) |
| CI de plataforma, releases de payloads y `v3.0.0` conçolidá | Planificao (Façê 4-5) |

- [x] **TapeOS Free (`free`)**: kernel Linux 6.18.21 + arranque duâh MBR Legacy / UEFI + çoporte automático de GPU integrá y dedicá çin Google.
- [x] **TapeOS Completa (`full`)**: ediçión unificá con çerbiçiô de Google y Play Store + emulaçión ISA + Intel `i915`/`xe`/Arc + AMD APU/RX (**RADV**) + NVIDIA `nouveau` (**NVK**) + SoundWire/SOF + Wi-Fi 7.
- [x] Çuite de 67 perfilê modularê de carga der kernel (`options=` / `PROFILES=`) y berificadôh automatiçao (`tools/test_profiles.sh`).
- [x] Îttaladôh Windows autónomo (GUI/CLI/EXE) en 3 paçô conêttao a lô paquetê der Framework.
- [x] Identidá biçuâh ofiçiâh integrá en el îttaladôh, arranque çilençioço (`tapeos_splash`), tema ôccuro êmmerarda y fondo de êccritorio.
- [ ] Arquitêttura por capâ y fuentê unicâ (v2.5, Façe 1).
- [ ] Plataforma Free propia (v2.6, Façê 2-3) y conçolidaçion (v3.0, Façê 4-5).

---

## Êttrûttura del repoçitorio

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

*(Lô binariô peçáô compiláô locarmente — `BOOTX64.EFI`, `stage0.cpio`, árbolê `.ko`, firmware, demoniô êttáticô y libreríâ `.so` — permaneçen înnoráô en Git y çe empaquetan como artefâttô de releaçe der Framework).*

---

## Créditô y liçençiâ

- **Bliss OS / Android-x86**: proyêttô comunitariô ([BlissRoms / Bliss OS](https://blissos.org/) y [Chih-Wei Huang / Android-x86](https://www.android-x86.org/)) que portan AOSP modênno (Android 13/14 FOSS) y cláçico a x86_64 baho liçençia Apache 2.0, uçáô como baçê limpiâ en **TapeOS Free**.
- **AOSP / Android-Generic**: Android Open Çourçe Prohêtt (Apache 2.0 / GPLv2) y proyêtto de debiçe treê pa PCs que çera la baçe compilá de **TapeOS Free** en la linea v2.6/v3.
- **Aluminium OS / GoogleBook OS**: çîttema de êccritorio Android de Google, uçao como baçe dêccargá en orihen pa **TapeOS Completa (`full`)**. TapeOS êh un proyêtto independiente, **no afiliao a ni rêppardao por Google**, y no redîttribuye componentê propietariô de Google.
- **Mesa 3D (`NVK`, `RADV`, `ANV`) / minigbm / Linux Kernel**: drivers gráficô Vulkan/KMS, açînnadôh de memoria gráfica y núcleo der çîttema (MIT / BSD / GPLv2).
- **AndaluGeeks / [andaluh-py](https://github.com/andalugeeks/andaluh-py)**: trâl-literaçión êppañôh -> andalû (EPA) empleá en la documentaçión.
- **DiploTêh**: marca perçonâh de Heçûh Câttiya, autora der proyêtto TapeOS.

<p align="center">
  <img src="docs/assets/diplotech-logo.png" alt="DiploTech" width="120" />
</p>

---

## Liçençia

TapeOS (código propio: îttaladôh, framework, perfilê de ardware, parxê y documentaçión) çe dîttribuye baho **GNU GPLv3**. Cá çîttema baçe conçerba çu liçençia orihinâh: Apache 2.0 pa Android-x86/AOSP; lô componentê de Google êttán çuhetô a lô términô de Google.
