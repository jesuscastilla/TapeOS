#!/bin/sh
# TapeOS - validacion del entorno de compilacion AOSP (solo lectura).
# Uso: sh tools/check_aosp_prereqs.sh [WORKDIR]
# Salida: 0 si todo imprescindible esta OK; 1 si falta algun requisito.
set -eu

WORKDIR=${1:-"$HOME/aosp"}
fails=0
warns=0

ok()   { echo "ok   $*"; }
warn() { warns=$((warns + 1)); echo "WARN $*"; }
fail() { fails=$((fails + 1)); echo "FAIL $*"; }

# 1. Sistema operativo
if [ "$(uname -s)" = "Linux" ]; then ok "Linux: $(uname -sr)"; else fail "se requiere Linux (WSL2 o nativo)"; fi

# 2. CPU
threads=$(nproc 2>/dev/null || echo 0)
if [ "$threads" -ge 12 ]; then ok "CPU: $threads hilos"
elif [ "$threads" -ge 8 ]; then warn "CPU: $threads hilos (build lento; recomendado >= 12)"
else fail "CPU: $threads hilos (minimo recomendado 8)"
fi

# 3. RAM
mem_kb=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo 2>/dev/null || echo 0)
mem_gb=$((mem_kb / 1024 / 1024))
if [ "$mem_gb" -ge 28 ]; then ok "RAM: ${mem_gb} GiB"
elif [ "$mem_gb" -ge 20 ]; then warn "RAM: ${mem_gb} GiB (ajustado; usa .wslconfig con memory=20-24GB)"
else fail "RAM: ${mem_gb} GiB (minimo 20 GiB)"
fi

# 4. Espacio en el workspace y en el volumen del VHDX
avail_gb() {
    d=$1
    while [ ! -d "$d" ]; do nd=$(dirname "$d"); [ "$nd" != "$d" ] || break; d=$nd; done
    df -BG "$d" 2>/dev/null | awk 'NR==2 {gsub(/G/, "", $4); print $4}'
}
ws_gb=$(avail_gb "$WORKDIR" 2>/dev/null || echo 0)
if [ "${ws_gb:-0}" -ge 200 ]; then ok "Espacio en '$WORKDIR': ${ws_gb} GB"
elif [ "${ws_gb:-0}" -ge 150 ]; then warn "Espacio en '$WORKDIR': ${ws_gb} GB (ajustado; sin ccache y con limpieza)"
else fail "Espacio en '$WORKDIR': ${ws_gb} GB (minimo 200 GB)"
fi
if [ -d /mnt/c ]; then
    c_gb=$(avail_gb /mnt/c 2>/dev/null || echo 0)
    if [ "${c_gb:-0}" -lt 25 ]; then warn "C: con ${c_gb} GB libres; el VHDX puede llenar el disco"; else ok "C: con ${c_gb} GB libres (margen para el VHDX)"; fi
fi

# 5. Herramientas
for cmd in git python3 java curl unzip; do
    if command -v "$cmd" >/dev/null 2>&1; then ok "herramienta: $cmd"; else fail "falta la herramienta: $cmd"; fi
done
if command -v ccache >/dev/null 2>&1; then ok "herramienta: ccache"; else warn "ccache ausente (opcional)"; fi
if command -v repo >/dev/null 2>&1; then ok "herramienta: repo"; else warn "repo ausente (ejecuta tools/setup_wsl_aosp.sh)"; fi

# 6. Java 17+ para AOSP
if command -v java >/dev/null 2>&1; then
    java_line=$(java -version 2>&1 | head -1)
    case "$java_line" in
        *"17."*|*"21."*|*"24."*) ok "Java: $java_line" ;;
        *) warn "Java: $java_line (AOSP 15 espera 17 o 21)" ;;
    esac
fi

# 7. Entorno WSL y distribucion
if [ -n "${WSL_DISTRO_NAME:-}" ]; then ok "WSL2: $WSL_DISTRO_NAME"; else warn "no se detecta WSL (compilacion nativa asumida)"; fi
if [ -r /etc/os-release ]; then
    . /etc/os-release
    case "${VERSION_ID:-}" in
        24.04|26.04) ok "Distribucion: $PRETTY_NAME" ;;
        *) warn "Distribucion: $PRETTY_NAME (recomendado Ubuntu 24.04/26.04)" ;;

    esac
fi

echo ""
echo "$fails fail(s), $warns warn(s)"
[ "$fails" -eq 0 ] && echo "TAPEOS_AOSP_PREREQS_PASS"
exit "$fails"