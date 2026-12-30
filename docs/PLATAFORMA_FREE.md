# Plataforma TapeOS Free — compilación AOSP + Android-Generic

> Estado: planificación técnica. La compilación propia de TapeOS Free todavía debe demostrar un target real, un build reproducible y arranque integrado. Este documento separa decisiones aprobadas, hipótesis pendientes y criterios de aceptación.

## 1. Objetivo

Sustituir progresivamente el Late-Binding actual de TapeOS Free (Bliss OS 16 / Zenith FOSS, con la reserva Android-x86 indicada en la arquitectura) por un **platform build propio** basado en AOSP + Android-Generic o una base equivalente validada. El resultado debe ser una plataforma x86-64 FOSS que el ensamblador de TapeOS consuma mediante un contrato de artefactos estable.

TapeOS Full no forma parte de este cambio.

## 2. Decisiones que se mantienen

- **Userspace x86-64 común:** mantener una configuración portable y no compilar todo el userspace con extensiones ISA específicas del equipo del mantenedor. Las optimizaciones deben usar despacho dinámico cuando el componente lo soporte.
- **Initrd común:** mantener el mismo stage0/hook para las ediciones cuando los contratos reales lo permitan; seleccionar edición mediante configuración explícita y detección validada.
- **Kernel desacoplado:** mantener configuración base y fragmentos por edición fuera del grafo Soong, si la implementación actual confirma ese diseño.
- **Firmware desacoplado:** mantener firmware como payload independiente, con manifiesto, licencia, hashes y política de redistribución.
- **Ensamblador independiente de Soong:** el ensamblador debe consumir artefactos declarados, sin acoplarse al árbol interno de AOSP.
- **Transición reversible:** Bliss OS sigue siendo fallback hasta que AOSP supere los criterios de aceptación.

Estas decisiones no autorizan a los agentes a cambiar interfaces existentes sin inspeccionar primero los consumidores.

## 3. Verificaciones previas obligatorias

Antes de ejecutar `repo init` o compilar, verificar y registrar:

1. Rama/tag AOSP soportada y commit/manifiesto fijado.
2. Estado y compatibilidad real de Android-Generic con esa rama y target x86-64.
3. Requisitos oficiales vigentes de SO host, JDK, RAM, almacenamiento y herramientas.
4. Disponibilidad y licencia de cada proyecto externo y blob de firmware.
5. Existencia real de `AndroidProducts.mk`, `BoardConfig.mk`, `device.mk`, lunch target y HAL requeridos.
6. Contrato real de imágenes que produce el target.
7. Cómo el ensamblador actual consume `system`, `vendor`, `product`, vbmeta, metadata y/o `super.img`.
8. Si el entorno WSL previsto soporta correctamente el flujo; comparar con una máquina Linux nativa si aparecen bloqueos.

No inventar URLs de manifiestos, ramas, nombres de lunch target ni opciones de build. Los marcadores provisionales como `<MANIFEST_AOSP_AG>` deben sustituirse solo después de validación documental y técnica.

## 4. Entorno de compilación y presupuesto

El inventario del equipo del mantenedor registrado anteriormente (i5-11600K, aproximadamente 34 GB de RAM y almacenamiento limitado) es una referencia histórica, no una garantía de recursos actuales.

No tratar el presupuesto anterior de 200–220 GB para checkout y `out/` como validado. Los requisitos generales de AOSP pueden ser superiores y dependen de la versión y del target. Consultar la documentación oficial vigente y medir un spike real antes de dimensionar.

### Spike de viabilidad (no destructivo)

- Medir espacio libre real y ubicación del filesystem.
- Confirmar filesystem Linux nativo dentro de WSL2; evitar checkout/build sobre `/mnt/c`.
- Confirmar versiones de Ubuntu, Python, JDK y herramientas exigidas por la rama seleccionada.
- Inicializar/sincronizar un checkout de prueba con manifiesto fijado.
- Registrar tamaño del checkout, duración y errores.
- Ejecutar el target mínimo real y registrar pico de RAM, espacio máximo de `out/` y duración.
- No borrar distros, VHDX, caches o workspaces existentes para liberar espacio.
- Abortar limpiamente si no hay margen suficiente; proponer una máquina Linux dedicada o almacenamiento adicional.

