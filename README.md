<div align="center">

<img src="docs/assets/diplotech-logo.png" alt="DiploTech" width="180" />

# TapeOS

### Android de êccritorio en tu PC, con identidá andaluça

**Dôh ediçionê: TapeOS Free (Android-x86, çin Google) y TapeOS (Aluminium OS / GoogleBook OS, con Google).**

[![License: GPL v3](https://img.shields.io/badge/License-GPL_v3-blue.svg)](LICENSE)
[![Base: Android-x86](https://img.shields.io/badge/Free-Android--x86-brightgreen.svg)]()
[![Base: Aluminium OS](https://img.shields.io/badge/Est%C3%A1ndar-Aluminium%20OS-informational.svg)]()
[![Estado: v2.0.0-dev](https://img.shields.io/badge/Estado-v2.0.0--dev-orange.svg)]()

[Êttao](#êttao-der-proyêtto) •
[Biçión Henerâh](#biçión-henerâh) •
[Lâ dôh ediçionê](#lâ-dôh-ediçionê) •
[Arquitêttura](#arquitêttura) •
[Îttaladôh Windows](#îttaladôh-windows) •
[Requiçitô](#requiçitô) •
[Êttao y roâmmâh](#êttao-y-roâmmâh) •
[Êttrûttura](#êttrûttura-der-repoçitorio) •
[Créditô y liçençiâ](#créditô-y-liçençiâ)

</div>

> **Idioma / Lengua:** [Andalûh (EPA)](README.md) · [Español](README.es.md)

---

## Êttao der proyêtto

> **TapeOS v2.0.0-dev — recôttrûççión en curço (27-11-2026).** Er proyêtto cambia de baçe:
> abandona ChromeOS/ChromiumOS y çe recôttruye çobre **Android**. Êtte README dêkribe la
> arkîtêttura ôhhetibo de la v2; er îttaladôh y er framework çe êttán reêkkribiendo.

---

## Biçión Henerâh

**TapeOS** êh un çîttema operatibo propio naçío en Andaluçía, publicao como çôttware libre (GPLv3).
Convierte ordenadorê x86_64 en equipô **Android de êccritorio** — êccritorio con bentanâ, murtitarea
y aplicaçionê Android — en dôh ediçionê, çegún la relaçión con Google que quierâ:

- **TapeOS Free**: baçe **Android-x86** (AOSP pa x86, Apache 2.0). Çin Google: cuenta locâh,
  Aurora Store, F-Droid y âpps APK.
- **TapeOS** (Êttándâ): baçe **Aluminium OS / GoogleBook OS**, er çîttema de êccritorio Android de
  Google, con Google Play, Gemini y çû çerbiçiô.

Tôh lô componentê propiô de TapeOS (îttaladôh, framework de arranque, parxê y erramientâ) çon
çôttware libre baho GPLv3. Lô componentê de Google çon propietariô de Google y **çolo çe dêccargan de
çû fuentê ofiçialê; TapeOS no lô redîttribuye ni êttá afiliao a Google**.

---
## Lâ dôh ediçionê

| | **TapeOS Free** | **TapeOS** (Êttándâ) |
|---|---|---|
| Baçe | [Android-x86](https://www.android-x86.org/) — Android Open Source Project portao a x86 (Apache 2.0) | Aluminium OS / GoogleBook OS — build de êccritorio Android de Google (`lapis`) |
| Google | Ninguno: cuenta locâh en er primêh arranque | Google Play, Gemini y çerbiçiô de Google |
| Tiendâ de âpps | Aurora Store, F-Droid y APK | Google Play Store |
| Liçençia de la baçe | 100 % çôttware libre | Componentê propietariô de Google |
| Dêccarga de la baçe | ISO ofiçiâh de android-x86.org / OSDN | Imahen de recuperaçión pública de Google (dl.google.com) |
| Público ôhhetibo | Equipô rêccatáô, çoberanía dihitâh, çero cuentâ | Portátilê y PC modênnô, çuçeçôh de ChromeOS |
| Âttualiçaçionê | Releaçê de Android-x86 + Framework TapeOS | Nuebâ buildê de Google + Framework TapeOS |

Ambâ ediçionê comparten er mîmmo îttaladôh de Windows, la mîmma detêççión automática de hardware y er
mîmmo modelo de dîttribuçión **Late-Binding**: TapeOS çolo dîttribuye çu framework lihero (~150-200 MB);
la baçe çe dêccarga limpia de çu fuente ofiçiâh y nunca çe aloha ni çe redîttribuye.

---

## Arquitêttura

```text
  [ 1. Detección ] [ 2. Selección ] [ 3. Descarga ] [ 4. Parcheo ] [ 5. Grabación ]
   CPU / GPU / EFI      Edición        Base oficial      Framework TapeOS    USB o .img listo
   (Intel/AMD)          (Free/Est.)    (sin modificar)   (GRUB+kernel+init)  (sector a sector)
```

1. El îttaladôh detêtta el hardware: CPU, GPU, firmware (UEFI x64 / ia32 / BIOS legacy) y BitLocker.
2. Elihe la ediçión (Free o Êttándâ) y la imahen baçe corrêppondiente.
3. Dêccarga la baçe limpia de çu fuente ofiçiâh (ISO de Android-x86 o recovery de Google).
4. Inyêtta el **Framework TapeOS**: GRUB propio, kernel, initramfs y parxê por hardware, âttibáô en
   tiempo de arranque mediante `options=` en `grub.cfg`, çin modificâh la baçe.
5. Graba er pendribe çêttôh a çêttôh o henera un arxibo `.img`.

### Cadena de arranque

```text
TapeOS Free (Android-x86)
  UEFI/BIOS  →  GRUB TapeOS  →  kernel Android-x86  →  initramfs TapeOS  →  Android sin Google

TapeOS Estándar (Aluminium OS)
  UEFI x64   →  GRUB TapeOS  →  kernel propio  →  stage0 (initramfs)  →  Android de Google
```

Nota çobre la ediçión êttándâ: lâ buildê de êccritorio de Google uçan îttrûççionê de CPU reçientê
(GFNI, AVX-VNNI, SHA-NI, VAES, VPCLMULQDQ, AVX-IFMA) que muxô portátilê no tienen. Er kernel der
Framework TapeOS lâ **emula por çôttware** en er hêttôh de îttrûççionê imbálidâ y aplica lô parxê
binariô mínimô neçeçariô, por lo que también arranca en portátilê anteriorê a 2021 (mâh lento que
en hardware con çoporte natibo). Lô CPU çin AVX2 no pueden arrancâh la baçe de Google. Detayê:
[`docs/ARQUITECTURA.md`](docs/ARQUITECTURA.md).

---

## Îttaladôh Windows

El îttaladôh çe recôttruye çobre er îttaladôh de la v1: er detêttôh de hardware y er flaçêh USB çe
reutiliçan; lô módulô atáô a ChromeOS çe reêccriben pa lâ nuebâ baçê.

```text
installer/windows/
  TapeOS-Installer.ps1      # GUI interactiva (Windows Forms)
  TapeOS-CLI.ps1            # asistente por consola (TUI)
  modules/
    HardwareDetector.psm1   # CPU, GPU, firmware, TPM, BitLocker (reutilizado)
    BaseDownloader.psm1     # descarga de la base (Android-x86 / recovery de Google)
    ImagePatcher.psm1       # inyección del Framework TapeOS en la base
    UsbFlasher.psm1         # grabador sector a sector con protección de discos
    BootManager.psm1        # GRUB y configuración de arranque
```

Fluho ôhhetibo: elehîh ediçión → elehîh modo (**Live-USB** o **creâh `.img`**) → 1 clîh (detêttâh,
dêccargâh, parxeâh, grabâh). Gía completa: [`docs/INSTALACION_WINDOWS.md`](docs/INSTALACION_WINDOWS.md).

> El îttaladôh de la v2 êttá en recôttrûççión; êtta êh la êttrûttura ôhhetibo.

---
## Requiçitô

| | **TapeOS Free** | **TapeOS** (Êttándâ) |
|---|---|---|
| CPU | x86_64 (Intel/AMD) | x86_64 con **AVX2** (lô CPU çin AVX2 no arrancan la baçe de Google) |
| Firmware | UEFI x64 o BIOS legacy | UEFI x64 |
| RAM | 2 GB mínimo, 4 GB recomendao | 4 GB mínimo, 8 GB recomendao |
| Dîcco | USB de 8 GB o dîcco de 16 GB | USB de 16 GB o dîcco de 32 GB |
| Gráfica | Intel/AMD/NVIDIA bía Mesa (KMS) | Intel (i915/xe); AMD êpperimentâh |
| Secure Boot | Deçâttibao | Deçâttibao |
| BitLocker / Fast Startup | Deçâttibáô çi çe îttala hunto a Windows | Deçâttibáô çi çe îttala hunto a Windows |

La matrîh completa de compatibilidá, con lo ya berificao y lo pendiente de pruebâ, êttá en
[`docs/COMPATIBILIDAD.md`](docs/COMPATIBILIDAD.md). Aún no ay equipô berificáô con lâ nuebâ baçê.

---

## Êttao y roâmmâh

| Componente | Êttao |
|---|---|
| Documentaçión v2 (README, arquitêttura, îttalaçión, compatibilidá) | Exo |
| Baçe Free (Android-x86) | Integraçión en curço |
| Baçe êttándâ (Aluminium OS / GoogleBook OS) | Integraçión en curço |
| Framework (kernel, initramfs, parxê) | En recôttrûççión |
| Îttaladôh Windows (GUI/CLI/EXE) | En recôttrûççión |
| Imáhenê de prueba | Ninguna berificá todabía |

- [ ] Framework Free: kernel Android-x86 + initramfs + parxê de hardware.
- [ ] Framework êttándâ: kernel con emulaçión ISA + stage0 + parxê de libreríâ.
- [ ] Îttaladôh Windows adâttao a lâ dôh baçê.
- [ ] Matrîh de compatibilidá berificá en hardware reâh.
- [ ] Identidá andaluça en er çîttema (bandera, fondô, erramientâ de biembenida).

---

## Êttrûttura der repoçitorio

```text
TapeOS/
  docs/                      # arquitectura, instalación y compatibilidad
    assets/                  # imágenes de la documentación
  tools/
    epa-translate.py         # generador de textos en andalûh (EPA)
  README.md                  # andalûh (EPA)
  README.es.md               # español
  CHANGELOG.md
  CONTEXT.md                 # contexto local del proyecto (no se publica)
  REGLAS.md                  # reglas permanentes (no se publica)
  LICENSE                    # GPLv3
```

`installer/` y `framework/` çe añadirán a medida que çe recôttruya er código (bêh roâmmâh).

---

## Créditô y liçençiâ

- **Android-x86**: proyêtto de [Chih-Wei Huang y la comunidá](https://www.android-x86.org/) que porta
  AOSP a x86 (Apache 2.0). TapeOS Free uça çû releaçê como baçe; la atribuçión êh obligatoria por la
  liçençia Apache 2.0.
- **AOSP**: Android Open Source Project (Apache 2.0 / GPLv2).
- **Aluminium OS / GoogleBook OS**: er çîttema de êccritorio Android de Google. TapeOS êh un proyêtto
  independiente, **no afiliao a ni rêppardao por Google**. TapeOS no redîttribuye lâ imáhenê de
  Google: el îttaladôh lâ dêccarga de lô çerbidorê ofiçialê y a eyâ aplican lô términô de Google.
- **Mesa / Linux**: drivers gráficô y kernel (MIT/GPLv2).
- **AndaluGeeks / [andaluh-py](https://github.com/andalugeeks/andaluh-py)**: trâl-literaçión
  êppañôh → andalûh (EPA) uçá en êtta documentaçión.
- **DiploTech**: marca perçonâh de Jesús Castilla, autora der proyêtto TapeOS.

---

## Liçençia

TapeOS (código propio: îttaladôh, framework, parxê y documentaçión) çe dîttribuye baho **GNU GPLv3**.
Cá çîttema baçe conçerba çu liçençia orihinâh: Apache 2.0 pa Android-x86/AOSP; lô componentê de
Google êttán çuhetô a lô términô de Google.


