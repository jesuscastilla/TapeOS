# Historial de Cambios (Changelog) — TapeOS

Todas las modificaciones notables de este proyecto se documentarán en este archivo.
El historial completo de la v1 (ChromeOS/Brunch/openFyde, hasta v1.0.0-alpha.56) permanece
en Git bajo los tags `v1.0.0-alpha.*`.

## [2.5.0-alpha.2] — 30-12-2026

### HVL-1: runner e inventario inicial de hardware

- Añadidos un runner Python con suite `inventory` allowlisted, inventario CPU/PCI/USB/DMI y reporte JSON validado con esquema versionado.
- Los campos de serial y UUID no se recopilan; direcciones MAC y UUID que aparezcan en textos descriptivos se redactan. Los estados de fuentes ausentes se conservan como `WARN` o `ERROR`, sin afirmar compatibilidad funcional.
- Añadidas fixtures y pruebas unitarias para inventario incompleto, privacidad, coherencia de contadores y rechazo de suites no permitidas; CI ejecuta estas pruebas en PRs y en `main` (`.github/workflows/ci.yml`).

### Revisión independiente de seguridad y robustez (auditoría DeepSeek/Gemini)

- Distinción explícita de fuentes: ausente/ilegible -> `ERROR`, ruta ausente bajo `/sys` montado o 0 dispositivos -> `WARN`, CPU no x86_64 -> `UNSUPPORTED`; nodos de dispositivo sin `vendor`/`device` se contabilizan y degradan a `WARN`.
- `kernel` y `firmware` se leen del árbol probado (`/proc/sys/kernel/osrelease`, `/sys/firmware/efi`), nunca del host; `--role` se deriva del entorno y se rechazan combinaciones contradictorias; `timestamp_utc` se valida de verdad (patrón + fecha real con stdlib).
- Inventario USB por interfaz (`bInterfaceClass` y drivers funcionales), `chassis_type` en DMI y normalización de IDs hex (`0x8086` -> `8086`) alineada con `catalog.json`.
- Redacción ampliada (MAC punteadas y secuencias hex largas), `--git-commit` con SHA-1/SHA-256, validación sin dependencia obligatoria de `jsonschema` (`--no-validate`) y dependencias de CI fijadas por hash SHA-256 (PEP 668).

## [2.5.0-alpha.1] — 06-12-2026

### Fase 0 de la linea v2.5: reescritura de la documentacion, integridad de artefactos y version unica

- **Documentacion reescrita por completo para la nueva arquitectura hibrida**: `README.es.md` (maestro) y `README.md` (EPA) actualizados con el modelo hibrido (**TapeOS Free** hacia AOSP + Android-Generic, **TapeOS Completa** sobre GoogleBook OS), la arquitectura en cuatro capas ortogonales, el contrato comun de artefactos y la numeracion `v2.5 -> v2.6 -> v3.0`; `docs/ARQUITECTURA.md` reescrito, `docs/COMPATIBILIDAD.md` y `docs/INSTALACION_WINDOWS.md` actualizados, y nuevo `docs/PLATAFORMA_FREE.md` con el entorno WSL2, el presupuesto de espacio y los criterios de aborto.
- **Version unica**: nuevo `version.json` como fuente de verdad, leido por `tools/build-exe.ps1`, el instalador y el workflow; `CHANGELOG.md` validado contra el.
- **Integridad de artefactos**: nuevo `tools/refresh_edition_meta.py` regenera `EDITION.json` desde los binarios reales (hashes, tamanos, `kernel_release` y `module_count`); nuevo `tools/validate_repo.py` valida version, catalogos, manifiestos, formatos de archivo y documentacion; `tools/gen_module_report.py` incorpora `--check`.
- **Limpieza**: `dist/` sin los paquetes obsoletos `igpu`/`dgpu`; `.vscode/settings.json` fuera de Git (rutas locales del usuario).
- **Preparacion de la plataforma Free**: `tools/check_aosp_prereqs.sh`, `tools/setup_wsl_aosp.sh` y `.wslconfig.example` para el entorno WSL2.

