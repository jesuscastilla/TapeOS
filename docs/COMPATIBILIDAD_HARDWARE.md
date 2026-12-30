# Compatibilidad de hardware y controladores

TapeOS busca una cobertura amplia de equipos x86_64 mediante el kernel Linux, módulos
cargables, firmware separado y detección en tiempo de arranque. La compatibilidad real
depende de que el controlador exista para la versión exacta del kernel, de que el firmware
pueda redistribuirse y de que la capa Android incluya el HAL o la interfaz de espacio de
usuario necesaria.

## Estrategia

- **Controladores upstream primero:** priorizar los controladores incluidos en el árbol
  principal de Linux y habilitados como módulos (`=m`) cuando puedan cargarse después
  de detectar el dispositivo; integrar como built-in (`=y`) únicamente lo necesario
  durante el arranque temprano.
- **Detección por hardware:** usar identificadores PCI, USB, ACPI y Device Tree disponibles
  para seleccionar módulos y perfiles. No asumir que el nombre comercial del equipo
  identifica su chipset.
- **Firmware desacoplado:** mantener firmware redistribuible en el paquete de firmware
  de TapeOS y comprobar que el manifiesto esté sincronizado. El firmware no es un driver
  y algunos fabricantes no permiten redistribuirlo.
- **Gráficos con degradación segura:** intentar KMS/DRM y Mesa cuando el kernel y el
  userspace lo permitan; conservar framebuffer/simpledrm como salida básica cuando no
  haya aceleración disponible. El modo básico no implica aceleración 3D.
- **Red y periféricos:** favorecer controladores upstream para Ethernet, Wi-Fi, Bluetooth,
  audio, almacenamiento, USB, HID, cámaras y lectores. Los dispositivos que requieren
  blobs o módulos externos necesitan validación específica.
- **Módulos externos:** no cargar automáticamente módulos descargados de fuentes no
  confiables. Deben corresponder al `kernel_release` exacto y pasar verificación de
  procedencia e integridad antes de instalarse.

## Límites de compatibilidad

TapeOS no puede prometer compatibilidad con cualquier controlador. En particular:

- Un driver de Windows (`.sys`), macOS o un módulo Linux compilado para otro kernel no
  es directamente compatible.
- Los módulos propietarios fuera del árbol pueden requerir DKMS, toolchains, headers,
  símbolos exportados o una licencia que no esté disponible en el entorno Android.
- Tener un driver DRM en el kernel no garantiza que exista un HAL Android compatible,
  que Mesa soporte la GPU o que funcionen Vulkan y aceleración de vídeo.
- Algunas tarjetas Wi-Fi, GPUs recientes, audio DSP, lectores biométricos y dispositivos
  ACPI necesitan firmware, HAL o configuración específica del fabricante.
- La compatibilidad debe medirse por dispositivo y función: arranque, pantalla, aceleración
  2D/3D, Vulkan, Wi-Fi, Bluetooth, audio, suspensión, cámara y energía.

## Matriz de validación recomendada

Cada cambio de kernel/firmware debe probar, como mínimo:

| Familia | Casos representativos | Criterio |
|---|---|---|
| CPU/plataforma | Intel y AMD; equipos antiguos y recientes | Arranque y gestión térmica |
| GPU | Intel iGPU, AMD Radeon, NVIDIA Nouveau y virtual | KMS, escritorio y fallback |
| Almacenamiento | SATA/AHCI, NVMe, eMMC, USB/UASP | Detección, lectura y escritura |
| Red | Ethernet, Intel/Realtek/MediaTek Wi-Fi, USB tethering | Conectividad |
| Entrada | USB HID, touchpad I2C-HID, Bluetooth | Teclado, ratón y gestos |
| Audio | HDA, SOF, USB y Bluetooth | Reproducción y captura |
| Energía | ACPI, suspensión/reanudación, batería | Ciclos repetidos sin bloqueo |

Los resultados deben registrar modelo/PCI ID, versión del kernel, módulo enlazado,
firmware solicitado y funciones realmente probadas. No marcar un dispositivo como
compatible basándose únicamente en que `modprobe` no devuelve error.

## Inventario por edición

Los inventarios efectivos se generan desde `MODULES.txt`, `modules.builtin` y los perfiles
mediante `python tools/gen_module_report.py`. Deben regenerarse después de compilar el
kernel y mantenerse sincronizados con `docs/MODULOS.md`.

TapeOS Free y Full deben validarse por separado: no asumir que sus kernels, módulos,
firmware o requisitos de CPU son idénticos.
