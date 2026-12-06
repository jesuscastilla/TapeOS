#!/bin/sh
# Regenera framework/base/runtime/installer/{bin,lib} con las herramientas estaticas de
# Alpine Linux (musl) que necesita el instalador a disco (install.sh):
#   sfdisk, partx (util-linux), mkfs.fat/fsck.fat (dosfstools), mke2fs/e2fsck
#   (e2fsprogs), blkid (util-linux), efibootmgr (arranque UEFI) + librerias musl.
# Requiere docker. El usuario final no necesita nada de esto (solo construir).
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
DST="$ROOT/framework/base/runtime/installer"
mkdir -p "$DST/bin" "$DST/lib"

docker run --rm --platform linux/amd64 -v "$ROOT":/r -v "$DST":/out alpine:latest sh -c '
  set -e
  apk add -q dosfstools e2fsprogs util-linux efibootmgr >/dev/null
  cd /out
  for b in sfdisk partx mkfs.fat fsck.fat mke2fs e2fsck blkid efibootmgr; do
    p=$(command -v "$b") && { cp "$p" bin/; echo "copiado $b"; }
  done
  cp /lib/ld-musl-x86_64.so.1 lib/ 2>/dev/null || true
  for so in libblkid.so.1 libfdisk.so.1 libsmartcols.so.1 libext2fs.so.2 \
            libcom_err.so.2 libe2p.so.2 libuuid.so.1 libefivar.so.1 \
            libefiboot.so.1 libmount.so.1 libncursesw.so.6; do
    [ -f "/lib/$so" ] && cp "/lib/$so" lib/ 2>/dev/null || true
  done
'
echo "Herramientas de instalacion regeneradas en $DST"