## [2.0.0-alpha.7] — 06-12-2026

### Unificación en dos ediciones (`full` y `free`), solución de arranque `Free` en GTX 970, identidad visual limpia y 12 mejoras de escritorio

- **Unificación de la distribución en dos ediciones oficiales (`framework/flavors/{free,full}/`, instaladores Windows/Linux/macOS, `configure_editions.py`, `build_editions.sh`, `pack-framework.ps1`)**:
  - **`TapeOS Completa` (`full`)**: fusiona las anteriores variantes `igpu` y `dgpu` en un único paquete del Framework (`6.18.21-tapeos-full`, superconjunto completo de 2.126 módulos) con servicios de Google y Play Store, cubriendo automáticamente tanto portátiles y mini-PCs con gráficos integrados Intel (`i915`/`xe`) o AMD APU (`amdgpu` + RADV) como equipos de sobremesa y portátiles gaming con gráficas dedicadas NVIDIA (`nouveau` + GSP + `minigbm` + Mesa NVK), AMD Radeon RX (`amdgpu` + Mesa RADV) e Intel Arc (`xe`).
  - **`TapeOS Free` (`free`)**: edición 100 % libre de servicios de Google (`6.18.21-tapeos-free`, 2.334 módulos, BIOS MBR Legacy + UEFI x64, sin requisito `AVX2`) con soporte automático tanto de gráficas integradas como dedicadas (`nouveau` y `amdgpu`).
  - Mantenidos `igpu` y `dgpu` como alias retrocompatibles transparentes hacia `full` en scripts, CLI, catálogo y generadores de imágenes.
- **Corrección del bloqueo de arranque de `TapeOS Free` con gráficas NVIDIA dedicadas (`stage0_init.sh`, `hook.sh`)**:
  - Separación entre el nodo maestro KMS (`hwc.drm.device=/dev/dri/card*`) y el nodo de renderizado sin privilegios (`gralloc.gbm.device=/dev/dri/renderD*`), creando además `/dev/dri/renderD128` cuando `simpledrm` ocupó `card0`; esto elimina el error `-EACCES` en `gralloc.gbm_hack.so` que congelaba el arranque antes de mostrar `SystemUI` en tarjetas como GeForce GTX 970.
  - Selección de `HWC=drm` con `MULTI_PLANE=0` sobre `nouveau`, preservación de la barra de navegación al inicializar Vulkan (`init_hal_vulkan`) y montaje de `/new/postinstall` también en `free` para exponer el árbol de firmware de GPU.
