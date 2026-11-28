# Guía de Instalación en Windows — TapeOS v2

> El instalador de Windows v2 (GUI/CLI/EXE, PowerShell 5.1, sin WSL ni Docker) descarga automáticamente la imagen base limpia desde **Google (`dl.google.com`)**, **cros.tech**, **FydeOS / openFyde** o **Android-x86 / Bliss OS**, extrae en flujo el sistema (`super.img`, `rootfs.img` o `system.efs`/`.sfs`) y construye encima el Framework completo de TapeOS (`6.18.21-tapeos-*`, 67 perfiles modulares, GRUB dual MBR+UEFI y configuración de arranque) directamente en el pendrive USB o en un archivo `.img`.

## Requisitos previos

1. Ordenador con **Windows 10 u 11** (64 bits) y permisos de administrador (no requiere WSL).
2. Espacio temporal en disco: ~2 GB libres para **TapeOS Free**; ~16-25 GB libres para **TapeOS Integrada** o **TapeOS Dedicada**.
3. Un **pendrive USB** de al menos 8 GB (`free`) o 16 GB (`igpu` / `dgpu`).
4. **Secure Boot desactivado** en la BIOS/UEFI del equipo donde vaya a arrancar TapeOS.
5. Para instalaciones junto a Windows: suspender **BitLocker** y desactivar **Inicio rápido (Fast Startup)**.

## Cómo elige el instalador la imagen adecuada

Al abrir el instalador (o al indicar manualmente las características de otro PC destino), el analizador cruza el hardware detectado contra [`framework/profiles/catalog.json`](../framework/profiles/catalog.json):

1. **Equipo sin AVX2, con BIOS MBR Legacy o sin servicios de Google deseados** -> selecciona **TapeOS Free (`free`)** con **Bliss OS 16 / Zenith FOSS (Android 13/14 AOSP)** (o reserva Android-x86 si la CPU carece de `SSE4.2`), habilita el sector de arranque dual MBR (`mbr_boot.bin` + `core_gap.bin`) + EFI y activa los perfiles necesarios.
2. **Portátil, 2-en-1 o mini-PC moderno con gráfica integrada Intel o AMD** -> selecciona **TapeOS Integrada (`igpu`)**, elige automáticamente el recovery oficial óptimo según el fabricante (**`moonstone`**, **Lenovo `ruby`**, **ASUS `lapis`**, **Dell `mica`** o **HP `quartz`**, pudiendo cambiarlo manualmente) y activa los perfiles exactos de iGPU (`i915` / `xe` / `amdgpu`), audio SOF/SoundWire, touchpad I2C y Wi-Fi.
3. **PC de sobremesa, estación de trabajo o portátil gaming con gráfica dedicada NVIDIA, AMD Radeon RX o Intel Arc** -> selecciona **TapeOS Dedicada (`dgpu`)** junto con el recovery **`moonstone` (build R6)** por defecto (el mismo que ya tienes extraído localmente y verificado en tu equipo, o cualquier otro recovery elegible), activa los perfiles de GPU dedicada (`nouveau` + Vulkan **NVK**, `amdgpu` + Vulkan **RADV** o `xe` Arc), red de alta velocidad, periféricos gaming y modo de escritorio sin batería (`platform-desktop-pc`).

Todos los perfiles detectados quedan grabados automáticamente tanto en la línea `options=...` de `grub.cfg` como en la variable `PROFILES="..."` de `tapeos.cfg`.

## Métodos de ejecución previstos

### Método 1: Ejecutable autocontenido (`TapeOS-Installer-<version>.exe`)
1. Descarga `TapeOS-Installer-<version>.exe` desde GitHub Releases (incluye manifiesto UAC de elevación automática, motor nativo de extracción `.zip`/`.xz`/`.iso`, módulos y recursos embebidos; si los paquetes compilados del Framework no están en caché local, los obtiene automáticamente de Releases).
2. Ejecútalo; en el Paso 1 revisa el resumen de hardware detectado y en el Paso 2 elige el paquete del Framework (`Free`, `Integrada` o `Dedicada`) y el servidor oficial de descarga (**Automático**, **Google (`dl.google.com`)**, **cros.tech**, **FydeOS / openFyde** o **Android-x86 / Bliss OS**).
3. En el Paso 3 elige el pendrive USB de destino o marca **Generar archivo .img completo en disco** (también puedes indicar un `.zip`/`.xz`/`.iso` ya descargado o una `.img` previa).
4. Pulsa **Descargar, Construir y Grabar** y confirma el dispositivo destino.

### Método 2: Interfaz gráfica o consola PowerShell 5.1
```powershell
cd installer\windows
.\Run-Installer.cmd     # Eleva permisos automaticamente y abre la GUI
.\TapeOS-Installer.ps1  # Interfaz grafica (Windows Forms, consola elevada)
.\TapeOS-CLI.ps1        # Asistente interactivo por consola
```

## Opciones del menú de arranque GRUB

- **TapeOS / TapeOS Free**: arranque normal con aceleración por hardware y los perfiles `options=` detectados.
- **TapeOS (Alta resolucion 4K sin limite de reloj)** *(exclusivo de `dgpu`)*: desactiva el límite automático 1080p@60Hz (`nouveau.tapeos_cap_1080p=0`) en tarjetas NVIDIA Maxwell/Pascal conectadas a pantallas 4K.
- **Modo seguro / sin aceleracion grafica**: añade `nomodeset` y el perfil `gpu-vesa-safe` para diagnosticar pantallas o GPUs problemáticas usando el framebuffer UEFI/VESA.
- **Diagnostico detallado**: muestra todos los mensajes del kernel (`loglevel=7`) durante `stage0` y la carga de perfiles.
- **Instalar TapeOS en disco interno**: arranca `stage0` en `mode=install` (con el árbol de módulos y detección de hardware ya cargados) y ejecuta `install.sh` para instalar en NVMe, eMMC o SATA (disco completo GPT/MBR o dual-boot junto a Windows respetando la ESP existente).

## Solución de problemas

- **Pantalla sin señal o artefactos gráficos**: inicia con la opción *Modo seguro / sin aceleracion grafica* del menú GRUB y revisa `tapeos/logs/boot-N/stage0-dmesg.txt` y `hwdetect.txt`.
- **Equipo antiguo (p. ej. Sony Vaio con MBR) no muestra opciones UEFI**: asegúrate de haber grabado una imagen con soporte MBR: las tres ediciones lo incluyen; si ademas la CPU no tiene AVX2, usa **TapeOS Free (`free`)**.
- **Sin sonido en PC de sobremesa con gráfica dedicada**: verifica que estás usando la variante **Dedicada (`dgpu`)** con `DESKTOP_LID_OPEN=1` (activo por defecto en `tapeos.cfg`) y conecta los altavoces o auriculares a la salida de la placa base o USB.
