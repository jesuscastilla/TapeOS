# Instrucciones para agentes de IA — TapeOS

Estas instrucciones aplican a DeepSeek, Gemini, ChatGPT/Codex y cualquier agente que contribuya al repositorio.

## 1. Autoridad y fuentes de verdad

- El mantenedor humano decide prioridades, alcance, arquitectura y aceptación.
- Lee primero `README.md`, `docs/ARQUITECTURA.md`, `docs/COMPATIBILIDAD.md` y el documento específico de la tarea.
- Para perfiles, `framework/base/profiles/catalog.json` es la fuente de verdad. No dupliques sus reglas en scripts o documentación.
- Para versiones, respeta `version.json` y el mecanismo de generación/validación existente.
- Para ensamblado, inspecciona el contrato y código reales en `framework/assemble/`; no inventes nombres, formatos ni opciones CLI.
- Los documentos de planificación describen objetivos, no necesariamente funcionalidades implementadas. Comprueba siempre el código antes de afirmar que algo existe.

## 2. Flujo obligatorio de trabajo

1. Confirma rama, commit base y estado limpio/sucio del árbol.
2. Lee los archivos relevantes y busca implementaciones existentes antes de crear otras.
3. Resume el problema, propone un plan de cambios pequeño y enumera los archivos que tocarás.
4. Trabaja en una rama dedicada. No commits directamente a `main`.
5. Implementa un incremento coherente y mínimo.
6. Ejecuta las pruebas disponibles y añade pruebas para el comportamiento nuevo.
7. Revisa el diff completo, busca regresiones, secretos, datos personales y cambios no relacionados.
8. Entrega un resumen con cambios, pruebas ejecutadas (comando y resultado), limitaciones y siguientes pasos.

No declares terminado algo que no hayas ejecutado o verificado.

## 3. Reglas de seguridad

- Nunca borres datos, particiones, discos, VHDX, imágenes, caches o ramas sin autorización explícita.
- Nunca flashees BIOS/UEFI, firmware, bootloader ni dispositivos físicos.
- No ejecutes comandos destructivos de almacenamiento ni benchmarks de escritura sobre discos de usuario.
- No desactives Secure Boot, SELinux, antivirus, firewall ni controles de seguridad como solución por defecto.
- No publiques tokens, claves, URLs firmadas, MAC, números de serie, UUID, logs privados ni credenciales.
- No uses `curl | sh`, binarios no verificados ni descargas sin fijar versión/hash.
- No ejecutes código de PR/fork con privilegios root en hardware de laboratorio.
- No añadas blobs propietarios a TapeOS Free sin revisar licencia, procedencia y política de distribución.
- Pide autorización antes de instalar paquetes globales, cambiar configuración del host o consumir grandes cantidades de disco/RAM.

## 4. Exactitud técnica

- Distingue detección, carga del driver, inicialización, aceleración y estabilidad funcional.
- No afirmes que una GPU soporta Vulkan por tener un ICD presente: exige enumeración y ejecución funcional.
- Distingue QEMU, emulación, virtualización y bare-metal en informes.
- Distingue `PASS`, `FAIL`, `WARN`, `SKIP`, `UNSUPPORTED` y `ERROR`; nunca maquilles fallos como skips.
- No generalices un resultado de un modelo de dispositivo a toda una familia.
- Verifica la documentación oficial vigente de AOSP, Android-Generic, Mesa y kernel para versiones, ramas, requisitos y licencias. No inventes manifest URLs, lunch targets, HALs o nombres de artefactos.
- No asumas que una imagen AOSP se puede renombrar a `.efs`. Inspecciona el ensamblador y documenta cualquier conversión necesaria.

## 5. Reglas de cambios en el repositorio

- Respeta estilo, nombres, licencias y compatibilidad POSIX de los scripts existentes.
- Evita dependencias nuevas salvo que sean necesarias y justificadas.
- No reformatees archivos ajenos a la tarea.
- No cambies contratos públicos sin actualizar consumidores, tests y documentación.
- No crees archivos placeholder sin contenido ejecutable o propósito claro.
- Mantén los cambios acotados y fáciles de revisar.
- Si detectas un defecto fuera del alcance, documéntalo y abre una tarea; no lo arregles silenciosamente.