- **Plan de 12 mejoras de escritorio, monitores 4K y pulido del sistema (`stage0_init.sh`, `hook.sh`, `optimize.sh`, `audio/gen_config.sh`)**:
  - **Play Store operativo (`DF-DFERH-01`) e identidad `TapeOS`**: preservación estricta de `ro.product.model` y la huella certificada del recovery base para ` DroidGuard`/GSF, sincronización horaria NTP temprana y disparo automático de `CheckinService` en los usuarios `0` y `10`, exponiendo `TapeOS` únicamente en `ro.product.marketname`, `device_name`, `bluetooth_name` y `net.hostname`.
  - **Fluidez en dGPU, 4K nativo y densidad por EDID**: eliminado el bucle `sync` cada 5 segundos que provocaba tirones periódicos de E/S, montado `/sys/kernel/debug` para permitir reclocking `nouveau.pstate=1`, ajustadas las escalas de animación a `0.5x`, activada la resolución nativa 4K por defecto (`nouveau.tapeos_cap_1080p=0`) y calculada automáticamente la densidad `wm density` a partir del tamaño físico real (mm) del EDID en `/sys/class/drm/*/edid`.
  - **Audio `Line Out` sin falso icono de auriculares**: `audio/gen_config.sh` excluye `Line Out` del nodo `headphone` y en chasis de sobremesa se silencian los nodos de inserción de jack analógico en `ueventd` para evitar el icono permanente de auriculares con altavoces de escritorio.
  - **Sin interfaz de batería en sobremesa (incluida la app *Diagnóstico*)**: nuevo binario estático `tapeos_patch_diag` (parcheo DEX en sitio con recálculo SHA-1/Adler-32/CRC-32 preservando el bloque APK Signature Scheme v2/v3) y overlay `tapeos-nobattery-diagnostics.apk` que ocultan la tarjeta de batería en equipos de escritorio sin afectar a portátiles.
  - **Brillo externo por VESA DDC/CI u ocultación automática**: nuevo servicio nativo `tapeos_ddcci` que enlaza el deslizador de brillo de Android con el registro VCP `0x10` (`0x37` I2C) en monitores compatibles, u oculta automáticamente el control de brillo en `SystemUI` (`tapeos_patch_diag --hide-titan-brightness` + `tapeos-nobrightness-systemui.apk`) cuando el monitor no soporta DDC/CI.
  - **Experiencia de escritorio coherente**: menús GRUB en inglés e idioma inicial `en-US` solo en el primer arranque (`.locale_initialized`), navegación fija de 3 botones (`navigation_mode=0` desactivando `NavigationBarModeGestural*`), eliminación de giro automático y su ficha rápida en PCs sin acelerómetro, tema oscuro esmeralda (`tapeos-theme-framework.apk`, `tapeos-theme-systemui.apk`) con fondo oficial `default_wallpaper.png` y arranque silencioso con pantalla gráfica (`tapeos_splash` + `bootsplash.rle` + `bootanimation.zip`), reservando la consola detallada al flag `-v` de GRUB y eliminando condicionales incompatibles con `grubx64.efi`.
- **Nuevas herramientas de compilación de demonios C y activos de marca (`tools/build_c_daemons.sh`, `tools/build_brand_assets.py`, `tools/build_static_rro.py`)**:
  - Demonios estáticos `musl-gcc -static -O2 -s` sin dependencias (`tapeos_splash`, `tapeos_ddcci`, `tapeos_patch_diag`).
  - Generación reproducible de iconos RGBA limpios, `.ico` multirresolución, cabeceras del instalador, splash y fondos a partir de `images/` eliminando artefactos de cuadrícula y marcas de agua; `build_static_rro.py` ampliado con `minSdkVersion=30`, `<color>`, `<string>`, cadenas UTF-8 `>127B` y `<drawable>` multi-configuración (7 overlays firmados v2).

## [2.0.0-alpha.6] — 04-12-2026

### Depuración integral del arranque real (dGPU, iGPU y Free), cargador GRUB UEFI y rediseño del instalador

- **Solución definitiva del bloqueo de arranque en `stage0` y `linkerconfig` (`framework/base/runtime/stage0_init.sh`, `framework/base/runtime/hook.sh`, `framework/kernel/build_editions.sh`)**:
  - **Montaje real de `devtmpfs` + `devpts` (`/dev/pts`) + `/dev/ptmx` (`0666`) + `/new/apex` + `/new/linkerconfig`**: al saltar `first_stage_init` hacia `init selinux_setup`, la ausencia de `/dev/ptmx` y `devpts` hacía fallar `logwrapper` (`Cannot create parent ptty`) e impedía ejecutar `linkerconfig`, provocando el cierre repetido de `keystore2` (`libandroidicu.so not found`) y un `InitFatalReboot` / *kernel panic* a los 38 segundos.
  - **Eliminación del apagado prematuro de `printk` (`1 1 1 1`) y mensajes de estado en vivo (`[TapeOS] ...` en `tty0`)**: `stage0` silenciaba la consola en `t = 0.50s`, dejando congelado en pantalla el último mensaje temprano del kernel (`hdaudioC0D2: Unable to configure, disabling`) cuando `nouveau`/`amdgpu`/`i915` tomaba el framebuffer KMS.
  - **Restauración obligatoria de permisos `0666` tras `mdev -s`**: BusyBox `mdev -s` sin `mdev.conf` reescribía `/dev/null` y `/dev/fb0` como `0660 root:root`, haciendo abortar a `adbd` y `system_server` (`failed to open /dev/null: Permission denied`) y bloqueando a `hwcomposer`. Ahora se fuerzan permisos `0666` y `0:1003` (`graphics`) justo antes de `mount --move /dev /new/dev`, y se bloquea `sermouse` para evitar el *panic* en `psmouse_reset` al reiniciar.
  - **Encadenado en vivo a `$T/stage0_init.sh` e invocación de `early_patch.sh` + `tapeos_bind_patches`**: el `stage0` embebido en el kernel delega automáticamente en `/tapeos/tapeos/stage0_init.sh` tras montar el volumen (permitiendo actualizar la lógica de arranque sin recompilar el kernel) y aplica los parches binarios SHA-256 antes de `dmctl` y en `hook.sh`.
