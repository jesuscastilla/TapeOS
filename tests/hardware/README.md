# HVL-1: runner e inventario

Este incremento de HVL implementa una sola suite allowlisted, `inventory`, para recopilar CPU, PCI, USB y DMI en un sistema Linux. El inventario informa de lo observado; no certifica que un driver o dispositivo sea funcional.

## Uso

Crea un entorno virtual y ejecuta:

```sh
python3 -m venv .venv
.venv/bin/pip install --require-hashes -r tests/hardware/requirements.txt   # Linux/macOS
# Windows: .venv\Scripts\pip install --require-hashes -r tests/hardware/requirements.txt
.venv/bin/python tests/hardware/runner.py --suite inventory --edition free --environment qemu --output hvl-report.json
```

- `--environment` acepta `host`, `qemu`, `vm`, `container` y `bare-metal`; `--role` (`host`/`guest`) se deriva del entorno y las combinaciones contradictorias se rechazan.
- `--firmware` y `--kernel` se infieren del árbol probado (`/sys/firmware/efi` y `/proc/sys/kernel/osrelease`); nunca del host salvo cuando `--root /` sondea un Linux real.
- `--git-commit` sobrescribe el commit del informe (40 o 64 hex); sin checkout Git se puede usar la variable `TAPEOS_GIT_COMMIT`.
- `--root` permite analizar un árbol Linux alternativo. `--output -` escribe el informe en stdout.
- `--no-validate` omite la validación JSON Schema para recolectar en targets sin `jsonschema`; la validación queda a cargo de `report.py`/CI.

Valida un informe existente con:

```sh
.venv/bin/python tests/hardware/report.py hvl-report.json
```

## Pruebas

```sh
.venv/bin/python -m unittest discover -s tests/hardware -p 'test_*.py' -v
```

CI ejecuta estas pruebas en PRs y en `main` (`.github/workflows/ci.yml`).

## Semántica de estados

- `ERROR`: fuente ausente o ilegible (p. ej. no existe `/proc/cpuinfo` o no hay `/sys` bajo `--root`).
- `WARN`: fuente legible sin datos (0 dispositivos, ruta ausente bajo `/sys` montado, nodos de dispositivo descartados sin `vendor`/`device`) o DMI con firma de hipervisor frente a `--environment bare-metal`/`host` (`environment.provenance`).
- `UNSUPPORTED`: `/proc/cpuinfo` legible pero sin campos x86_64 (plataforma fuera del alcance de TapeOS).
- `PASS` solo indica que se recolectaron datos; no afirma compatibilidad funcional.

## Privacidad

No se recopilan `serial`/`product_uuid`/`board_serial`. Para USB, el `driver` del nodo de dispositivo queda a `null` (en sysfs apunta al driver genérico `usb`); los drivers funcionales y `bInterfaceClass` se recogen por interfaz en `interfaces[]`. Se redactan MAC (`aa:bb:...`, `aa-bb-...`, `aabb.ccdd.eeff`), UUID y secuencias hex largas (>= 12) dentro de textos descriptivos. Los IDs (`vendor_id`, `device_id`, `class`) se normalizan a hex sin `0x`, como `catalog.json`.

Los hashes de `requirements.txt` cubren los wheels Linux `manylinux` (Python 3.12, CI) y Windows `cp312`/`cp315`; otras plataformas deben añadir su hash correspondiente.
