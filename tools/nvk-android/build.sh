#!/bin/sh
# Build Mesa's NVIDIA Vulkan driver (NVK) as an Android vendor Vulkan HAL ("vulkan.nvk.so", x86_64)
# for NVIDIA Kepler / Maxwell / Pascal / Turing / Ampere / Ada / Blackwell GPUs (including GTX 970 GM204).
# Also compiles tapeos_lid_open (static uinput SW_LID=0 helper for desktop PCs without an ACPI lid switch).
#
#   tools/nvk-android/build.sh [OUT_DIR]
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
OUT=${1:-$ROOT/framework/base/runtime/vulkan}
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)

if ! docker image inspect gbos-nvkbuild2:latest >/dev/null 2>&1; then
  echo ">>> Building gbos-nvkbuild2 container image (adding LLVM/CLC/SPIRV/cbindgen dev packages)..."
  docker build --platform linux/amd64 -t gbos-nvkbuild2 - <<'DOCKERFILE'
FROM gbos-nvkbuild:latest
RUN apt-get update -qq && \
    SPVT=spirv-tools; apt-cache show spirv-tools-dev >/dev/null 2>&1 && SPVT="spirv-tools spirv-tools-dev" || true; \
    apt-get install -y -qq --no-install-recommends \
      llvm-19-dev libclang-19-dev libclang-cpp19-dev libclc-19-dev libllvmspirvlib-19-dev \
      $SPVT cbindgen libdrm-dev libexpat1-dev zlib1g-dev libelf-dev libzstd-dev \
      autoconf automake libtool pkgconf && \
    rm -rf /var/lib/apt/lists/*
WORKDIR /w
DOCKERFILE
fi

docker volume create gbos-swsr >/dev/null

docker run --rm --platform linux/amd64 \
  -v gbos-swsr:/w \
  -v "$HERE":/h:ro \
  -v "$ROOT/tools/lid-open":/lid:ro \
  -v "$OUT":/out \
  -v "$ROOT/usb":/usbout \
  gbos-nvkbuild2 bash -ec '
  export CARGO_HOME=/w/cargo
  export PATH="/w/cargo/bin:/root/.cargo/bin:$PATH"
  cd /w
  NDK=/w/android-ndk-r30
  TC=$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin
  SDK=35

  if [ ! -x /w/cargo/bin/cbindgen ]; then
    echo ">>> Installing cbindgen 0.29.0 into /w/cargo/bin..."
    cargo install -q --locked --version 0.29.0 cbindgen
  fi

  echo ">>> [0/4] Building static tapeos_lid_open helper..."
  "$TC/x86_64-linux-android$SDK-clang" -O2 -static -Wall -Wextra /lid/lid_open.c -o /usbout/tapeos_lid_open
  "$TC/llvm-strip" --strip-unneeded /usbout/tapeos_lid_open
  chmod 0755 /usbout/tapeos_lid_open
  ls -lh /usbout/tapeos_lid_open

  MESA_TAG=b888682cba909c477f405e377cee881ca68e289d
  DRM_TAG=libdrm-2.4.133

  echo ">>> [1/4] Preparing Mesa ($MESA_TAG) + NVK Android patches..."
  git -C /w/mesa checkout -q -f $MESA_TAG
  git -C /w/mesa clean -fdx -e subprojects
  (cd /w/mesa && python3 /h/patch_mesa_nvk.py)

  if [ ! -x /w/host-tools/bin/mesa_clc ] || [ ! -x /w/host-tools/bin/vtn_bindgen2 ]; then
    echo ">>> [2/4] Building host mesa_clc + vtn_bindgen2..."
    rm -rf /w/mesa-host
    LLVM_CONFIG=/usr/bin/llvm-config-19 CC=clang-19 CXX=clang++-19 \
      meson setup /w/mesa-host /w/mesa --prefix=/w/host-tools --buildtype=release \
      -Dgallium-drivers= -Dvulkan-drivers= -Dplatforms= -Dglx=disabled -Degl=disabled -Dgbm=disabled \
      -Dopengl=false -Dgles1=disabled -Dgles2=disabled -Dllvm=enabled -Dshared-llvm=enabled \
      -Dmesa-clc=enabled -Dinstall-mesa-clc=true \
      -Dprecomp-compiler=enabled -Dinstall-precomp-compiler=true \
      -Dvalgrind=disabled -Dlibunwind=disabled -Dzstd=disabled -Dbuild-tests=false \
      >/w/nvk-host-setup.log 2>&1 || { tail -80 /w/nvk-host-setup.log; exit 1; }
    ninja -C /w/mesa-host -j"$(nproc)" >/w/nvk-host-build.log 2>&1 || { tail -80 /w/nvk-host-build.log; exit 1; }
    meson install -C /w/mesa-host --no-rebuild >/dev/null
  else
    echo ">>> [2/4] Reusing cached host mesa_clc + vtn_bindgen2 in /w/host-tools/bin"
  fi
  export PATH="/w/host-tools/bin:$PATH"
  which mesa_clc vtn_bindgen2 cbindgen bindgen rustc

  echo ">>> [3/4] Building static libdrm (nouveau) + static libelf-0.8.13 for Android x86_64..."
  SYS=/w/sys-nvk2
  mkdir -p "$SYS/lib/pkgconfig"

  cat > /w/cross-nvk2.txt <<EOF
[binaries]
ar = "$TC/llvm-ar"
c = ["$TC/x86_64-linux-android$SDK-clang", "-fno-exceptions", "-fno-unwind-tables", "-fno-asynchronous-unwind-tables"]
cpp = ["$TC/x86_64-linux-android$SDK-clang++", "-fno-exceptions", "-fno-unwind-tables", "-fno-asynchronous-unwind-tables", "-static-libstdc++"]
rust = ["/root/.cargo/bin/rustc", "--target", "x86_64-linux-android", "-C", "panic=abort"]
c_ld = "lld"
cpp_ld = "lld"
strip = "$TC/llvm-strip"
pkg-config = ["env", "PKG_CONFIG_LIBDIR=$SYS/lib/pkgconfig", "/usr/bin/pkgconf"]
[properties]
needs_exe_wrapper = true
bindgen_clang_arguments = ["--target=x86_64-linux-android$SDK", "--sysroot=$NDK/toolchains/llvm/prebuilt/linux-x86_64/sysroot", "-I/w/aosp/libhardware/include", "-I/w/aosp/libhardware/include_all", "-I/w/aosp/core/libcutils/include", "-I/w/aosp/core/libsync/include", "-I/w/aosp/core/libsystem/include", "-I/w/aosp/core/libutils/include", "-I/w/aosp/core/liblog/include", "-I/w/aosp/core/libvndksupport/include", "-I/w/aosp/native/libs/nativewindow/include", "-I/w/aosp/native/libs/arect/include", "-I/w/aosp/native/vulkan/include", "-I$SYS/include", "-I$SYS/include/libdrm"]
[host_machine]
system = "android"
cpu_family = "x86_64"
cpu = "x86_64"
endian = "little"
EOF
  tr "\042" "\047" < /w/cross-nvk2.txt > /w/cross-nvk2.tmp && mv /w/cross-nvk2.tmp /w/cross-nvk2.txt

  if [ ! -f "$SYS/lib/libdrm_nouveau.a" ]; then
    git -C /w/drm checkout -q -f $DRM_TAG
    git -C /w/drm clean -fdx
    rm -rf /w/drm-nvk2
    meson setup /w/drm-nvk2 /w/drm --cross-file /w/cross-nvk2.txt --prefix="$SYS" --libdir=lib --default-library=static \
      -Dintel=disabled -Dradeon=disabled -Damdgpu=enabled -Dnouveau=enabled \
      -Dvmwgfx=disabled -Dfreedreno=disabled -Dvc4=disabled -Detnaviv=disabled -Dexynos=disabled -Domap=disabled -Dtegra=disabled \
      -Dudev=false -Dcairo-tests=disabled -Dvalgrind=disabled -Dtests=false -Dman-pages=disabled -Dinstall-test-programs=false \
      >/w/nvk2-drm-setup.log 2>&1 || { tail -50 /w/nvk2-drm-setup.log; exit 1; }
    ninja -C /w/drm-nvk2 install >/w/nvk2-drm-build.log 2>&1 || { tail -50 /w/nvk2-drm-build.log; exit 1; }
  fi

  LIBELF=libelf-0.8.13
  if [ ! -f "$SYS/lib/libelf.a" ]; then
    [ -f "/w/$LIBELF.tar.gz" ] || curl -fsSL --retry 5 -o "/w/$LIBELF.tar.gz" "https://fossies.org/linux/misc/old/$LIBELF.tar.gz"
    echo "4136d7b4c04df68b686570afa26988ac  /w/$LIBELF.tar.gz" | md5sum -c -
    rm -rf "/w/$LIBELF"
    tar -xzf "/w/$LIBELF.tar.gz" -C /w
    (
      cd "/w/$LIBELF"
      autoreconf -fi >/dev/null 2>&1
      CC="$TC/x86_64-linux-android$SDK-clang" AR="$TC/llvm-ar" RANLIB="$TC/llvm-ranlib" \
        ./configure -q --host=x86_64-linux-gnu --disable-nls --disable-shared --prefix="$SYS" --libdir="$SYS/lib"
      make -s -j"$(nproc)"
      make -s install
    )
    cat > "$SYS/lib/pkgconfig/libelf.pc" <<PCEOF
prefix=$SYS
exec_prefix=\${prefix}
libdir=\${prefix}/lib
includedir=\${prefix}/include

Name: libelf
Description: ELF object file access library
Version: 0.8.13
Libs: -L\${libdir} -lelf
Cflags: -I\${includedir} -I\${includedir}/libelf
PCEOF
  fi

  echo ">>> [4/4] Cross-compiling Mesa NVK (libvulkan_nouveau.so) for Android x86_64..."
  A=/w/aosp
  INC="$A/libhardware/include:$A/libhardware/include_all:$A/core/libcutils/include:$A/core/libsync/include:$A/core/libsystem/include:$A/core/libutils/include:$A/core/liblog/include:$A/core/libvndksupport/include:$A/native/libs/nativewindow/include:$A/native/libs/arect/include:$A/native/vulkan/include"
  export CPLUS_INCLUDE_PATH="$INC" C_INCLUDE_PATH="$INC"
  export PKG_CONFIG_PATH="$SYS/lib/pkgconfig" PKG_CONFIG_LIBDIR="$SYS/lib/pkgconfig"
  export LIBCLANG_PATH=/usr/lib/llvm-19/lib CLANG_PATH=/usr/bin/clang-19

  if [ "${CLEAN_NVK:-0}" = 1 ] || [ ! -f /w/mesa-nvk2/build.ninja ]; then
    rm -rf /w/mesa-nvk2
    meson setup /w/mesa-nvk2 /w/mesa --cross-file /w/cross-nvk2.txt --prefix=/w/mesa-nvk2-out \
      --buildtype=release -Db_ndebug=true -Dstrip=true \
      -Dc_args="-I$SYS/include -I$SYS/include/libdrm -I$SYS/include/libelf" \
      -Dcpp_args="-I$SYS/include -I$SYS/include/libdrm -I$SYS/include/libelf" \
      -Dc_link_args="-L$SYS/lib" -Dcpp_link_args="-L$SYS/lib" \
      -Dplatforms=android -Dandroid-stub=true -Dplatform-sdk-version=$SDK -Dandroid-libbacktrace=disabled -Dcpp_rtti=false \
      -Dvulkan-drivers=nouveau -Dgallium-drivers= \
      -Dmesa-clc=system -Dprecomp-compiler=system -Dllvm=disabled \
      -Dopengl=false -Dgles1=disabled -Dgles2=disabled -Degl=disabled -Dgbm=disabled -Dglx=disabled \
      -Dglvnd=disabled -Dvalgrind=disabled -Dlibunwind=disabled -Dlmsensors=disabled \
      -Dshader-cache=enabled -Dbuild-tests=false -Dvulkan-layers= \
      -Dvideo-codecs= -Dgallium-va=disabled -Dxlib-lease=disabled -Dzstd=disabled -Dperfetto=false \
      -Dmicrosoft-clc=disabled -Dintel-rt=disabled -Dteflon=false -Dgallium-rusticl=false -Dtools= \
      --force-fallback-for=expat,zlib -Dexpat:default_library=static -Dzlib:default_library=static \
      >/w/nvk2-mesa-setup.log 2>&1 || { tail -80 /w/nvk2-mesa-setup.log; exit 1; }
  fi

  ninja -C /w/mesa-nvk2 -j"$(nproc)" >/w/nvk2-mesa-build.log 2>&1 || { tail -100 /w/nvk2-mesa-build.log; exit 1; }

  F=$(find /w/mesa-nvk2 -name "libvulkan_nouveau.so" | head -n 1)
  [ -n "$F" ] || { echo "libvulkan_nouveau.so not produced!" >&2; exit 1; }
  "$TC/llvm-strip" --strip-unneeded -o /out/vulkan.nvk.so "$F"
  ls -lh /out/vulkan.nvk.so
  sha256sum /out/vulkan.nvk.so
  echo "=== NEEDED shared libraries of vulkan.nvk.so ==="
  readelf -d /out/vulkan.nvk.so | grep NEEDED
  echo "=== Exported HAL symbol check ==="
  nm -D /out/vulkan.nvk.so | grep -E "HMI|vk_icd" || true
'
