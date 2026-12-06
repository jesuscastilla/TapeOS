#!/bin/sh
# TapeOS - instala las dependencias AOSP en Ubuntu 24.04 (idempotente).
# Uso: sudo sh tools/setup_wsl_aosp.sh
set -eu

if [ "$(id -u)" -ne 0 ]; then
    echo "Ejecuta con privilegios: sudo sh tools/setup_wsl_aosp.sh" >&2
    exit 1
fi

if [ -r /etc/os-release ]; then
    . /etc/os-release
    case "$ID" in
        ubuntu|debian) ;;
        *) echo "Solo se soporta Ubuntu/Debian (detectado: ${ID:-desconocido})" >&2; exit 1 ;;
    esac
else
    echo "No se pudo detectar la distribucion" >&2
    exit 1
fi

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y \
    git git-lfs curl ca-certificates \
    python3 python3-pip \
    openjdk-21-jdk \
    build-essential ccache \
    bison flex libelf-dev libssl-dev lz4 libbrotli-dev \
    zip unzip rsync \
    ninja-build meson pkg-config \
    libxml2-utils xsltproc zlib1g-dev libc6-dev libncurses-dev || \
apt-get install -y \
    git git-lfs curl ca-certificates \
    python3 python3-pip \
    openjdk-17-jdk \
    build-essential ccache \
    bison flex libelf-dev libssl-dev liblz4-tool libbrotli-dev \
    zip unzip rsync \
    ninja-build meson pkg-config \
    libxml2-utils xsltproc zlib1g-dev libc6-dev libncurses-dev

# Herramienta repo oficial de Google (no la de apt)
mkdir -p /usr/local/bin
curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo -o /usr/local/bin/repo
chmod 0755 /usr/local/bin/repo

# Identidad de Git (requerida por repo/AOSP)
if ! git config --global --get user.name >/dev/null 2>&1; then
    echo "Define tu identidad de Git:"
    echo "  git config --global user.name  'Tu Nombre'"
    echo "  git config --global user.email 'tu@correo'"
fi

# ccache limitado al presupuesto del disco
if command -v ccache >/dev/null 2>&1; then
    ccache -M 20G
fi

echo ""
echo "Dependencias instaladas. Valida el entorno con:"
echo "  sh tools/check_aosp_prereqs.sh"