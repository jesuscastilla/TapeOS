# Guía de Instalación en Windows — TapeOS v2

> El instalador de la v2 está en reconstrucción. Esta guía describe el flujo objetivo
> (misma experiencia que la v1) y los requisitos que se aplicarán a las nuevas bases.

## Requisitos previos

1. Equipo con **Windows 10 u 11** (64 bits) y privilegios de administrador.
2. Espacio en disco: la base Free ocupa ~1-2 GB de descarga; la estándar ~8 GB. Mínimo 16 GB
   libres para la descarga, 32 GB recomendados.
3. Un **pendrive USB** de al menos 8 GB (Free) o 16 GB (Estándar).
4. **Secure Boot desactivado** en la BIOS/UEFI.
5. Si vas a instalar junto a Windows: suspende **BitLocker** y desactiva **Fast Startup**.

## Método 1: Ejecutable (EXE)

1. Descarga `TapeOS-Installer-<versión>.exe` de la sección Releases.
2. Ejecútalo (solicitará elevación UAC). Si SmartScreen avisa, instala el certificado de TapeOS
   (`tapeos-signing.cer`, incluido en la release) como editor de confianza.

## Método 2: Interfaz gráfica (GUI)

1. Abre `installer\windows\Run-Installer.cmd` (o ejecuta `TapeOS-Installer.ps1` con PowerShell).
2. El asistente detecta el hardware (CPU, GPU, firmware, TPM, BitLocker, WiFi/audio/táctil).
3. Elige la **edición**:
   - **TapeOS Free** (Android-x86, sin Google).
   - **TapeOS** (Aluminium OS / GoogleBook OS, con Google Play).
4. Elige el **modo**:
   - **Live-USB**: grabar directamente en el pendrive.
   - **Instalador**: crear el archivo `.img` sin grabar.
5. Pulsa "Descargar, Parchear y Crear (1-Clic)". El instalador descarga la base oficial, inyecta el
   Framework TapeOS y graba el medio.
6. Reinicia el PC y arranca desde el pendrive (F12 / F11 / Esc según la placa).

## Método 3: Consola (CLI)

```powershell
cd installer\windows
.\TapeOS-CLI.ps1
```

Sigue el asistente paso a paso (diagnóstico, edición, modo, confirmación).

## Arranque desde el pendrive

- UEFI: elige el pendrive en el menú de arranque (F12/F11/Esc) con Secure Boot desactivado.
- BIOS legacy (solo Free): elige el pendrive como primer dispositivo.
- La base estándar solo arranca en UEFI x64.

## Solución de problemas

- **Pantalla negra tras el GRUB**: GPU sin aceleración; usa la entrada "modo seguro (sin gráficos)"
  del menú y revisa `logs/boot-N/hwdetect.txt`.
- **No aparece el pendrive en el menú de arranque**: verifica que está en modo UEFI (estándar) o
  legacy (Free) y que el puerto USB permite arranque.
- **Secure Boot rechaza el arranque**: desactívalo; el soporte de claves firmadas es futuro.
- **La base estándar se reinicia en CPUs antiguos**: requiere AVX2 (Intel 4ª generación o posterior).
