# Arquitectura de TapeOS v2

> Estado: documento de referencia de la v2 (27-11-2026). Describe la arquitectura objetivo.
> Los componentes marcados [PENDIENTE] aún no existen tras el reset del repositorio.

## 1. Principio general: Late-Binding

TapeOS **no aloja ni redistribuye imágenes monolíticas** del sistema. El modelo es Late-Binding:

- Las **bases** permanecen limpias e intactas, descargadas de sus fuentes oficiales:
  - Free: ISO de **Android-x86** (android-x86.org / OSDN).
  - Estándar: imagen de recuperación pública de **Google** para Aluminium OS / GoogleBook OS
    (dl.google.com).
- El desarrollador **solo** mantiene y distribuye el **Framework TapeOS** (~150-200 MB: GRUB,
  kernel, initramfs y scripts de parcheo) y el instalador de Windows.
- Los parches se activan en tiempo de arranque mediante `options=...` en `grub.cfg` y se ejecutan
  desde el initramfs (hooks de runtime), sin modificar la partición base.

## 2. Edición Free (Android-x86)

### 2.1 Base
- Android-x86: AOSP portado a x86 por la comunidad (Apache 2.0). Última release oficial 9.0-r2
  (Android 9, kernel 4.19); rama `r-x86` en desarrollo.
- Sin servicios de Google: cuenta local, Aurora Store, F-Droid y navegador libre.

### 2.2 Qué añade el Framework TapeOS [PENDIENTE]
- GRUB propio legible, sin menús de configuración de la base.
- Parches automáticos derivados del hardware detectado (GPU, WiFi, Bluetooth, audio, táctil).
- zram, perfiles de rendimiento y diagnóstico (logs por arranque).

### 2.3 Cadena de arranque
```text
Firmware (UEFI x64 / BIOS legacy)
  └─ GRUB TapeOS (grub.cfg con options=...)
       └─ kernel Android-x86
            └─ initramfs TapeOS (parches en RAM)
                 └─ Android sin Google
```

## 3. Edición estándar (Aluminium OS / GoogleBook OS)

### 3.1 Base
- Aluminium OS es el sistema de escritorio Android de Google para portátiles "Googlebook",
  sucesor de ChromeOS. TapeOS usa las imágenes de recuperación públicas de Google
  (builds `lapis`) como base, descargadas en el momento de la instalación.

### 3.2 Instrucciones de CPU emuladas
Las builds de Google usan instrucciones recientes que muchos portátiles no tienen:

| Instrucción | Uso | Tratamiento |
|---|---|---|
| GFNI | Galois Field (hash) | Emulada en el gestor `#UD` del kernel |
| AVX-VNNI | Redes neuronales | Emulada |
| SHA-NI | SHA-256 acelerado | Emulada + parches binarios (libz/libcrypto) para el camino caliente |
| VAES / VPCLMULQDQ | AES / carry-less | Emulada |
| AVX-IFMA | Aritmética modular | Emulada |

- El handler de instrucción inválida (`#UD`) decodifica y emula la instrucción sobre el estado FPU
  guardado; es correcto pero lento (aprox. microsegundos por instrucción).
- Los **parches binarios** se aplican solo cuando el SHA-256 del binario original coincide
  (manifest anclado por hash); si la build cambia, el parche se desactiva silenciosamente.
- Los CPU **sin AVX2** no arrancan la base de Google (el enlazador dinámico de Android usa AVX2).

### 3.3 Servicios de seguridad sustituidos por software
El hardware de seguridad de Google (chip GSC / Trusty) no existe en un PC. El framework sustituye
los servicios que lo necesitan:

- Gatekeeper por software (desbloqueo con contraseña).
- KeyMint/keystore por software; StrongBox oculto.
- Weaver/Secretkeeper ocultos en el manifiesto VINTF.

**Aviso de seguridad**: con estos sustitutos el sistema arranca y se usa, pero no es un dispositivo
seguro; SELinux queda en modo permisivo. No usar para datos sensibles.

### 3.4 Cadena de arranque
```text
UEFI x64
  └─ GRUB TapeOS
       └─ kernel propio (emulación ISA + parches)
            └─ stage0 (initramfs busybox): monta particiones, aplica hooks
                 └─ /system/bin/init (Android de Google, sin modificar)
```

## 4. Framework TapeOS (componentes comunes)

- **GRUB**: menú propio (normal, verbose, seguro, consola, apagar) generado con las opciones
  detectadas.
- **Kernel**: perfiles por plataforma (Intel/AMD), módulos por hardware detectado.
- **Initramfs**: busybox + scripts de parcheo en RAM.
- **Parches**: scripts por opción (`options=`) — GPU, WiFi, audio, táctil, zram, etc.
- **Diagnóstico**: logs por arranque (`logs/boot-N/`) y detección de hardware (`hwdetect.txt`).

## 5. Instalador Windows [PENDIENTE]

Módulos previstos en `installer/windows/modules/`:

- `HardwareDetector.psm1` — CPU, GPU, firmware, TPM, BitLocker (reutilizado de la v1).
- `BaseDownloader.psm1` — descarga de la base oficial con verificación SHA-256.
- `ImagePatcher.psm1` — inyección del framework en la base.
- `UsbFlasher.psm1` — grabación sector a sector con protección de discos.
- `BootManager.psm1` — GRUB y configuración de arranque.

Requisito de entorno: el usuario final no necesita WSL; WSL solo se usa para construir.

## 6. Estructura de directorios prevista

```text
TapeOS/
  installer/windows/   # instalador GUI/CLI + módulos
  framework/           # GRUB, kernel, initramfs y parches
  tools/               # herramientas de construcción y validación
  docs/                # documentación
```

## 7. Licencias y aviso legal

- Código propio de TapeOS: GPLv3.
- Android-x86 / AOSP: Apache 2.0 (atribución obligatoria).
- Componentes de Google: propietarios; se descargan de los servidores oficiales y aplican sus
  términos; TapeOS no los redistribuye y no está afiliado a Google.
