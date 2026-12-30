# Guía de Instalación en Windows — TapeOS

> El instalador de Windows (`v2.5.0-alpha.2`, GUI/CLI/EXE en PowerShell 5.1, sin WSL ni Docker para el usuario final) descarga automáticamente la imagen base limpia desde **Google (`dl.google.com`)**, **cros.tech**, **FydeOS / openFyde** o **Android-x86 / Bliss OS**, extrae en flujo el sistema (`super.img`, `rootfs.img` o `system.efs`/`.sfs`) y construye encima el Framework completo de TapeOS (`6.18.21-tapeos-free` o `6.18.21-tapeos-full`, 67 perfiles modulares, GRUB dual MBR+UEFI y configuración de arranque) directamente en el pendrive USB o en un archivo `.img`. En la linea v2.5 el instalador pasa a ser **agnostico del proveedor**: consume el contrato comun de artefactos (payload + kernel + firmware + runtime + arranque), por lo que aceptara payloads compilados de **AOSP + Android-Generic** para `free` igual que los recoveries de Google para `full`.

## Requisitos previos

1. Ordenador con **Windows 10 u 11** (64 bits) y permisos de administrador (no requiere WSL).
2. Espacio temporal en disco: ~2 GB libres para **TapeOS Free**; ~16-25 GB libres para **TapeOS Completa**.
3. Un **pendrive USB** de al menos 8 GB (`free`) o 16 GB (`full`).
4. **Secure Boot desactivado** en la BIOS/UEFI del equipo donde vaya a arrancar TapeOS.
5. Para instalaciones junto a Windows: suspender **BitLocker** y desactivar **Inicio rápido (Fast Startup)**.

## Cómo elige el instalador la edición adecuada

Al abrir el asistente, el analizador cruza el hardware detectado contra [`framework/base/profiles/catalog.json`](../framework/base/profiles/catalog.json):

1. **TapeOS Free (`free`, sin servicios de Google)**: se selecciona automáticamente si la CPU carece de `AVX2` o cuando el usuario prefiere un sistema 100 % libre de servicios de Google. Descarga **Bliss OS 16 / Zenith FOSS (Android 13/14 AOSP)** (o reserva Android-x86 si la CPU carece de `SSE4.2`), habilita arranque dual MBR + UEFI y configura tanto gráficas integradas como dedicadas (`nouveau` / `amdgpu`).
2. **TapeOS Completa (`full`, con servicios de Google y Play Store)**: recomendada por defecto en todo equipo con `AVX2`. Unifica en un solo paquete tanto portátiles y mini-PCs con gráficas integradas Intel/AMD como ordenadores de sobremesa y portátiles gaming con gráfica dedicada NVIDIA (`nouveau` + **Mesa NVK**), AMD Radeon RX (`amdgpu` + **Mesa RADV**) o Intel Arc (`xe`), seleccionando el recovery oficial óptimo (**`moonstone` R6** por defecto en sobremesa y dGPU, o **Lenovo `ruby`**, **ASUS `lapis`**, **Dell `mica`** y **HP `quartz`**).

Todos los perfiles detectados (y el bloqueo de adaptadores Wi-Fi secundarios cuando coexisten dos tarjetas inalámbricas) quedan grabados automáticamente tanto en la línea `options=...` de `grub.cfg` como en `PROFILES="..."` de `tapeos.cfg`.

## Métodos de ejecución

### Método 1: Ejecutable autocontenido (`TapeOS-Installer-<version>.exe`)
1. Descarga `TapeOS-Installer-<version>.exe` desde GitHub Releases (incluye manifiesto UAC de elevación automática, motor nativo de extracción `.zip`/`.xz`/`.iso`, módulos y recursos embebidos; si los paquetes compilados del Framework no están en caché local, los obtiene automáticamente de Releases verificando SHA-256).
2. **Paso 1 (Equipo y Edición)**: revisa las tarjetas de hardware detectado y elige **TapeOS Completa (con servicios de Google)** o **TapeOS Free (sin servicios de Google)**.
3. **Paso 2 (Destino y Origen)**: selecciona el pendrive USB o la generación de archivo `.img` en disco, junto con la descarga automática recomendada (o un archivo `.zip`/`.xz`/`.iso`/`.img` local).
4. **Paso 3 (Resumen y Ejecución)**: revisa el resumen y pulsa iniciar; el indicador de 4 etapas mostrará el progreso de descarga, extracción, ensamblado y grabación.

### Método 2: Interfaz gráfica o consola PowerShell 5.1
```powershell
cd installer\windows
.\Run-Installer.cmd     # Eleva permisos automaticamente y abre la GUI
.\TapeOS-Installer.ps1  # Interfaz grafica (Windows Forms, consola elevada)
.\TapeOS-CLI.ps1        # Asistente interactivo por consola
```

## Opciones del menú de arranque GRUB

- **`TapeOS` / `TapeOS Free`**: arranque silencioso con pantalla gráfica (`tapeos_splash`), aceleración por hardware, resolución nativa (incluido 4K) y los perfiles `options=` detectados.
- **`Safe Mode - No Hardware Acceleration`**: añade `nomodeset` (`HWACCEL=0` en `free`) y el perfil `gpu-vesa-safe` con salida detallada (`-v loglevel=7`) para diagnosticar pantallas o GPUs problemáticas usando el framebuffer UEFI/VESA.
- **`Verbose Diagnostics`**: arranque normal con aceleración por hardware mostrando en pantalla todos los mensajes del kernel y de `stage0` (`-v loglevel=7`).
- **`Install TapeOS to Internal Disk`**: arranca `stage0` en `mode=install` y ejecuta `install.sh` para instalar en NVMe, eMMC o SATA (disco completo GPT/MBR o dual-boot junto a Windows respetando la ESP existente).
- **`Power Off`**: apaga el equipo limpiamente desde GRUB.

## Solución de problemas

- **Pantalla sin señal o artefactos gráficos**: inicia con la opción *Safe Mode - No Hardware Acceleration* o *Verbose Diagnostics* (`-v`) del menú GRUB y revisa `tapeos/logs/boot-N/stage0-dmesg.txt` y `hwdetect.txt`.
- **Equipo antiguo (p. ej. Sony Vaio con MBR) o CPU sin AVX2**: utiliza **TapeOS Free (`free`)**, que incluye arranque MBR Legacy y no requiere instrucciones `AVX2`.
- **Sin sonido en PC de sobremesa con gráfica dedicada**: conecta los altavoces o auriculares a la salida de la placa base o USB; `DESKTOP_LID_OPEN=1` y `audio/gen_config.sh` priorizan automáticamente el códec analógico frente a los nodos HDMI de la tarjeta gráfica.

## Entorno de desarrollo de la plataforma Free

La compilación AOSP de **TapeOS Free** se realiza en WSL2 en el equipo del mantenedor (no es necesaria para instalar TapeOS). Requisitos, presupuesto de espacio y procedimiento: [`docs/PLATAFORMA_FREE.md`](PLATAFORMA_FREE.md).