## 6. Protocolo multiagente: DeepSeek + Gemini

Usa agentes en paralelo solo para tareas con límites de archivos claros. Un agente coordinador integra los resultados y evita ediciones concurrentes sobre los mismos archivos.

### Reparto recomendado

| Rol | Responsabilidad | No debe hacer |
|---|---|---|
| Coordinador (mantenedor/agente principal) | Define interfaces, asigna tareas, integra y valida | Delegar decisiones de arquitectura sin revisión |
| DeepSeek — implementación | Implementar una tarea concreta, tests y scripts | Cambiar arquitectura o contratos por iniciativa propia |
| Gemini — auditor/revisor | Revisar diseño, compatibilidad, seguridad, documentación oficial y diff | Editar los mismos archivos simultáneamente |
| Mantenedor humano | Aprobar alcance, hardware físico, merges y releases | — |

Los roles pueden intercambiarse; lo importante es separar autoría y revisión.

### Protocolo de entrega entre agentes

Cada agente entrega:
1. Objetivo y alcance realizado.
2. Archivos modificados.
3. Decisiones y supuestos.
4. Pruebas ejecutadas, comandos y resultados reales.
5. Riesgos, limitaciones y puntos no verificados.
6. Commit SHA o diff, si procede.

El revisor debe comprobar el código y ejecutar pruebas relevantes; no basta con aceptar el resumen del otro agente.

## 7. Prompt de inicio para DeepSeek (implementador)

> Trabaja en TapeOS siguiendo AGENTS.md y el documento de especificación asignado. Primero inspecciona la rama, el estado del árbol, la arquitectura y las implementaciones existentes. No edites nada hasta presentar un plan breve con archivos afectados, interfaces, riesgos y pruebas. Implementa únicamente la fase asignada en una rama dedicada. No inventes rutas, comandos, targets AOSP ni capacidades de hardware. No hagas operaciones destructivas, cambios de firmware, commits a main, releases ni merges. Añade tests, ejecútalos y entrega comandos/resultados exactos, archivos cambiados, limitaciones y diff/commit.

## 8. Prompt de revisión para Gemini (auditor independiente)

> Audita la propuesta/diff de TapeOS de forma independiente, siguiendo AGENTS.md y la especificación de la tarea. No asumas que el resumen del implementador es correcto. Comprueba contratos reales, consumidores, seguridad, compatibilidad, licencias, rutas, comandos y documentación oficial vigente cuando corresponda. Busca falsos PASS, pruebas simuladas presentadas como hardware real, regresiones, dependencias innecesarias, datos sensibles y cambios fuera de alcance. Devuelve hallazgos ordenados por severidad (bloqueante/alta/media/baja), con archivo y línea, evidencia y corrección concreta. Indica qué no pudiste verificar. No modifiques archivos salvo petición expresa.

## 9. Plantilla de tarea para delegar

```text
TAREA:
[Una única tarea verificable]

CONTEXTO:
[Documentos y código que debe leer]

ALCANCE:
[Archivos/componentes que puede modificar]

FUERA DE ALCANCE:
[Lo que no debe tocar]

CRITERIOS DE ACEPTACIÓN:
[Resultados observables y tests]

VALIDACIÓN:
[Comandos esperados; si no existen, proponerlos sin inventar resultados]

ENTREGA:
[Diff/commit, pruebas, limitaciones, riesgos]
```

## 10. Definición de terminado (DoD)

Una tarea solo está terminada cuando:
- Cumple todos los criterios de aceptación.
- Tiene tests relevantes y estos se ejecutaron.
- No introduce secretos ni datos personales.
- No rompe contratos ni documentación.
- El diff está limitado y revisado.
- Los resultados distinguen hechos verificados de hipótesis.
- Un segundo agente o el mantenedor ha revisado los cambios de riesgo alto.