No reducir artificialmente los requisitos para que el script pase. Distinguir entre **mínimo experimental medido** y **recomendación oficial de upstream**.

## 5. Arquitectura objetivo del workspace

Estructura conceptual; adaptar a los repositorios y rutas reales:

```text
tapeos-workspace/
  platform/                         # checkout AOSP + Android-Generic
    .repo/local_manifests/
    device/tapeos/{common,free}/
    vendor/tapeos/{foss,firmware}/
  TapeOS/                           # framework y ensamblador actuales
    framework/base/
    framework/flavors/{free,full}/
    framework/kernel/
    framework/assemble/
    tools/
```

Antes de crear un repositorio separado, decidir si el proyecto necesita monorepo o repositorio de plataforma. Documentar el flujo de versionado y la relación entre el commit de TapeOS y el manifiesto AOSP.

## 6. Secuencia de implementación

### AOSP-0 — Descubrimiento y spike

- Verificar upstream, rama, target y requisitos oficiales.
- Probar sync/build mínimo en entorno desechable y con espacio suficiente.
- Registrar versiones, commits, tamaños, tiempos y limitaciones.
- Entregable: informe de viabilidad; no modificar todavía el ensamblador.

**Aceptación:** manifiesto fijado y evidencia de que el target existe y puede comenzar a compilar en el entorno elegido.

### AOSP-1 — Target x86-64 mínimo

- Crear o adaptar device tree/producto TapeOS Free.
- Declarar arquitectura, particiones, propiedades, init, permisos y SELinux.
- Usar únicamente HALs y servicios realmente disponibles para el target.
- Construir el conjunto mínimo de imágenes exigido por ese producto.

**Aceptación:** build completo sin errores y artefactos enumerados con hashes; target y comandos reproducibles desde checkout limpio.

### AOSP-2 — Primer arranque virtual

- Arrancar con QEMU/KVM o Cuttlefish si el target lo soporta.
- Capturar consola serie, logcat, dmesg y estado de ADB.
- Verificar arranque de Android, reinicio y apagado.
- Separar claramente emulación de validación bare-metal.

**Aceptación:** arranque repetible y evidencia de los servicios esenciales; no basta con que el kernel arranque.

### AOSP-3 — Producto TapeOS Free

- Definir aplicaciones FOSS, overlays, permisos, propiedades, init y política SELinux.
- Mantener Google Mobile Services fuera del producto Free.
- Documentar licencias, procedencia y avisos de terceros.
- No introducir firmware propietario sin revisión de licencia y redistribución.

**Aceptación:** producto identificable, sin dependencia obligatoria de Google y con manifiesto de componentes.

### AOSP-4 — Gráficos y HAL

Validar cada capa por separado:
1. Kernel DRM/KMS y driver enlazado.
2. Firmware requerido y procedencia.
3. Mesa y backend apropiado para Android.
4. Gralloc/allocator y mecanismos de buffer.
5. EGL/OpenGL ES.
6. Vulkan HAL e ICD compatible con Android.
7. SurfaceFlinger/HWComposer y composición.
8. Renderizado acelerado en sesión real.

No copiar un ICD Linux de escritorio y asumir que satisface la interfaz Vulkan HAL de Android. No declarar aceleración por la mera presencia de `/dev/dri`.

Orden de validación sugerido: Intel iGPU, AMDGPU/RADV y después NVIDIA/Nouveau/NVK, sujeto a soporte real de cada versión.

**Aceptación:** pruebas funcionales por dispositivo exacto, renderer identificado y distinción entre hardware y software rendering.

### AOSP-5 — Contrato de artefactos y ensamblador

- Inspeccionar `framework/assemble/` y sus consumidores.
- Definir formato, filesystem, particiones, metadatos, AVB/vbmeta y compresión.
- Especificar conversión desde imágenes AOSP a los volúmenes TapeOS; no renombrar archivos sin transformar/validar el contenido.
- Generar manifiesto de artefactos, tamaños y SHA-256.
- Mantener el ensamblador independiente de Soong.

