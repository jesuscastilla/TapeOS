# Arquitectura de TapeOS

> Estado: documento reescrito el 06-12-2026 para la transicion v2.5 -> v3. Describe el modelo hibrido aprobado, las cuatro capas ortogonales, el contrato comun de artefactos y el estado actual del repositorio (release `v2.0.0-alpha.7`).

## 1. Modelo hibrido: dos ediciones, dos modelos de distribucion

TapeOS mantiene **dos ediciones oficiales** con modelos de distribucion distintos y complementarios:

- **TapeOS Full (`full`) — Late-Binding sobre GoogleBook OS**: la imagen base oficial de Google (recoveries `moonstone` R6, Lenovo `ruby`, ASUS `lapis`, Dell `mica`, HP `quartz`) se descarga limpia en el equipo del usuario. TapeOS extrae `super.img` en flujo e inyecta encima su Framework (kernel Linux 6.18.21, `stage0` initramfs, perfiles de hardware, runtime y pulido de escritorio). De esta forma Play Store, Widevine y Play Integrity siguen funcionando con su certificacion original y TapeOS **no redistribuye ni aloja componentes propietarios de Google**.
- **TapeOS Free (`free`) — transicion a Platform Build (AOSP + Android-Generic)**: hoy es Late-Binding sobre **Bliss OS 16 / Zenith FOSS** (Android 13/14 AOSP, `system.efs` EROFS) con reserva **Android-x86 9.0-r2** para CPUs sin `SSE4.2`. La direccion aprobada es compilar `system`/`vendor`/`product` desde fuentes propias (AOSP + Android-Generic o base equivalente validada), publicando payloads 100 % FOSS. Detalles: [PLATAFORMA_FREE.md](PLATAFORMA_FREE.md).

## 2. Las cuatro capas ortogonales

1. **Base comun inmutable**: todo el runtime de TapeOS es el mismo para ambas ediciones: `stage0_init.sh`, `hook.sh`, `load_profiles.sh`, `hwdetect.sh`, `optimize.sh`, demonios nativos (`tapeos_splash`, `tapeos_ddcci`, `tapeos_patch_diag`, `tapeos_lid_open`), overlays RRO firmados y firmware comun. No existe `hook_full.sh` ni `hook_free.sh`: la diferenciacion se hace por deteccion en vivo (`/sys/class/drm/card*/device/driver`, DMI, CPU) y por `tapeos.edition=` / `EDITION=` en la configuracion.
2. **Flavors de producto ligeros**: `framework/flavors/{free,full}/` solo declaran lo que varia: `EDITION.json`, lista de modulos, fragmento de kernel, `tapeos.cfg` y plantilla GRUB.
3. **Kernel desacoplado con fragmentos Kbuild**: un unico `base.config` con lo critico integrado (`=y`: EROFS, SquashFS, ISO9660, UDF, OverlayFS, BINDER, PSI) mas `free.fragment` y `full.fragment`, fusionados con `scripts/kconfig/merge_config.sh`. Se elimina la generacion de `.config` mediante logica Python duplicada.
4. **Ensamblador independiente de Soong**: un unico generador produce la imagen final a partir del contrato de artefactos, sin importar de donde venga el payload.

## 3. Contrato comun de artefactos

| Artefacto | `free` | `full` |
|---|---|---|
| Payload de sistema | `system.efs` + `vendor.efs` + `product.efs` (AOSP/AG) o Bliss OS | `super.img` extraido de GoogleBook OS |
| Kernel | `BOOTX64.EFI`, `stage0.cpio`, `modules/`, `EDITION.json` | Identico |
| Firmware | `firmware_free.efs` (volumen desacoplado montado en `/postinstall/tapeos/firmware`) | `firmware_full.efs` |
| Runtime | `stage0_init.sh`, `hook.sh`, perfiles, demonios, RRO | Identico |
| Arranque | MBR Legacy + UEFI x64 | UEFI x64 (+ MBR opcional) |

Canal de actualizacion del firmware desacoplado: 	ools/pack_firmware.py empaqueta los conjuntos declarados en ramework/base/firmware-manifest.json en dist/firmware-{free,full}.zip con su irmware-manifest.json (tamanos y SHA-256). El volumen se monta en /postinstall/tapeos/firmware, de modo que actualizar blobs (Wi-Fi 7, microcodigo Xe, SOF) no recompila Android ni el kernel.

## 4. Estructura objetivo de repositorios

