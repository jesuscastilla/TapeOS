# TapeOS Hardware Validation Lab (HVL)

> Estado: especificación de implementación. No implica que las pruebas descritas estén ya implementadas ni que un dispositivo esté certificado.

## 1. Objetivo y alcance

HVL es el subsistema reproducible de inventario, pruebas y evidencia de compatibilidad de TapeOS. Debe validar tres niveles distintos:

1. **Detección:** el hardware aparece en PCI/USB/DMI/sysfs y coincide con el catálogo.
2. **Integración del sistema:** el kernel, firmware, módulos y servicios inicializan el dispositivo.
3. **Funcionalidad:** la capacidad real funciona (por ejemplo, renderizado acelerado, conectividad, audio o suspensión).

Una coincidencia de IDs o un módulo cargado nunca equivale por sí sola a compatibilidad funcional.

HVL no debe duplicar la política de perfiles. Consume `framework/base/profiles/catalog.json` como fuente de verdad y prueba la detección/selección existente.

## 2. Principios de diseño

- **Fail-safe:** las pruebas no deben alterar firmware, particiones de usuario ni datos persistentes.
- **No destructivo por defecto:** nada de flashear, borrar discos, cambiar BIOS/UEFI, actualizar firmware o suspender el host sin consentimiento y procedimiento explícitos.
- **Separación host/guest:** distinguir pruebas ejecutadas en el host, dentro de TapeOS y en QEMU.
- **Evidencia trazable:** cada resultado incluye versión, commit, entorno, dispositivo, suite, fecha UTC, duración y logs.
- **No inferir compatibilidad:** `PASS` exige evidencia funcional; `SKIP`/`UNSUPPORTED` no cuentan como éxito.
- **Mismo contrato:** QEMU y bare-metal producen el mismo esquema de informe.
- **Seguridad:** los agentes remotos ejecutan suites allowlisted, no comandos arbitrarios recibidos de PRs.
- **Privacidad:** no subir números de serie, MAC completas, UUID de disco ni identificadores personales. Redactar por defecto.

## 3. Arquitectura lógica

```text
GitHub Actions
  ├─ lint / unit tests / schema validation
  ├─ QEMU smoke tests (BIOS y UEFI)
  └─ dispatch autenticado y limitado
          |
          v
HVL controller / queue
          |
          +-- QEMU worker
          |
          +-- bare-metal agent (allowlisted suites only)
                    |
                    v
             HVL test runner
                    |
          inventory + probes + logs
                    |
                    v
          JSON report + artifacts
                    |
          compatibility index
```

El controlador y el agente físico deben estar aislados del runner que ejecuta código de pull requests. No exponer tokens de GitHub ni credenciales del laboratorio al proceso de prueba.

## 4. Estructura objetivo

Esta estructura es una propuesta; antes de crearla, el agente debe comprobar qué utilidades y convenciones ya existen y reutilizarlas:

```text
tests/hardware/
  README.md
  runner.py
  inventory.py
  report.py
  schemas/hardware-report.schema.json
  probes/
    cpu.py
    pci.py
    usb.py
    gpu.py
    wifi.py
    bluetooth.py
    audio.py
    storage.py
    platform.py
  suites/
    inventory.yaml
    boot.yaml
    graphics.yaml
    networking.yaml
    audio.yaml
    storage.yaml
    power.yaml
  fixtures/
    pci/
    usb/
    dmi/
  qemu/
    README.md
    run-uefi.sh
    run-bios.sh
  lab/
    agent/
    controller/
```

No crear todos los archivos vacíos de una vez. Implementar por incrementos verticales y añadir solo componentes ejecutables.

## 5. Contrato de resultados

Estados permitidos:

- `PASS`: la comprobación funcional definida se ha superado.
- `FAIL`: se ejecutó una prueba aplicable y falló.
- `WARN`: funciona con limitaciones documentadas.
- `SKIP`: no se ejecutó por una condición explícita.
- `UNSUPPORTED`: la plataforma no ofrece esa capacidad o no está soportada.
- `ERROR`: el runner o la prueba no pudo producir un resultado válido.

No usar `UNSUPPORTED` para ocultar fallos de configuración. No convertir errores del runner en `PASS`.