**Aceptación:** ensamblado determinista y verificado de un build identificado; instalación/arranque en QEMU.

### AOSP-6 — Hardware y transición

- Integrar pruebas HVL.
- Validar al menos un equipo Intel y uno AMD antes de ampliar matriz.
- Validar NVIDIA como objetivo separado y publicar limitaciones.
- Comparar funcionalidad con la edición Free actual.
- Mantener fallback Bliss OS hasta completar la matriz acordada.

**Aceptación:** instalación, arranque, almacenamiento, red, audio, gráficos y reinicio funcionales en los equipos declarados compatibles.

## 7. Contrato de artefactos: campos que deben definirse

No fijar todavía nombres ni extensiones como `.efs` hasta comprobar qué genera AOSP y qué espera el ensamblador. El manifiesto de plataforma debe declarar como mínimo:

- Identificador de producto y edición.
- Rama/tag y commit del manifiesto AOSP.
- Commit de TapeOS asociado.
- Nombre, tipo, filesystem y tamaño de cada imagen.
- Hash SHA-256.
- Partición destino y método de instalación.
- Requisitos de AVB/vbmeta/metadata.
- Dependencias de firmware y módulos.
- Licencia y procedencia de cada componente redistribuido.

## 8. CI y reproducibilidad

- Separar validación de manifiestos, lint y tests unitarios de la compilación completa.
- No hacer build completo en cada PR si el coste de infraestructura no lo permite.
- Ejecutar builds reproducibles programados o bajo demanda sobre runner dedicado.
- Fijar repositorios, revisiones y herramientas; evitar ramas flotantes en releases.
- Guardar logs, manifiesto, hashes y metadata de build.
- No almacenar secretos ni credenciales de descargas en logs o artefactos.
- Comparar hashes de artefactos cuando el entorno permita builds deterministas; documentar fuentes de no determinismo.

## 9. Riesgos y criterios de aborto

- **Target Android-Generic no compatible:** evaluar otro target/base; no improvisar un lunch target.
- **Recursos insuficientes:** detener el spike y mover build a Linux dedicado; no borrar datos para forzar espacio.
- **HAL/graphics no disponible:** limitar hardware soportado y documentarlo; no declarar aceleración ficticia.
- **Contrato de imagen incompatible:** diseñar conversor explícito y tests antes de tocar el ensamblador.
- **Problemas de licencia/procedencia:** excluir el componente hasta resolverlos.
- **Sin arranque QEMU reproducible:** no reemplazar la plataforma Free actual.
- **Regresión frente a Bliss:** mantener fallback y no publicar como estable.

## 10. Definición de terminado

TapeOS Free no se considera independiente hasta que:
- El manifiesto y revisiones estén fijados.
- El producto x86-64 compile desde un entorno limpio.
- El arranque virtual sea reproducible.
- El ensamblador consuma artefactos verificados.
- El instalador y stage0 completen el flujo.
- La matriz bare-metal publique resultados con evidencia.
- La edición no dependa de servicios propietarios de Google.
- Licencias, firmware y procedencia estén documentados.
- Exista procedimiento de actualización y recuperación.

## 11. Instrucciones para agentes IA

Seguir `AGENTS.md`. En particular:
- No ejecutar builds grandes ni modificar WSL/Windows antes de medir espacio y obtener aprobación.
- No sincronizar una rama AOSP sin manifiesto y revisión fijados.
- No inventar URLs, targets, nombres de imágenes ni soporte HAL.
- No modificar `framework/assemble/` hasta documentar su contrato actual y consumidores.
- Implementar una fase cada vez, con pruebas y evidencia.
- Un agente implementa; otro revisa de forma independiente. No editar simultáneamente los mismos archivos.

## 12. Referencias upstream

- AOSP setup: https://source.android.com/docs/setup
- AOSP requirements: https://source.android.com/docs/setup/start/requirements
- AOSP build: https://source.android.com/docs/setup/build/building
- AOSP Cuttlefish: https://source.android.com/docs/devices/cuttlefish
- Android Generic: validar repositorio, rama y documentación oficial del proyecto seleccionado antes de adoptarlo.