- **Soporte completo de `TapeOS Free` (Bliss OS 16 / Android-x86) sobre Linux `6.18.21` (`stage0_init.sh`, `hook.sh`, `build_editions.sh`)**:
  - Eliminados `androidboot.hardware=android-desktop` y `androidboot.slot_suffix=_a` del `CONFIG_CMDLINE` de `free` (y saneado `/new/proc/cmdline` con `mount --bind`), permitiendo que Android `init` cargue `init.bliss_x86_64.rc` / `init.x86.rc` y ejecute ` ANDROID_ROOT=/system switch_root /new /init`.
  - Filtradas las órdenes `rm /dev/dri/card1` y `rm /dev/dri/renderD129` de `init.bliss_x86_64.rc` que dejaban sin GPU dedicada a equipos donde `simpledrm` ocupa `card0`, añadido `fakeboot.xml` para VINTF sin slots A/B, poblado `/apex/com.android.runtime` + `device.prop` DMI y adaptado `/system/etc/init.sh` para detectar tarjetas DRM modernas en `/sys/class/drm/card*` (`GPU_OVERRIDE`) y evitar `NullPointerException` de `KeyButtonDrawable` en modo software (`HWACCEL=0`), además de limitar los overlays RRO `SDK=37` a bases `SDK >= 36`.
- **Cargador GRUB UEFI autónomo (`framework/base/runtime/efi/grubx64.efi`, `BootManager.psm1`, `FrameworkBuilder.psm1`, `make_tapeos_image.sh`, `install.sh`)**:
  - Incorporado `grubx64.efi` como `\EFI\BOOT\BOOTX64.EFI` cargando el kernel `\EFI\BOOT\KERNELX64.EFI`, de modo que los equipos UEFI muestran ahora el menú completo de TapeOS (Normal, 4K, Modo Seguro, Diagnóstico e Instalar en disco interno, respetando `loglevel=7`) y aplican siempre `options=` y `modprobe.blacklist=` igual que en BIOS MBR.
  - Invalidación automática de la caché `C:\TapeOS\framework` mediante comparación SHA-256 contra `framework-manifest.json`.
- **Permisos POSIX en volúmenes `ext4`, Modo Seguro `nomodeset` y máquinas virtuales sin VirGL (`stage0_init.sh`, `hook.sh`, `early_patch.sh`, `install.sh`, `make_tapeos_image.sh`)**:
  - Corregido el fallo `cannot execv('/postinstall/tapeos/soft_gk'): Permission denied` y el reinicio de `zygote` cuando el volumen `TAPEOS` está en `ext4` (instalaciones a SSD/NVMe o imágenes `>= 4 GiB`), normalizando permisos `0755`/`0644` (`0:0`), preparando los binarios y librerías parcheadas/Vulkan en `tmpfs` (`/tmp/tapeos_rt`, `0755`) antes de `mount --bind` y habilitando `ext4` automático en `install.sh` si algún payload supera 4 GiB.
  - Activación inmediata de `GPU_SW=1` (SwiftShader + `minigbm` lineal) bajo `nomodeset` o framebuffer puro (`simpledrm`), y detección automática de `virtio_gpu` sin aceleración 3D (`-virgl`) en `TapeOS Free`.
