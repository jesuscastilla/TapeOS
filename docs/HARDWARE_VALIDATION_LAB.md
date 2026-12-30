# TapeOS Hardware Validation Lab (HVL)

> Estado: HVL-1 implementado en `tests/hardware/`. No implica que las pruebas QEMU/bare-metal estén implementadas ni que un dispositivo esté certificado.

## 1. Objetivo

HVL valida tres niveles distintos: (1) detección del hardware, (2) inicialización del driver/kernel/firmware, y (3) funcionalidad real. Detectar una GPU o cargar un módulo no demuestra aceleración gráfica. HVL consume `framework/base/profiles/catalog.json` como fuente de verdad; no duplica la política de perfiles.

## 2. Principios

- No destructivo por defecto: no flashear firmware, modificar particiones ni alterar BIOS/UEFI.
- Separar host, guest, QEMU y bare-metal en cada informe.
- QEMU y hardware físico producen el mismo esquema de resultados.
- No declarar compatibilidad sin evidencia funcional del modelo exacto.
- No recopilar seriales, UUID ni MAC completas; anonimizar por defecto.
- Los agentes físicos ejecutan suites allowlisted, nunca comandos arbitrarios aportados por PRs.
- Distinguir `PASS`, `FAIL`, `WARN`, `SKIP`, `UNSUPPORTED` y `ERROR`.

## 3. Arquitectura

```text
GitHub Actions: lint + unit + schema + QEMU
       |
       +--> QEMU worker (BIOS / UEFI)
       |
       +--> HVL controller --> bare-metal agent (allowlist)
                                  |
                             test runner
                                  |
                      inventory + probes + logs
                                  |
                         JSON report + artifacts
                                  |
                        compatibility index
```

El runner de PRs debe estar aislado del laboratorio físico. No exponer tokens ni secretos al proceso de prueba. Limitar tiempo, CPU, memoria y tamaño de artefactos.

## 4. Estructura objetivo

Propuesta orientativa; inspeccionar y reutilizar las convenciones existentes antes de crear archivos:

```text
tests/hardware/
  README.md
  runner.py
  inventory.py
  report.py
  schemas/hardware-report.schema.json
  probes/{cpu,pci,usb,gpu,wifi,bluetooth,audio,storage,platform}.py
  suites/{inventory,boot,graphics,networking,audio,storage,power}.yaml
  fixtures/{pci,usb,dmi}/
  qemu/{README.md,run-uefi.sh,run-bios.sh}
  lab/{agent,controller}/
```

No crear scaffolding masivo ni archivos vacíos: implementar incrementos verticales ejecutables.

## 5. Informe normalizado

Campos mínimos: schema_version, versión TapeOS, commit, edición, entorno (QEMU/bare-metal), firmware, kernel, timestamp UTC, inventario sanitizado, resultados, duración, evidencia y resumen.

Estados:
- `PASS`: comprobación aplicable superada.
- `FAIL`: prueba aplicable ejecutada y fallida.
- `WARN`: funciona con limitaciones documentadas.
- `SKIP`: no ejecutada por condición explícita.
- `UNSUPPORTED`: capacidad no soportada por la plataforma.
- `ERROR`: runner/prueba no pudo producir resultado válido.

No ocultar errores de configuración como `UNSUPPORTED`, ni convertir fallos en `SKIP`. Validar el informe con JSON Schema y comprobar que los contadores coinciden.

Ejemplo orientativo:

```json
{
  "schema_version": 1,
  "project": "TapeOS",
  "tapeos_version": "2.5.0-alpha.2",
  "git_commit": "0123456789abcdef0123456789abcdef01234567",
  "edition": "free",
  "suite": "inventory",
  "timestamp_utc": "2026-12-30T12:00:00Z",
  "duration_ms": 25,
  "environment": {"kind": "qemu", "role": "guest", "firmware": "uefi", "kernel": "6.18.21-tapeos-free"},
  "device": {
    "cpu": {"vendor": "GenuineIntel", "model": "CPU_MODEL", "family": "6", "model_number": "170", "stepping": "1", "microcode": "0x12345678", "flags": ["sse4_2"], "logical_cpus": 8},
    "pci_devices": [{"id": "0000:00:02.0", "vendor_id": "8086", "device_id": "1234", "class": "030000", "driver": "i915", "manufacturer": null, "product": null, "interfaces": []}],
    "usb_devices": [{"id": "1-1", "vendor_id": "1234", "device_id": "5678", "class": "00", "driver": null, "manufacturer": "Vendor", "product": "Device", "interfaces": [{"id": "1-1:1.0", "class": "03", "driver": "usbhid"}]}],
    "dmi": {"sys_vendor": "QEMU", "product_name": "Standard PC (Q35)", "board_name": "Q35", "bios_vendor": "SeaBIOS", "bios_version": "1.0", "bios_date": "01/01/2026", "chassis_type": "3"},
    "serials_redacted": true,
    "mac_addresses_redacted": true
  },
  "tests": [
    {"id": "inventory.cpu", "status": "PASS", "duration_ms": 3, "message": "CPU data collected", "evidence": ["proc/cpuinfo"]},
    {"id": "inventory.pci", "status": "PASS", "duration_ms": 5, "message": "Collected 1 device(s)", "evidence": ["sys/bus/pci/devices"]},
    {"id": "inventory.usb", "status": "PASS", "duration_ms": 4, "message": "Collected 1 device(s)", "evidence": ["sys/bus/usb/devices"]},
    {"id": "inventory.dmi", "status": "PASS", "duration_ms": 2, "message": "Available DMI fields collected", "evidence": ["sys/class/dmi/id"]}
  ],
  "summary": {"pass": 4, "fail": 0, "warn": 0, "skip": 0, "unsupported": 0, "error": 0}
}
```