```text
tapeos-workspace/
  platform/                      # Solo free: AOSP + Android-Generic (repo tapeos-platform)
    .repo/local_manifests/       # 10-pc-hal.xml, 20-tapeos-platform.xml
    device/tapeos/{common,free}/
    vendor/tapeos/{foss,firmware}/
  framework/                     # Repo TapeOS (monorepo actual)
    base/                        # runtime, stage0, perfiles, demonios, overlays
    flavors/{free,full}/         # EDITION.json, tapeos.cfg, grub, fragmento kernel
    kernel/                      # base.config, free.fragment, full.fragment, build
    assemble/                    # mk_tapeos_img.sh, render_boot_config.py, manifiesto
  installer/                     # Windows/Linux/macOS, agnostico del proveedor
  tools/                         # validadores, firma, RRO, demonios C
```

El monorepo `TapeOS` consume los payloads de `tapeos-platform` por release o por ruta local, igual que hoy consume los recoveries oficiales.

## 5. Estado actual y plan de transicion

- **v2.0.0-alpha.7 (actual)**: ambas ediciones en Late-Binding. Framework completo con kernel Linux 6.18.21, 67 perfiles modulares, 7 overlays RRO, demonios nativos y los 12 ajustes de escritorio.
- **v2.5.0-alpha.1 (Fase 0)**: integridad de artefactos (`EDITION.json` regenerable y validado), version unica en `version.json`, validador `tools/validate_repo.py`, documentacion reescrita para la nueva arquitectura y preparacion del entorno WSL2.
- **v2.5.x (Fase 1)**: reorganizacion en capas (`base/`, `flavors/`, `kernel/`, `assemble/`), fragmentos Kbuild, plantilla GRUB y ensamblador unicos, firmware desacoplado.
- **v2.6.0-alpha.x (Fases 2-3)**: primer `free` compilado desde AOSP + Android-Generic, reproducible y arrancando en QEMU y hardware real.
- **v3.0.0 (Fases 4-5)**: `free` AOSP estable + `full` GoogleBook OS, mismo ensamblador e instalador, con CI de plataforma y releases de payloads.

## 6. Sistema de perfiles modulares

Los 67 scripts POSIX de `framework/base/profiles/` (9 categorias) son invocados por `load_profiles.sh` en cuatro fases estrictas: `early` (almacenamiento antes de montar raiz), `modopts` (parametros y blacklists en `/etc/modprobe.d`), `load` (cadenas de modulos en orden determinista) y `post` (submodulos, rfkill, ajustes finales), con autodeteccion en vivo sobre `/sys` (`PROFILES_AUTO=1`). El catalogo `catalog.json` es la unica fuente de verdad de la politica de seleccion; las implementaciones por plataforma (Windows/Linux) deben derivar de el.

## 7. Emulacion ISA y seguridad en `full`

Las builds de escritorio de Google compilan con `GFNI`, `AVX-VNNI`, `SHA-NI`, `VAES`, `VPCLMULQDQ` y `AVX-IFMA`. El kernel de TapeOS incluye un emulador en el manejador `#UD` y parches binarios anclados por SHA-256, requiriendo `AVX2` en la CPU. Seguridad declarada: Gatekeeper/KeyMint por software (`soft_gk`), StrongBox/Weaver ocultos en VINTF y SELinux permisivo; TapeOS no es un enclave criptografico certificado.

## 8. Entorno de compilacion de la plataforma Free

Compilacion AOSP prevista en WSL2 (Ubuntu 26.04 LTS dedicada; 24.04 sin imagen WSL oficial) sobre el equipo del mantenedor: Intel Core i5-11600K (12 hilos), 34 GB de RAM y SSD con presupuesto ajustado de 200-220 GB para el VHDX. Requisitos, procedimiento, presupuesto de espacio y criterios de aborto: [PLATAFORMA_FREE.md](PLATAFORMA_FREE.md).

## 9. Licencias

- Codigo propio de TapeOS (framework, perfiles, parches, instalador, herramientas): **GNU GPLv3**.
- AOSP / Android-x86 / Bliss OS: **Apache 2.0**. Android-Generic y Mesa 3D / minigbm / Linux Kernel: licencias MIT / BSD / GPLv2 respectivas.
- Componentes de Google: propietarios de Google, descargados de fuentes oficiales por el usuario final; TapeOS no los redistribuye ni esta afiliado a Google.