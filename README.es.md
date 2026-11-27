<div align="center">

<img src="docs/assets/diplotech-logo.png" alt="DiploTech" width="180" />

# TapeOS

### Android de escritorio en tu PC, con identidad andaluza

**Dos ediciones: TapeOS Free (Android-x86, sin Google) y TapeOS (Aluminium OS / GoogleBook OS, con Google).**

[![License: GPL v3](https://img.shields.io/badge/License-GPL_v3-blue.svg)](LICENSE)
[![Base: Android-x86](https://img.shields.io/badge/Free-Android--x86-brightgreen.svg)]()
[![Base: Aluminium OS](https://img.shields.io/badge/Est%C3%A1ndar-Aluminium%20OS-informational.svg)]()
[![Estado: v2.0.0-dev](https://img.shields.io/badge/Estado-v2.0.0--dev-orange.svg)]()

[Estado](#estado-del-proyecto) •
[Visión General](#visión-general) •
[Las dos ediciones](#las-dos-ediciones) •
[Arquitectura](#arquitectura) •
[Instalador Windows](#instalador-windows) •
[Requisitos](#requisitos) •
[Estado y roadmap](#estado-y-roadmap) •
[Estructura](#estructura-del-repositorio) •
[Créditos y licencias](#créditos-y-licencias)

</div>

> **Idioma / Lengua:** [Andalûh (EPA)](README.md) · [Español](README.es.md)

---

## Estado del proyecto

> **TapeOS v2.0.0-dev — reconstrucción en curso (27-11-2026).** El proyecto cambia de base:
> abandona ChromeOS/ChromiumOS y se reconstruye sobre **Android**. Este README describe la
> arquitectura objetivo de la v2; el instalador y el framework se están reescribiendo.

---

## Visión General

**TapeOS** es un sistema operativo propio nacido en Andalucía, publicado como software libre (GPLv3).
Convierte ordenadores x86_64 en equipos **Android de escritorio** — escritorio con ventanas, multitarea
y aplicaciones Android — en dos ediciones, según la relación con Google que quieras:

- **TapeOS Free**: base **Android-x86** (AOSP para x86, Apache 2.0). Sin Google: cuenta local,
  Aurora Store, F-Droid y apps APK.
- **TapeOS** (Estándar): base **Aluminium OS / GoogleBook OS**, el sistema de escritorio Android de
  Google, con Google Play, Gemini y sus servicios.

Todos los componentes propios de TapeOS (instalador, framework de arranque, parches y herramientas) son
software libre bajo GPLv3. Los componentes de Google son propietarios de Google y **solo se descargan de
sus fuentes oficiales; TapeOS no los redistribuye ni está afiliado a Google**.

---
## Las dos ediciones

| | **TapeOS Free** | **TapeOS** (Estándar) |
|---|---|---|
| Base | [Android-x86](https://www.android-x86.org/) — Android Open Source Project portado a x86 (Apache 2.0) | Aluminium OS / GoogleBook OS — build de escritorio Android de Google (`lapis`) |
| Google | Ninguno: cuenta local en el primer arranque | Google Play, Gemini y servicios de Google |
| Tiendas de apps | Aurora Store, F-Droid y APK | Google Play Store |
| Licencia de la base | 100 % software libre | Componentes propietarios de Google |
| Descarga de la base | ISO oficial de android-x86.org / OSDN | Imagen de recuperación pública de Google (dl.google.com) |
| Público objetivo | Equipos rescatados, soberanía digital, cero cuentas | Portátiles y PC modernos, sucesor de ChromeOS |
| Actualizaciones | Releases de Android-x86 + Framework TapeOS | Nuevas builds de Google + Framework TapeOS |

Ambas ediciones comparten el mismo instalador de Windows, la misma detección automática de hardware y el
mismo modelo de distribución **Late-Binding**: TapeOS solo distribuye su framework ligero (~150-200 MB);
la base se descarga limpia de su fuente oficial y nunca se aloja ni se redistribuye.

---

## Arquitectura

```text
  [ 1. Detección ] [ 2. Selección ] [ 3. Descarga ] [ 4. Parcheo ] [ 5. Grabación ]
   CPU / GPU / EFI      Edición        Base oficial      Framework TapeOS    USB o .img listo
   (Intel/AMD)          (Free/Est.)    (sin modificar)   (GRUB+kernel+init)  (sector a sector)
```

1. El instalador detecta el hardware: CPU, GPU, firmware (UEFI x64 / ia32 / BIOS legacy) y BitLocker.
2. Elige la edición (Free o Estándar) y la imagen base correspondiente.
3. Descarga la base limpia de su fuente oficial (ISO de Android-x86 o recovery de Google).
4. Inyecta el **Framework TapeOS**: GRUB propio, kernel, initramfs y parches por hardware, activados en
   tiempo de arranque mediante `options=` en `grub.cfg`, sin modificar la base.
5. Graba el pendrive sector a sector o genera un archivo `.img`.

### Cadena de arranque

```text
TapeOS Free (Android-x86)
  UEFI/BIOS  →  GRUB TapeOS  →  kernel Android-x86  →  initramfs TapeOS  →  Android sin Google

TapeOS Estándar (Aluminium OS)
  UEFI x64   →  GRUB TapeOS  →  kernel propio  →  stage0 (initramfs)  →  Android de Google
```

Nota sobre la edición estándar: las builds de escritorio de Google usan instrucciones de CPU recientes
(GFNI, AVX-VNNI, SHA-NI, VAES, VPCLMULQDQ, AVX-IFMA) que muchos portátiles no tienen. El kernel del
Framework TapeOS las **emula por software** en el gestor de instrucciones inválidas y aplica los parches
binarios mínimos necesarios, por lo que también arranca en portátiles anteriores a 2021 (más lento que
en hardware con soporte nativo). Los CPU sin AVX2 no pueden arrancar la base de Google. Detalles:
[`docs/ARQUITECTURA.md`](docs/ARQUITECTURA.md).

---

## Instalador Windows

El instalador se reconstruye sobre el instalador de la v1: el detector de hardware y el flasher USB se
reutilizan; los módulos atados a ChromeOS se reescriben para las nuevas bases.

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

Flujo objetivo: elegir edición → elegir modo (**Live-USB** o **crear `.img`**) → 1 clic (detectar,
descargar, parchear, grabar). Guía completa: [`docs/INSTALACION_WINDOWS.md`](docs/INSTALACION_WINDOWS.md).

> El instalador de la v2 está en reconstrucción; esta es la estructura objetivo.

---
## Requisitos

| | **TapeOS Free** | **TapeOS** (Estándar) |
|---|---|---|
| CPU | x86_64 (Intel/AMD) | x86_64 con **AVX2** (los CPU sin AVX2 no arrancan la base de Google) |
| Firmware | UEFI x64 o BIOS legacy | UEFI x64 |
| RAM | 2 GB mínimo, 4 GB recomendado | 4 GB mínimo, 8 GB recomendado |
| Disco | USB de 8 GB o disco de 16 GB | USB de 16 GB o disco de 32 GB |
| Gráfica | Intel/AMD/NVIDIA vía Mesa (KMS) | Intel (i915/xe); AMD experimental |
| Secure Boot | Desactivado | Desactivado |
| BitLocker / Fast Startup | Desactivados si se instala junto a Windows | Desactivados si se instala junto a Windows |

La matriz completa de compatibilidad, con lo ya verificado y lo pendiente de pruebas, está en
[`docs/COMPATIBILIDAD.md`](docs/COMPATIBILIDAD.md). Aún no hay equipos verificados con las nuevas bases.

---

## Estado y roadmap

| Componente | Estado |
|---|---|
| Documentación v2 (README, arquitectura, instalación, compatibilidad) | Hecho |
| Base Free (Android-x86) | Integración en curso |
| Base estándar (Aluminium OS / GoogleBook OS) | Integración en curso |
| Framework (kernel, initramfs, parches) | En reconstrucción |
| Instalador Windows (GUI/CLI/EXE) | En reconstrucción |
| Imágenes de prueba | Ninguna verificada todavía |

- [ ] Framework Free: kernel Android-x86 + initramfs + parches de hardware.
- [ ] Framework estándar: kernel con emulación ISA + stage0 + parches de librerías.
- [ ] Instalador Windows adaptado a las dos bases.
- [ ] Matriz de compatibilidad verificada en hardware real.
- [ ] Identidad andaluza en el sistema (bandera, fondos, herramientas de bienvenida).

---

## Estructura del repositorio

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

`installer/` y `framework/` se añadirán a medida que se reconstruya el código (ver roadmap).

---

## Créditos y licencias

- **Android-x86**: proyecto de [Chih-Wei Huang y la comunidad](https://www.android-x86.org/) que porta
  AOSP a x86 (Apache 2.0). TapeOS Free usa sus releases como base; la atribución es obligatoria por la
  licencia Apache 2.0.
- **AOSP**: Android Open Source Project (Apache 2.0 / GPLv2).
- **Aluminium OS / GoogleBook OS**: el sistema de escritorio Android de Google. TapeOS es un proyecto
  independiente, **no afiliado a ni respaldado por Google**. TapeOS no redistribuye las imágenes de
  Google: el instalador las descarga de los servidores oficiales y a ellas aplican los términos de Google.
- **Mesa / Linux**: drivers gráficos y kernel (MIT/GPLv2).
- **AndaluGeeks / [andaluh-py](https://github.com/andalugeeks/andaluh-py)**: transliteración
  español → andalûh (EPA) usada en esta documentación.
- **DiploTech**: marca personal de Jesús Castilla, autora del proyecto TapeOS.

---

## Licencia

TapeOS (código propio: instalador, framework, parches y documentación) se distribuye bajo **GNU GPLv3**.
Cada sistema base conserva su licencia original: Apache 2.0 para Android-x86/AOSP; los componentes de
Google están sujetos a los términos de Google.