## 6. Inventario

Recopilar cuando esté disponible: CPU vendor/family/model/stepping/flags/microcode; PCI y USB IDs/clase/driver; DMI fabricante/modelo/BIOS sin serial/UUID; kernel, cmdline y módulos; DRM cards/driver/conectores/modos; almacenamiento/protocolo; red/firmware/capacidades sin MAC; ALSA; edición, commit, suite y tipo de entorno. Los campos opcionales pueden ser desconocidos.

## 7. Suites

### Inventario y perfiles
- CPU flags, microcode, PCI/USB/DMI y drivers enlazados desde sysfs.
- Probar parsers con fixtures anonimizados.
- Comparar autodetección con `catalog.json`, sin duplicar reglas.
- Casos de hardware desconocido y sysfs incompleto.

### Boot
- QEMU BIOS y UEFI por separado.
- Verificar llegada al estado Android esperado, ADB, reinicio y apagado.
- Capturar consola serie, kernel log y logs guest.
- Timeout = FAIL/ERROR con evidencia, nunca PASS.

### GPU
Registrar niveles independientes:
- G0 PCI detectado.
- G1 driver enlazado.
- G2 DRM/KMS inicializado.
- G3 conectores y modos enumerados.
- G4 renderizado acelerado comprobado.
- G5 Vulkan enumerado y test de ejecución superado.
- G6 sesión Android estable bajo prueba gráfica.

Registrar renderer real, Mesa, ICD/HAL, extensiones y resultados. Diferenciar software rendering de hardware rendering. No inferir aceleración por la presencia de `/dev/dri`. Un ICD Linux de escritorio no demuestra compatibilidad con Vulkan HAL Android.

### Wi-Fi / Bluetooth / audio / almacenamiento / energía
- Wi-Fi: firmware, scan, asociación a red de laboratorio, pérdida y throughput; usar solo redes autorizadas.
- Bluetooth: adaptador, firmware, scan y emparejamiento con dispositivo de prueba.
- Audio: enumeración y reproducción/captura con loopback/fixture.
- Almacenamiento: inventario y lectura/escritura en archivo temporal o dispositivo dedicado; nunca benchmark destructivo sobre discos de usuario.
- Energía: suspensión/reanudación solo en hardware de laboratorio, con watchdog y autorización explícita.

## 8. Matriz inicial

MVP:
1. QEMU x86-64 UEFI.
2. QEMU x86-64 BIOS/Legacy.
3. Intel iGPU disponible.
4. AMD iGPU o Radeon disponible.
5. NVIDIA de una generación disponible.
6. Equipo con Wi-Fi/Bluetooth integrado.
7. NVMe y SATA de laboratorio.

Certificar modelo y revisión exactos, no familias completas. La GTX 970 del mantenedor puede ser objetivo si está disponible; no asumir que representa todas las Maxwell ni que NVK funciona en esa combinación. Registrar Nouveau, NVK y Vulkan separadamente.

## 9. CI y seguridad

- PR: lint, unit tests, fixtures, JSON Schema y QEMU con artefactos confiables.
- main: QEMU ampliado y builds según capacidad.
- Bare-metal: manual, programado o bajo demanda por maintainer; nunca código arbitrario de fork/PR como root.
- Agente físico: aceptar solo nombres de suites/argumentos validados.
- Tokens mínimos, rotación, límites de recursos, logs sin secretos.
- Validar y hashear imágenes antes de arrancarlas.
- Redactar identificadores personales y de hardware.

## 10. Fases y aceptación

### HVL-1 — Runner, schema e inventario
Implementado: CLI Python con suite `inventory` allowlisted, JSON Schema Draft 2020-12, inventario CPU/PCI/USB/DMI, fixtures anonimizadas y pruebas unitarias. Comando de pruebas: `python3 -m unittest discover -s tests/hardware -p 'test_*.py' -v`. CI en PRs y `main` (`.github/workflows/ci.yml`). Distingue `ERROR` (fuente ausente/ilegible), `WARN` (0 dispositivos, ruta ausente bajo `/sys` montado, nodos descartados), `UNSUPPORTED` (CPU no x86_64) y `PASS` (datos recolectados). Solo valida inventario; no prueba binding de drivers ni funcionalidad de dispositivos.

### HVL-2 — Perfiles y drivers
Consumir catalog.json, comprobar selección/fases/módulos y hardware desconocido. Aceptación: cobertura representativa sin falsos PASS.

### HVL-3 — QEMU BIOS/UEFI
Boot smoke tests con timeout y logs. Aceptación: ambos caminos reportan resultados verificables en CI.

### HVL-4 — GPU
DRM, renderer, Vulkan y niveles G0-G6. Aceptación: evidencia de ejecución y distinción HW/SW.

### HVL-5 — Bare-metal agent
Suites allowlisted, watchdog, limpieza y redacción. Aceptación: ejecutar suite inocua sin acceso arbitrario al host.

### HVL-6 — Cobertura ampliada
Wi-Fi, Bluetooth, audio, almacenamiento, energía e índice de compatibilidad generado desde informes. Cada afirmación debe enlazar a modelo, versión y evidencia.

## 11. Reglas para agentes

Leer `AGENTS.md`, `docs/ARQUITECTURA.md`, `docs/COMPATIBILIDAD.md`, catálogo y scripts relacionados. Inspeccionar rutas y reutilizar utilidades antes de crear otras. Proponer plan/archivos/tests antes de editar. Trabajar en rama propia. Implementar una fase vertical, no scaffolding masivo. No añadir dependencias sin justificar. No tocar perfiles/kernel/firmware/instalador como efecto colateral. Al terminar, indicar comandos y resultados reales, limitaciones y riesgos. No afirmar pruebas físicas si solo se simuló.
