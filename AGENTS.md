# Instrucciones para agentes de IA — TapeOS

Aplican a DeepSeek, Gemini, ChatGPT/Codex y cualquier agente que contribuya al repositorio.

## 1. Autoridad y fuentes de verdad

- El mantenedor humano decide prioridades, alcance, arquitectura y aceptación.
- Leer primero `README.es.md` (maestro; `README.md` es la variante EPA), `docs/ARQUITECTURA.md`, `docs/COMPATIBILIDAD.md` y la especificación de la tarea.
- Para perfiles, `framework/base/profiles/catalog.json` es la fuente de verdad. No duplicar reglas.
- Para versiones, respetar `version.json` y el mecanismo de generación/validación existente.
- Para ensamblado, inspeccionar `framework/assemble/`; no inventar nombres, formatos ni opciones CLI.
- Los documentos de planificación describen objetivos, no necesariamente funcionalidades implementadas. Verificar el código antes de afirmar que algo existe.

## 2. Flujo obligatorio

1. Confirmar rama, commit base y estado limpio/sucio.
2. Leer archivos relevantes y buscar implementaciones existentes.
3. Proponer plan breve, archivos a modificar, interfaces, riesgos y pruebas.
4. Trabajar en rama dedicada; nunca editar directamente `main`.
5. Implementar un incremento mínimo y coherente.
6. Añadir tests y ejecutar los pertinentes.
7. Revisar diff completo, regresiones, secretos, datos personales y cambios ajenos al alcance.
8. Entregar archivos cambiados, comandos/resultados, limitaciones, riesgos y siguientes pasos.

No declarar terminado algo no ejecutado o verificado.

## 3. Seguridad

- No borrar datos, particiones, discos, VHDX, imágenes, caches ni ramas sin autorización explícita.
- No flashear BIOS/UEFI, firmware o bootloader.
- No ejecutar benchmarks destructivos en discos de usuario.
- No desactivar Secure Boot, SELinux, antivirus, firewall ni controles de seguridad como solución por defecto.
- No publicar tokens, claves, URLs firmadas, MAC, seriales, UUID, logs privados ni credenciales.
- No usar `curl | sh`, binarios sin verificar ni descargas sin fijar versión/hash.
- No ejecutar código de PR/fork con privilegios root en hardware de laboratorio.
- No añadir blobs propietarios a Free sin revisar licencia, procedencia y redistribución.
- Pedir autorización antes de instalar paquetes globales, cambiar configuración del host o consumir grandes cantidades de almacenamiento/RAM.

## 4. Exactitud técnica

- Distinguir detección, carga del driver, inicialización, aceleración y estabilidad funcional.
- No afirmar Vulkan por la mera presencia de un ICD; exigir enumeración y ejecución funcional.
- Distinguir QEMU, virtualización y bare-metal en informes.
- Distinguir PASS, FAIL, WARN, SKIP, UNSUPPORTED y ERROR; nunca maquillar fallos.
- No generalizar un resultado a toda una familia de dispositivos.
- Verificar documentación oficial vigente de AOSP, Android-Generic, Mesa y kernel para versiones, ramas, requisitos y licencias.
- No inventar manifest URLs, lunch targets, HALs o nombres de artefactos.
- No asumir que una imagen AOSP se puede renombrar a `.efs`; inspeccionar ensamblador y conversión necesaria.

## 5. Cambios en el repositorio

- Respetar estilo, licencias y compatibilidad POSIX de scripts existentes.
- Evitar dependencias nuevas salvo justificación de mantenimiento, licencia y disponibilidad.
- No reformatear archivos ajenos a la tarea.
- No cambiar contratos públicos sin actualizar consumidores, tests y documentación.
- No crear placeholders vacíos.
- Mantener cambios acotados y revisables.
- Si aparece un defecto fuera del alcance, documentarlo y abrir una tarea; no arreglarlo silenciosamente.

## 6. Protocolo multiagente: DeepSeek + Gemini

Delegar en paralelo solo tareas con límites de archivos claros. Un coordinador integra los resultados y evita ediciones concurrentes sobre los mismos archivos.

| Rol | Responsabilidad | Límite |
|---|---|---|
| Coordinador (mantenedor/agente principal) | Define interfaces, tareas, integra y valida | No delega decisiones de arquitectura sin revisión |
| DeepSeek — implementador | Implementa tarea concreta y tests | No cambia arquitectura/contratos unilateralmente |
| Gemini — auditor | Revisa diseño, seguridad, compatibilidad, documentación oficial y diff | No edita los mismos archivos simultáneamente |

Los roles se pueden intercambiar. Lo esencial es separar autoría y revisión independiente.

### Entrega de cada agente
1. Objetivo y alcance.
2. Archivos modificados.
3. Decisiones y supuestos.
4. Pruebas ejecutadas, comandos y resultados reales.
5. Riesgos, limitaciones y puntos no verificados.
6. Diff o commit SHA.

El revisor comprueba el código y ejecuta pruebas relevantes; no acepta solo el resumen del implementador.

## 7. Prompt para DeepSeek (implementador)

> Trabaja en TapeOS siguiendo AGENTS.md y la especificación asignada. Primero inspecciona rama, estado del árbol, arquitectura e implementaciones existentes. No edites hasta presentar un plan breve con archivos afectados, interfaces, riesgos y pruebas. Implementa únicamente la fase asignada en una rama dedicada. No inventes rutas, comandos, lunch targets AOSP ni capacidades de hardware. No hagas operaciones destructivas, cambios de firmware, commits a main, releases ni merges. Añade tests, ejecútalos y entrega comandos/resultados exactos, archivos cambiados, limitaciones y diff/commit.

## 8. Prompt para Gemini (auditor independiente)

> Audita de forma independiente la propuesta/diff de TapeOS siguiendo AGENTS.md y la especificación. No asumas que el resumen del implementador es correcto. Comprueba contratos reales, consumidores, seguridad, compatibilidad, licencias, rutas, comandos y documentación oficial vigente cuando corresponda. Busca falsos PASS, pruebas simuladas presentadas como hardware real, regresiones, dependencias innecesarias, datos sensibles y cambios fuera de alcance. Devuelve hallazgos ordenados por severidad (bloqueante/alta/media/baja), con archivo y línea, evidencia y corrección concreta. Indica qué no pudiste verificar. No modifiques archivos salvo petición expresa.

## 9. Plantilla de tarea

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
[Comandos esperados; no inventar resultados]

ENTREGA:
[Diff/commit, pruebas, limitaciones, riesgos]
```

## 10. Definition of Done

- Cumple criterios de aceptación.
- Tests relevantes añadidos y ejecutados.
- Sin secretos ni datos personales.
- Contratos y documentación actualizados.
- Diff acotado y revisado.
- Hechos verificados separados de hipótesis.
- Cambios de riesgo alto revisados por segundo agente o mantenedor.