Ejemplo orientativo (IDs anonimizados):

```json
{
  "schema_version": 1,
  "project": "TapeOS",
  "tapeos_version": "2.6.0-dev",
  "git_commit": "COMMIT_SHA",
  "edition": "free",
  "environment": {
    "kind": "qemu",
    "firmware": "uefi",
    "kernel": "KERNEL_RELEASE",
    "timestamp_utc": "2026-01-01T00:00:00Z"
  },
  "device": {
    "cpu": "CPU_MODEL",
    "pci_devices": ["10de:XXXX"],
    "serials_redacted": true
  },
  "tests": [
    {
      "id": "inventory.pci",
      "status": "PASS",
      "duration_ms": 120,
      "evidence": ["logs/pci-inventory.txt"],
      "reason": null
    }
  ],
  "summary": {
    "pass": 1,
    "fail": 0,
    "warn": 0,
    "skip": 0,
    "unsupported": 0,
    "error": 0
  }
}
```

El esquema JSON debe validar tipos, enumeraciones, campos obligatorios y coherencia de los contadores. El ejemplo no sustituye al JSON Schema.

## 6. Inventario

Recopilar, cuando estén disponibles:

- CPU: vendor/family/model/stepping, flags CPUID y microcode.
- PCI: vendor/device/subsystem IDs, clase, driver enlazado y estado.
- USB: vendor/product IDs, clase y driver.
- DMI: fabricante/modelo/BIOS; omitir seriales y UUID.
- Kernel: release, cmdline relevante, módulos cargados.
- DRM: tarjetas, driver, conectores, modos y estado KMS.
- Almacenamiento: controlador, protocolo, modelo sanitizado y capacidades.
- Red: interfaz, driver, firmware y capacidades; anonimizar MAC.
- Audio: dispositivos ALSA y driver.
- Entorno: bare-metal/QEMU, BIOS/UEFI, edición, commit y suite.

Cada campo puede ser desconocido. No inventar valores ni fallar el inventario completo por un campo opcional ausente.

## 7. Suites y pruebas

### 7.1 Inventario y CPU (primer incremento)

- Leer CPU flags y microcode.
- Enumerar PCI/USB/DMI.
- Resolver drivers enlazados desde sysfs.
- Probar parsers con fixtures anonimizados.
- Comparar selección automática con `catalog.json`.
- Verificar que la prueba no modifica el sistema.

### 7.2 Arranque

- QEMU BIOS y UEFI por separado.
- Verificar llegada al estado Android esperado, ADB y apagado limpio.
- Capturar serial console, kernel log y resultado del guest.
- Un timeout debe producir `FAIL` o `ERROR` con logs, nunca éxito.

### 7.3 GPU

Niveles independientes, no una única etiqueta genérica:

- G0: PCI device detectado.
- G1: driver enlazado.
- G2: DRM/KMS inicializado.
- G3: conector/modo de pantalla enumerado.
- G4: renderizado acelerado comprobado.
- G5: Vulkan enumerado y test de ejecución superado.
- G6: sesión Android estable y prueba gráfica sostenida.

La suite debe registrar renderer real, versión de Mesa, ICD/HAL, extensiones y salida de herramientas disponibles. No inferir aceleración por la mera presencia de `/dev/dri`. Diferenciar renderizado software de hardware.

### 7.4 Red, audio, almacenamiento y energía

- Wi-Fi: firmware cargado, scan/asociación con red de laboratorio, pérdida y throughput; nunca usar redes personales sin autorización.
- Bluetooth: adaptador, firmware, scan y emparejamiento con dispositivo de prueba.
- Audio: enumeración, reproducción/captura con loopback o fixture de test.
- Almacenamiento: inventario y lectura/escritura solo sobre archivo temporal o dispositivo de prueba dedicado; jamás ejecutar benchmarks destructivos sobre discos de usuario.
- Energía: suspensión/reanudación solo en hardware de laboratorio con watchdog y autorización explícita.

## 8. Matriz inicial

No certificar por familia comercial. Cada registro debe identificar el modelo exacto y la revisión probada.

