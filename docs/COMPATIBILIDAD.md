# Compatibilidad de Hardware — TapeOS v2

> Estado: documento vivo. Tras el cambio de base **aún no hay equipos verificados** con
> Android-x86 ni con Aluminium OS. Esta matriz indica el soporte previsto por la base y por el
> framework; la columna "verificado" se rellena con pruebas reales.

## Soporte por base

| Área | TapeOS Free (Android-x86, kernel 4.19) | TapeOS Estándar (Aluminium OS, kernel Android 17) |
|---|---|---|
| CPU | x86_64 Intel/AMD | x86_64 con AVX2; GFNI/SHA-NI/AVX-VNNI/VAES emulados por el framework |
| Firmware | UEFI x64 y BIOS legacy | UEFI x64 |
| Gráfica Intel | i915 (KMS) | i915 / xe |
| Gráfica AMD | amdgpu / radeon | Experimental (en estudio) |
| Gráfica NVIDIA | nouveau (sin aceleración completa) | Sin soporte |
| Wi-Fi | iwlwifi, ath*, rtl*, brcmfmac, mt76 | Por módulos del framework + firmware |
| Bluetooth | btusb | Por módulos del framework |
| Audio | ALSA | ALSA + config por tarjeta |
| Táctil / touchpad | i2c-hid, hid-multitouch | Por módulos del framework |

## Registro de pruebas

| Equipo | CPU | GPU | Edición | Resultado | Notas |
|---|---|---|---|---|---|
| (sin datos) | | | | | Reporta tu equipo (ver abajo) |

## Cómo reportar un equipo

En un issue de GitHub indica:

1. Marca y modelo exactos, CPU y GPU.
2. Edición probada (Free / Estándar) y versión.
3. Modo de firmware (UEFI x64 / BIOS legacy) y configuraciones de BIOS relevantes.
4. Qué funciona y qué falla (pantalla, WiFi, Bluetooth, audio, táctil, suspensión...).
5. El archivo `logs/boot-N/hwdetect.txt` generado por el framework.

## Requisitos mínimos

| | Free | Estándar |
|---|---|---|
| RAM | 2 GB (4 GB recomendado) | 4 GB (8 GB recomendado) |
| Disco | 8 GB USB / 16 GB disco | 16 GB USB / 32 GB disco |
| CPU | x86_64 | x86_64 + AVX2 |
| Firmware | UEFI x64 / BIOS legacy | UEFI x64 |
