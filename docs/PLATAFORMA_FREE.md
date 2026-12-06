# Plataforma TapeOS Free — Compilacion AOSP + Android-Generic

> Estado: **planificacion** (Fase 2, pendiente de inicio). Documento creado el 06-12-2026 como parte del Bloque 0 de documentacion de la linea v2.5.

## 1. Objetivo

Sustituir el Late-Binding de **TapeOS Free** (Bliss OS 16 / Zenith FOSS) por un **platform build** propio: compilar `system`, `vendor` y `product` desde **AOSP + Android-Generic** (o base equivalente validada) y publicar payloads 100 % FOSS en las releases. `TapeOS Full` no cambia: sigue montandose sobre GoogleBook OS descargado en destino.

## 2. Decisiones de diseño

- **Estrategia A (aprobada)**: un unico `system.efs` compilado con `TARGET_CPU_VARIANT := x86_64` (sin AVX2 estatico) y `vendor`/`product` por edicion. Mesa, FFmpeg y dav1d ya hacen despacho dinamico por CPUID; la ganancia de compilar `haswell` en todo el userspace es marginal.
- **Initrd unico**: el mismo `stage0_init.sh` y `hook.sh` de ambas ediciones, guiado por `tapeos.edition=` en el cmdline y deteccion en vivo (`/sys/class/drm/card*/device/driver`).
- **Kernel desacoplado**: `base.config` + `free.fragment`/`full.fragment` + `merge_config.sh`, fuera del grafo de Soong.
- **Firmware desacoplado**: volumen `firmware_free.efs` montado en `/postinstall/tapeos/firmware`; actualizar blobs no recompila Android.
- **Ensamblador unico**: `mk_tapeos_img.sh --edition=free --source=aosp --boot=hybrid-mbr-uefi`.

## 3. Equipo del mantenedor (medido 06-12-2026)

| Componente | Valor |
|---|---|
| CPU | Intel Core i5-11600K, 6 nucleos / 12 hilos, AVX2 |
| RAM | 34,15 GB fisicos (31,7 GiB visibles) |
| Discos | 4 SSD: Kingston NV2 1 TB, Samsung 970 PRO 512 GB, Samsung 860 EVO 500 GB, Samsung 990 PRO 1 TB |
| Espacio libre | C: 263,8 GB; D: 218,6 GB; G: 64,6 GB; H: 250,6 GB; R: 135,4 GB |
| WSL | WSL 3.0.5.0, kernel 6.18.58.1, Ubuntu ya instalada |

## 4. Presupuesto de espacio (decision: VHDX en C:, ajustado)

| Elemento | Asignacion |
|---|---|
| VHDX raiz (checkout + `out-free`) | 200-220 GB, tope duro |
| Checkout `repo` (clon parcial, un target) | 70-100 GB |
| `out-free/` | 80-120 GB |
| ccache | 0 GB al inicio (maximo 20 GB en D: si se activa) |
| Swap | 48-64 GB en D: |
| Margen para Windows | 30-40 GB (nunca bajar de 25 GB libres en C:) |

Reglas obligatorias:

- Workspace en ext4 dentro del VHDX; nunca en `/mnt/c` ni `/mnt/g`.
- `repo` con `--partial-clone --clone-filter=blob:limit=10M`, sin tags, un solo target.
- Solo `m systemimage vendorimage productimage`; nunca `m` completo.
- Borrar `out/` tras empaquetar los `.efs`.
- Si el sync supera 120 GB o el build necesita mas de 220 GB: mover `out/` a un VHDX secundario en H: o liberar el 990 PRO.

## 5. Configuracion WSL2

`%USERPROFILE%\.wslconfig`:

```ini
[wsl2]
memory=24GB
processors=10
swap=64GB
swapFile=D:\WSL\swap.vhdx
```

- Distro dedicada `TapeOS-AOSP` con Ubuntu 26.04 LTS (la imagen WSL oficial de 24.04 ya no se publica; 22.04/24.04 son los entornos oficiales de AOSP 15/16 y se podran importar si vuelve a haber rootfs publicados), VHDX en `C:\WSL\TapeOS-AOSP`.
- No reutilizar la distro `Ubuntu` existente. Exportar con `wsl --export` antes de cambios grandes.
- Windows Insider build 29712 + WSL 3.0.5: congelar actualizaciones durante el spike.

## 6. Procedimiento (Fases 2a-2c)

```sh
# 2a. Preparar distro dedicada y dependencias
wsl --install -d Ubuntu-26.04 --name TapeOS-AOSP
wsl --manage TapeOS-AOSP --move C:\WSL\TapeOS-AOSP
wsl -d TapeOS-AOSP -- bash tools/setup_wsl_aosp.sh   # ejecutar dentro del workspace clonado
wsl -d TapeOS-AOSP -- bash tools/check_aosp_prereqs.sh

# 2b. Sync y primera compilacion
mkdir -p ~/aosp && cd ~/aosp
repo init --partial-clone --clone-filter=blob:limit=10M <MANIFEST_AOSP_AG>   # a validar en la Fase 2
repo sync -c --no-tags --optimized-fetch --prune
source build/envsetup.sh && lunch tapeos_free
m systemimage vendorimage productimage -j8

# 2c. Empaquetar y probar en QEMU
sh framework/assemble/make_tapeos_image.sh --edition free --source aosp
```

Hito de la fase: `system.efs` + `vendor.efs` + `product.efs` arrancando en QEMU/KVM con el stage0 actual, y despues en hardware Intel/AMD; NVIDIA (`nouveau`/NVK) en la iteracion siguiente.

## 7. Scripts y herramientas

| Script | Proposito |
|---|---|
| `tools/check_aosp_prereqs.sh` | Valida CPU, RAM, disco, WSL y dependencias (solo lectura) |
| `tools/setup_wsl_aosp.sh` | Instala dependencias AOSP en Ubuntu 24.04 (idempotente) |
| `.wslconfig.example` | Plantilla de configuracion de recursos de WSL2 |

## 8. Riesgos y criterios de aborto

- Sync superior a 120 GB o build superior a 220 GB: mover `out/` o liberar el 990 PRO.
- Android-Generic sin soporte de AOSP 15: evaluar base Bliss OS con device tree propio.
- WSL 3.0.5 inestable: fijar WSL estable.
- Sin arranque en QEMU tras dos iteraciones: `free` sigue con Bliss OS y no se publica `v2.6.0-alpha`.
- Payloads superiores a 2 GiB por asset en GitHub Releases: split multivolumen o SourceForge.

## 9. Estado

- [x] Fase 2a: distro dedicada y dependencias.
- [ ] Fase 2b: sync parcial y primera compilacion.
- [ ] Fase 2c: arranque en QEMU/KVM.
- [ ] Fase 3: paridad en hardware Intel/AMD y NVIDIA.