#!/bin/sh
# Build native nouveau minigbm (libminigbm_gralloc.nouveau.so and libgbm.nouveau.so) from AOSP
# external/minigbm (Android 17 / API 37 revisions) against the unpacked vendor partition in
# Docker volume gbos-port-work (/work/vendor).
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
OUT=${1:-$ROOT/framework/base/runtime/vulkan}
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)

docker run --rm --platform linux/amd64 \
  -v gbos-swsr:/w \
  -v gbos-port-work:/work:ro \
  -v "$HERE":/h:ro \
  -v "$OUT":/out \
  gbos-nvkbuild2 bash --noprofile --norc /h/inner_build.sh