- **Rediseño y simplificación del instalador de Windows (`TapeOS-Installer.ps1`, `TapeOS-CLI.ps1`, `BaseDownloader.psm1`, `tools/build-exe.ps1`)**:
  - Reestructurada la interfaz gráfica en un asistente claro de **3 pasos** con tarjetas visuales de hardware, modo automático recomendado de 1 clic, filtrado estricto de servidores oficiales compatibles por edición (impidiendo combinaciones inválidas como mezclar `dgpu` con una ISO de Android-x86), selector único inteligente de archivo local (`.zip`/`.xz`/`.iso`/`.img`), tarjeta de resumen previa e indicador de 4 etapas en vivo.
  - Corregido el arranque autónomo del `.exe` fuera del repositorio en PowerShell 5.1 (`Find-TapeOSProjectRoot` evitaba el patrón `return (try { ... })` que invocaba `try` como cmdlet y protegía rutas en raíz de unidad como `D:\`), añadiendo validación AST de palabras clave en `tools/build-exe.ps1`.

## [2.0.0-alpha.5] — 30-11-2026

### Solución del error HTTP 404 en el instalador autónomo, publicación de paquetes del Framework y descargas SourceForge

- **Publicación y resolución de paquetes del Framework (`FrameworkBuilder.psm1`, `tools/pack-framework.ps1`, `TapeOS-Installer.ps1`, `TapeOS-CLI.ps1`)**:
  - Empaquetados y publicados en GitHub Releases (`latest-build`) los cuatro paquetes ligeros (`TapeOS-Framework-free.zip`, `TapeOS-Framework-igpu.zip`, `TapeOS-Framework-dgpu.zip` y `TapeOS-Runtime.zip` + `framework-manifest.json`), añadiendo el parámetro `-Upload` a `tools/pack-framework.ps1` y búsqueda automática de respaldo vía API de GitHub Releases cuando el `.exe` se ejecuta fuera del repositorio.
  - Corregida la búsqueda de raíz del proyecto (`Find-TapeOSProjectRoot` recorriendo hasta 4 niveles padre) para que al ejecutar `dist\TapeOS-Installer-*.exe` localice inmediatamente `framework\` en local sin descargar nada.
  - Sustituida `ZipFile.ExtractToDirectory` por `Expand-TapeOSZipOverwrite` en `.NET 4.x` / PowerShell 5.1 para permitir sobrescritura limpia al instalar múltiples ediciones en `C:\TapeOS\framework`.
- **Endurecimiento de descargas HTTP y réplicas SourceForge (`BaseDownloader.psm1`, `framework/assemble/bases/catalog.json`, `tools/fetch_base.py`)**:
  - `Start-TapeOSDownload` emplea `User-Agent: Wget/1.21.4` en enlaces `sourceforge.net` (forzando redirección `302`/`206` al binario `.iso` real en vez de la página HTML de cuenta atrás), bloquea respuestas `text/html` accidentales e incluye siempre la URL exacta y el código HTTP en cualquier excepción de red.
  - Actualizada la variante ligera de Android-x86 a `androidx86-8.1-r6` (`android-x86_64-8.1-r6.iso`), sustituyendo el enlace retirado `cm-x86-14.1-r5`.

## [2.0.0-alpha.4] — 28-11-2026

### Corrección de inyección en Windows, arbitraje dual de tarjetas Wi-Fi, ocultación de batería en sobremesa y publicación automática de Releases

- **Corrección del error `System.Int64` al inyectar imágenes base en Windows (`FrameworkBuilder.psm1`, `TapeOS-Installer.ps1`)**:
  - Eliminada la colisión por ámbito dinámico del parámetro `$ProgressCallback` entre `Install-TapeOSFrameworkAndPayloadToVolumes` y `Copy-TapeOSFileWithProgress` (renombrados a `$VolumeProgress` y `$OnFileProgress` con tipado explícito `[int64]`), que provocaba una llamada recursiva al copiar `super.img` (`Inyectando imagen base (super.img): 4 / 3520 MB` -> `System.Int64`).
- **Selección automática de la tarjeta de red Wi-Fi más moderna y bloqueo de secundarias (`HardwareDetector.psm1`, `BootManager.psm1`, `load_profiles.sh`, `hwdetect.sh`, `stage0_init.sh`)**:
  - En equipos con dos adaptadores inalámbricos simultáneos (p. ej. placas base con Intel AX201 CNVi integrada más una tarjeta PCIe/M.2 más reciente como **Qualcomm FastConnect 7800 Wi-Fi 7** `ath12k`), tanto el instalador de Windows como el arranque de Linux evalúan la generación y estado de cada adaptador, activan únicamente el perfil más moderno (`wifi-qualcomm-ath12k` + `bt-qualcomm`) y bloquean el adaptador secundario mediante `driver_override="tapeos-blocked"`, `unbind`, `modprobe -b`, `modprobe.blacklist=` en `grub.cfg` y `blacklist=` en `tapeos.cfg` (además de desautorizar el Bluetooth USB secundario huérfano y normalizar `wlan0`).
  - Añadido caso de prueba automatizado en `tools/test_profiles.sh` validando la coexistencia `17cb:1107` (`ath12k`) + `8086:43f0` (`iwlwifi`).
- **Ocultación completa del icono de batería en ordenadores de escritorio (`tools/build_static_rro.py`, `tools/nobattery-overlays/systemui.xml`, `hook.sh`, `optimize.sh`)**:
  - Añadido soporte de recursos `<dimen>` en `build_static_rro.py` (`TYPE_DIMENSION = 0x05`) y regenerados los APKs RRO firmados v2 incorporando `status_bar_composable_battery_icon_height=0dp`, `status_bar_battery_icon_height=0dp`, `status_bar_battery_icon_width=0dp`, `signal_cluster_battery_padding=0dp` y `signal_cluster_battery_padding_new=0dp`, ocultando así el componente Compose `UnifiedBattery` de `DesktopStatusBar` y Quick Settings que ignoraba `icon_blacklist`.
  - Reforzada la detección en `hook.sh` por tipo de chasis DMI de sobremesa (`3, 4, 5, 6, 7, 13, 15, 16, 24`) e ignorando baterías no presentes (`present=0`) o de periféricos USB/HID/Bluetooth, añadiendo `restorecon_recursive /product/overlay` en `early-init` y soporte también para TapeOS Free.
- **Publicación automática de versiones en GitHub Releases (`.github/workflows/release.yml`, `CHANGELOG.md`)**:
  - Reordenado `CHANGELOG.md` de más reciente a más antiguo y actualizada la resolución de versión en CI para elegir siempre la mayor versión SemVer (o tag `v*`).
  - El flujo publica ahora en cada versión tanto el canal continuo `latest-build` (preservando los paquetes `TapeOS-Framework-*.zip` y `TapeOS-Runtime.zip`) como el release versionado oficial `v<version>` marcado como `Latest` con sus notas extraídas automáticamente.

## [2.0.0-alpha.3] — 28-11-2026

### Instaladores multiplataforma, construccion autonoma del Framework y descarga multi-servidor

- **Construccion autonoma del Framework en el propio instalador (`FrameworkBuilder.psm1`, PS 5.1/.NET sin WSL ni Docker)**: motor nativo C# (`TapeOSNativeImageEngine`) que extrae en flujo `recovery.zip` de GoogleBook OS (desde Google o `cros.tech`) -> `super.img` + `super.layout` (`liblp` v10), `.bin.zip` / `.img.xz` de FydeOS/openFyde (via `ZipArchive` y `archiveint.dll` de Windows) -> `rootfs.img` ajustado al superbloque `ext2`/`ext4`, e `.iso` ISO9660 -> `system.efs`/`.sfs` + `ramdisk.img`; ensambla encima el Framework de TapeOS (`6.18.21`, 67 perfiles, `grub.cfg`, `tapeos.cfg` y sectores duales MBR+UEFI) directamente en el pendrive USB o en un archivo `.img` (`tools/pack-framework.ps1` empaqueta los zips ligeros del Framework para Releases).
- **Descarga automatica desde Google, cros.tech, FydeOS y Android-x86 (`BaseDownloader.psm1`, `tools/fetch_base.py`, `framework/assemble/bases/catalog.json`)**: consulta en vivo y verificacion SHA-256/MD5 contra `dl.google.com` y `cros.tech/googlebook/` (descubrimiento dinamico `platform=googlebook`: `moonstone`, `ruby`, `lapis`, `mica`, `quartz`), `fydeos.io` / `openFyde` (`iris`, `apu`, `slim`, `hd`, `openfyde`) y `android-x86` / `blissos-x86` (`androidx86-9.0-r2`, `cm-x86-14.1-r5`, `blissos-16-foss`).
- **Arranque unificado en `stage0_init.sh`**: soporte simultaneo para `super.img` (GoogleBook OS desde Google o `cros.tech`), `rootfs.img` (FydeOS / openFyde mediante `OverlayFS` con bind de modulos `6.18.21` y firmware superpuesto) y `system.efs` / `system.sfs` + desempaquetado automatico de `ramdisk.img` (Android-x86 clasico y Bliss OS).
- **Instalador Windows reconstruido (solo espanol, PS 5.1, sin WSL)**: GUI redimensionable `TapeOS-Installer.ps1` (selector de servidor oficial y variante, validacion en Paso 3, confirmacion destructiva, selector de archivo base/imagen local y proteccion `FormClosing`), CLI `TapeOS-CLI.ps1`, lanzador elevado `Run-Installer.cmd`, orquestador `InstallerCore.psm1` y empaquetador `tools/build-exe.ps1` que genera un `.exe` realmente autocontenido (7 modulos + recursos embebidos en Base64, manifiesto UAC `-requireAdmin`, version Win32 valida y ZIP con rutas POSIX).
- **Nuevos instaladores Linux y macOS (universal)**: `installer/linux/tapeos-installer.sh` (lectura de `recommended_edition`, elevacion `sudo` sin reiniciar el asistente, proteccion de discos del sistema NVMe/eMMC/LVM/LUKS mediante `PKNAME`, `partprobe` y escritura de `grub.cfg` + `tapeos.cfg`) e `installer/macos/tapeos-installer.sh` (deteccion `leaf7_features` AVX2, reserva sin `python3`, coincidencia exacta de disco externo, verificacion de capacidad y `sudo dd`).
- **Imagenes anteriores retiradas** de `dist/` (pre-fusion); nuevo catalogo `installer/assets/images.json` + `tapeos-config.json` (imagesBaseUrl) para las 3 ediciones, e imagenes MBR+UEFI por defecto en `framework/assemble/make_tapeos_image.sh` con fallback automatico a `ext4` si algun payload supera 4 GiB.
- **MODE fiable en stage0 e instalador a disco interno endurecido**: `stage0_init.sh` acepta `mode=` desde GRUB, carga el arbol de modulos y `hwdetect` antes de ejecutar `install.sh`, soporta `metadata.img` en loop y apaga de forma limpia al terminar. `framework/base/runtime/install.sh` soporta NVMe/eMMC/SATA (excluyendo USB y tarjetas SD), GPT completo (`TAPEOS_EFI`/`TAPEOS_SYS`/`TAPEOS_META`/`TAPEOS_DATA`), dual-boot junto a Windows respetando la ESP existente (`EFI/tapeos/BOOTX64.EFI`), MBR Legacy y `ACTION=update`, reescribiendo `MODE=boot` en destino.
- **ImagePatcher y UsbFlasher robustos**: rutas relativas corregidas hacia `installer/assets/images.json` y `tapeos-config.json` (sin rutas locales fijas), refresco `Update-HostStorageCache` + `diskpart rescan` tras grabar, descarga con progreso via `Start-TapeOSDownload` (validando HTTP `206 PartialContent`), comprobacion previa de capacidad del USB y alineacion de escritura a 4096 bytes.
- **Deteccion y descargas corregidas**: HardwareDetector con CPUID fail-safe, separacion de Wi-Fi Qualcomm `ath12k` vs `ath11k` por Device ID, firmware UEFI/BIOS via registro + bcdedit + Get-ComputerInfo, clasificacion AMD por Device ID y MBR soportado por las tres ediciones (`detect_hardware.sh` alineado en chasis de sobremesa y MBR).
- **Base Free e inventario de modulos**: `tools/iso_extract.py` optimizado (bloques de 1 MiB e ignorando `.`/`..`), `tools/fetch_base.py` con verificacion SHA-256 y `tools/gen_module_report.py` corregido (continuaciones `\`, normalizacion `-`/`_` y lectura de `modules.builtin`) para generar `docs/MODULOS.md` sin falsos negativos.
- **CI de release continua**: `.github/workflows/release.yml` valida `tools/test_profiles.sh`, extrae la version de `CHANGELOG.md`, compila el EXE autocontenido, empaqueta Windows/Linux/macOS y publica ejecutables + CHANGELOG en GitHub Releases (`latest-build`).
- **Marca**: logos de `images/` integrados (banner, icono, bandeja) en GUI, EXE y documentacion.

## [2.0.0-alpha.2] — 28-11-2026

### Framework Linux 6.18.21 en 3 variantes, edición Dedicada (NVK/RADV/Arc) y 67 perfiles modulares
- **Tres paquetes compilados del Framework (`framework/flavors/{free,igpu,dgpu}/`)**:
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
- **Catálogo de bases modernas y soporte multi-recovery (`framework/assemble/bases/catalog.json` + `tools/fetch_base.py`)**:
  - **TapeOS Free actualizada a AOSP moderno**: adopción de **Bliss OS 16 / Bliss OS Zenith FOSS**
    (Android 13/14 AOSP, Apache 2.0, sin Google, contenedor `system.efs` EROFS soportado en
    `stage0_init.sh`), manteniendo Android-x86 9.0-r2 únicamente como reserva para CPUs sin `SSE4.2`.
  - **Soporte multi-recovery oficial en `igpu` y `dgpu`**: integración de los cinco recoveries
    oficiales (**`moonstone` R6** [por defecto en sobremesa y `dgpu`], `ruby` Lenovo, `lapis` ASUS,
    `mica` Dell XPS y `quartz` HP) con sincronización en vivo desde `production_recovery.json`.
- **Suite de 67 perfiles modulares de hardware (`framework/base/profiles/` + `catalog.json`)**:
  - Catálogo JSON v2.0 para el instalador/grabador y despachador `load_profiles.sh` en 4 fases
    (`early`, `modopts`, `load`, `post`) compatible con `options=` en `grub.cfg`, `PROFILES=` en
    `tapeos.cfg` y autodetección en vivo sobre `/sys`.
  - Herramientas `tools/detect_hardware.sh` (`--json`) y `tools/test_profiles.sh` (7/7 pruebas).
- **Documentación actualizada**: `README.es.md`, `README.md` (EPA), `docs/ARQUITECTURA.md`,
  `docs/COMPATIBILIDAD.md` y `docs/INSTALACION_WINDOWS.md` actualizados con las tres variantes y la
  edición dedicada completa.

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