MVP sugerido:
1. QEMU x86_64 UEFI.
2. QEMU x86_64 BIOS/Legacy.
3. Intel iGPU de una plataforma disponible.
4. AMD iGPU o Radeon dedicada disponible.
5. NVIDIA de una generación disponible.
6. Equipo con Wi-Fi y Bluetooth integrados.
7. NVMe y SATA en equipos de laboratorio.

La GTX 970 del mantenedor puede ser un objetivo de prueba si sigue disponible, pero no se debe asumir que su resultado representa a todas las GPU Maxwell ni que NVK está soportado en esa combinación. Registrar Nouveau/NVK y Vulkan por separado.

## 9. CI y seguridad del laboratorio

- En PRs: lint, unit tests, fixtures, JSON Schema y QEMU con artefactos de confianza.
- En `main`: QEMU ampliado y builds según capacidad.
- Bare-metal: ejecución manual, programada o disparada por maintainer; nunca ejecutar automáticamente código arbitrario de un fork/PR con privilegios.
- El agente físico solo acepta nombres de suites y parámetros validados desde una allowlist.
- Usar token de alcance mínimo, rotación y secretos fuera de logs.
- Limitar tiempo, CPU, memoria y tamaño de artefactos.
- No ejecutar `sudo` genérico, shell arbitrario ni scripts aportados por PRs.
- Validar y firmar/hashear imágenes antes de arrancarlas.
- Conservar logs de arranque y resultados, con redacción de identificadores.

## 10. Fases de implementación y criterios de aceptación

### HVL-1 — Runner, esquema e inventario
- Runner CLI con suites allowlisted.
- JSON Schema y validador.
- Inventario CPU/PCI/USB/DMI sin datos sensibles.
- Fixtures unitarias.
- Criterio: informe válido reproducible en Linux y tests unitarios verdes.

### HVL-2 — Perfil y driver binding
- Leer `catalog.json` sin duplicar reglas.
- Comprobar selección, fases y módulos esperados.
- Casos de dispositivo desconocido y sysfs incompleto.
- Criterio: fixtures cubren perfiles representativos y no hay falsos PASS.

### HVL-3 — QEMU BIOS/UEFI
- Boot smoke tests con timeout y logs.
- Distinguir firmware, kernel y Android boot completion.
- Criterio: ambos caminos reportan resultados verificables en CI.

### HVL-4 — GPU
- Inventario DRM, renderer y Vulkan.
- Distinguir hardware/software rendering.
- Criterio: evidencia de ejecución real y resultado separado por nivel G0-G6.

### HVL-5 — Agente bare-metal
- Protocolo de trabajo limitado a suites predefinidas.
- Watchdog, limpieza y redacción.
- Criterio: ejecutar una suite inocua sin acceso arbitrario al host.

### HVL-6 — Cobertura ampliada y dashboard
- Wi-Fi, Bluetooth, audio, almacenamiento y energía.
- Índice de compatibilidad generado desde informes.
- Criterio: cada afirmación de compatibilidad enlaza a evidencia y versión exacta.

## 11. Reglas de contribución para agentes IA

Antes de implementar:
1. Leer este documento, `docs/ARQUITECTURA.md`, `docs/COMPATIBILIDAD.md`, el catálogo de perfiles y los scripts relacionados.
2. Inspeccionar el estado actual del árbol y buscar utilidades existentes. Esta especificación no prueba que una ruta propuesta ya exista.
3. Presentar un plan pequeño, los archivos que cambiará y los comandos de validación.
4. Trabajar en una rama propia y no modificar `main`.

Durante la implementación:
- Entregar una fase vertical completa, no scaffolding masivo.
- Mantener POSIX shell donde el repositorio ya lo requiera; Python solo si encaja con dependencias y convenciones existentes.
- No añadir dependencias sin justificar mantenimiento, licencia y disponibilidad offline.
- No cambiar perfiles, kernel, firmware o instalador como efecto colateral de una prueba.
- No declarar compatibilidad a partir de documentación del fabricante solamente.

Al terminar:
- Ejecutar pruebas pertinentes y registrar comandos/salidas.
- Enumerar archivos modificados, limitaciones, riesgos y trabajo pendiente.
- No afirmar que una prueba física se ejecutó si solo se simuló.
- No hacer push, crear releases, modificar secretos ni fusionar PRs sin autorización del mantenedor.
