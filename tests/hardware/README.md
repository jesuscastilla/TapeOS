# HVL-1: runner e inventario

Este incremento de HVL implementa una sola suite allowlisted, `inventory`, para recopilar CPU, PCI, USB y DMI en un sistema Linux. El inventario informa de lo observado; no certifica que un driver o dispositivo sea funcional.

## Uso

Instala la dependencia de validación del esquema y ejecuta:

```sh
python3 -m pip install -r tests/hardware/requirements.txt
python3 tests/hardware/runner.py --suite inventory --edition free --environment bare-metal --role guest --firmware uefi --output hvl-report.json
```

`--root` permite analizar un árbol Linux alternativo para pruebas. `--output -` escribe el informe JSON en stdout. La CLI rechaza cualquier suite que no figure en la allowlist.

Valida un informe existente con:

```sh
python3 tests/hardware/report.py hvl-report.json
```

## Pruebas

```sh
python3 -m unittest discover -s tests/hardware -p 'test_*.py' -v
```

Los informes usan `schemas/hardware-report.schema.json`. No se recopilan campos de serial o UUID; patrones de UUID y MAC que aparezcan dentro de textos descriptivos se redactan. La suite `inventory` puede informar `WARN` si PCI, USB o DMI no están disponibles; eso no representa compatibilidad ni un resultado funcional.
