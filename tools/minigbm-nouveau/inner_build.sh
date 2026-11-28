#!/usr/bin/env bash
set -eo pipefail

NDK=/w/android-ndk-r30
SYS=/w/sys-nvk2
TC=$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin
API=35
SDK=37
V=/work/vendor
W=/w/minigbm-work
mkdir -p "$W"

[ -f "$V/lib64/libminigbm_gralloc.so" ] || { echo "Missing $V/lib64/libminigbm_gralloc.so in gbos-port-work" >&2; exit 1; }
[ -f "$SYS/lib/libdrm.a" ] || { echo "Missing $SYS/lib/libdrm.a (run tools/nvk-android/build.sh first)" >&2; exit 1; }

MINIGBM_REV=ce79bbee67b3e2ea7abb110e1415e9ceceaa6471
MINIGBM_CORE_REV=545d2487e38192a2ce25040897ced877cf6b4f53
MINIGBM_LOGGING_REV=d35ba620451b28512f46ebb5421f783fd77968d5
MINIGBM_LIBHARDWARE_REV=97ee3e33ec5ba48c0eca8341ed377ac4497a0678
MINIGBM_NATIVE_REV=ae266dcb706d083868578cfedce381ef44488a07
MINIGBM_DMABUFHEAP_REV=09fe72b6ce0feead1b97c2859979b125f815d9b0
MINIGBM_LIBBASE_REV=fef4173e19d97cd4b4fc09a06bccbf800d0d3937
HI=0162af698935100a590b7359581ac8b1b80693e5

G=https://android.googlesource.com/platform
SD=$W/src-api37
mkdir -p "$SD"
get_sparse() {
  local name="$1" dest="$SD/$1" repo="$G/$2" rev="$3" rname="$2"
  shift 3
  [ -d "$dest" ] && return 0
  echo "   fetching $name ($rname @ ${rev:0:10})..."
  rm -rf "$dest.tmp"
  git init -q "$dest.tmp"
  git -C "$dest.tmp" remote add origin "$repo"
  if [ $# -gt 0 ]; then
    git -C "$dest.tmp" config core.sparseCheckout true
    for p in "$@"; do echo "/$p/" >> "$dest.tmp/.git/info/sparse-checkout"; done
  fi
  git -C "$dest.tmp" fetch -q --depth 1 --filter=blob:none origin "$rev"
  git -C "$dest.tmp" checkout -q FETCH_HEAD
  mv "$dest.tmp" "$dest"
}

get_sparse minigbm external/minigbm "$MINIGBM_REV"
get_sparse core system/core "$MINIGBM_CORE_REV" libcutils/include libsystem/include libsync/include
get_sparse logging system/logging "$MINIGBM_LOGGING_REV" liblog/include
get_sparse hardware hardware/libhardware "$MINIGBM_LIBHARDWARE_REV" include_all
get_sparse native frameworks/native "$MINIGBM_NATIVE_REV" libs/nativewindow/include libs/nativebase/include libs/arect/include libs/binder/ndk/include_cpp libs/binder/ndk/include_ndk
get_sparse dmabufheap system/memory/libdmabufheap "$MINIGBM_DMABUFHEAP_REV" include
get_sparse libbase system/libbase "$MINIGBM_LIBBASE_REV" include
get_sparse interfaces hardware/interfaces "$HI" graphics/common/aidl/aidl_api/android.hardware.graphics.common/7 common/aidl/aidl_api/android.hardware.common/2

if [ ! -x "$W/bt/aidl" ]; then
  echo "   fetching Android SDK build-tools r36 (aidl)..."
  curl -fsSL --retry 5 -o "$W/bt.zip" https://dl.google.com/android/repository/build-tools_r36_linux.zip
  rm -rf "$W/bt.tmp" "$W/bt"
  unzip -q "$W/bt.zip" -d "$W/bt.tmp"
  rm -f "$W/bt.zip"
  mv "$W/bt.tmp"/* "$W/bt"
  rmdir "$W/bt.tmp"
fi

B=$W/build
rm -rf "$B"
mkdir -p "$B/gen" "$B/link" "$B/cxx" "$W/out"

AIDL_HC2=$SD/interfaces/common/aidl/aidl_api/android.hardware.common/2
AIDL_GC7=$SD/interfaces/graphics/common/aidl/aidl_api/android.hardware.graphics.common/7
[ -d "$AIDL_GC7" ] || AIDL_GC7=$SD/interfaces/graphics/common/aidl/aidl_api/android.hardware.graphics.common/7
"$W/bt/aidl" --lang=ndk --structured --stability=vintf --version=2 --hash="$(tail -1 "$AIDL_HC2/.hash")" \
  -I "$AIDL_HC2" -I "$AIDL_GC7" -h "$B/gen" -o "$B/gen/src" $(find "$AIDL_HC2" -name '*.aidl')
"$W/bt/aidl" --lang=ndk --structured --stability=vintf --version=7 --hash="$(tail -1 "$AIDL_GC7/.hash")" \
  -I "$AIDL_HC2" -I "$AIDL_GC7" -h "$B/gen" -o "$B/gen/src" $(find "$AIDL_GC7" -name '*.aidl')

cp -r "$SD/minigbm" "$B/minigbm"
python3 - "$B/minigbm/dumb_driver.c" <<'PYEOF'
import sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
anchor = "INIT_DUMB_DRIVER(nouveau)"
assert s.count(anchor) == 1, f"anchor count={s.count(anchor)}"
repl = r"""/*
 * Native nouveau backend for TapeOS (Kepler / Maxwell GM204 / Pascal / Turing / Ampere / Ada):
 * - Allocates GPU render/texture/scanout buffers as native NVIDIA 2D Block-Linear
 *   (DRM_FORMAT_MOD_NVIDIA_BLOCK_LINEAR_2D) in pure dedicated VRAM (zero linear_tiled_shadows
 *   blits in NVK, full 2D GOB cache locality, zero-copy dispnv50 KMS scanout, zero BAR1/GART thrash).
 * - Allocates CPU-mapped (BO_USE_SW_MASK), cursor, camera, and video buffers as DRM_FORMAT_MOD_LINEAR.
 * - Implements bo_compute_metadata + bo_create_from_metadata so BO_USE_TEST_ALLOC
 *   (AHardwareBuffer_isSupported / vk_ahb_probe_format) succeeds without allocating VRAM.
 */
#include <errno.h>
#include <sys/mman.h>
#include <xf86drm.h>
#include <drm_fourcc.h>
#include <nouveau_drm.h>

#ifndef DRM_FORMAT_MOD_NVIDIA_BLOCK_LINEAR_2D
#define DRM_FORMAT_MOD_NVIDIA_BLOCK_LINEAR_2D(c, s, g, k, h) \
	fourcc_mod_code(NVIDIA, (0x10ULL | ((h) & 0xf) | (((k) & 0xff) << 12) | \
				 (((g) & 0x3) << 20) | (((s) & 0x1) << 22) | \
				 ((((s) & 0x6) >> 1) << 26) | (((c) & 0x7) << 23)))
#endif

static const uint32_t nouveau_scanout_render_formats[] = {
	DRM_FORMAT_ARGB8888, DRM_FORMAT_XRGB8888,
	DRM_FORMAT_ABGR8888, DRM_FORMAT_XBGR8888,
	DRM_FORMAT_RGB565,
};

static const uint32_t nouveau_render_formats[] = {
	DRM_FORMAT_ABGR2101010, DRM_FORMAT_XBGR2101010,
	DRM_FORMAT_ARGB2101010, DRM_FORMAT_XRGB2101010,
	DRM_FORMAT_ABGR16161616F,
	DRM_FORMAT_R16, DRM_FORMAT_GR1616,
};

static const uint32_t nouveau_texture_formats[] = {
	DRM_FORMAT_R8, DRM_FORMAT_NV12, DRM_FORMAT_NV21,
	DRM_FORMAT_YVU420, DRM_FORMAT_YVU420_ANDROID, DRM_FORMAT_P010,
};

static int nouveau_init(struct driver *drv)
{
	struct drm_nouveau_getparam gp = { .param = NOUVEAU_GETPARAM_CHIPSET_ID };
	uint64_t chipset = 0;

	if (drmCommandWriteRead(drv->fd, DRM_NOUVEAU_GETPARAM, &gp, sizeof(gp)) == 0)
		chipset = gp.value;
	drv->priv = (void *)(uintptr_t)chipset;

	drv_add_combinations(drv, nouveau_scanout_render_formats,
			     ARRAY_SIZE(nouveau_scanout_render_formats), &LINEAR_METADATA,
			     BO_USE_RENDER_MASK | BO_USE_SCANOUT | BO_USE_CURSOR);
	drv_add_combinations(drv, nouveau_render_formats,
			     ARRAY_SIZE(nouveau_render_formats), &LINEAR_METADATA,
			     BO_USE_RENDER_MASK);
	drv_add_combinations(drv, nouveau_texture_formats,
			     ARRAY_SIZE(nouveau_texture_formats), &LINEAR_METADATA,
			     BO_USE_TEXTURE_MASK);
	drv_add_combination(drv, DRM_FORMAT_BGR888, &LINEAR_METADATA, BO_USE_SW_MASK);

	drv_modify_combination(drv, DRM_FORMAT_R8, &LINEAR_METADATA,
			       BO_USE_HW_VIDEO_ENCODER | BO_USE_HW_VIDEO_DECODER |
				   BO_USE_CAMERA_READ | BO_USE_CAMERA_WRITE |
				   BO_USE_GPU_DATA_BUFFER | BO_USE_SENSOR_DIRECT_DATA);
	drv_modify_combination(drv, DRM_FORMAT_NV12, &LINEAR_METADATA,
			       BO_USE_HW_VIDEO_ENCODER | BO_USE_HW_VIDEO_DECODER |
				   BO_USE_CAMERA_READ | BO_USE_CAMERA_WRITE |
				   BO_USE_SCANOUT | BO_USE_RENDERING);
	drv_modify_combination(drv, DRM_FORMAT_NV21, &LINEAR_METADATA, BO_USE_HW_VIDEO_ENCODER);
	drv_modify_combination(drv, DRM_FORMAT_YVU420_ANDROID, &LINEAR_METADATA,
			       BO_USE_CAMERA_WRITE | BO_USE_SCANOUT);
	drv_modify_combination(drv, DRM_FORMAT_P010, &LINEAR_METADATA,
			       BO_USE_HW_VIDEO_DECODER | BO_USE_SCANOUT);

	return drv_modify_linear_combinations(drv);
}

static bool nouveau_format_bl_params(uint64_t chipset, uint32_t format,
				     uint8_t *gob_ver_out, uint8_t *pte_kind_out)
{
	switch (format) {
	case DRM_FORMAT_ABGR8888:
	case DRM_FORMAT_XBGR8888:
	case DRM_FORMAT_ARGB8888:
	case DRM_FORMAT_XRGB8888:
	case DRM_FORMAT_RGB565:
	case DRM_FORMAT_ABGR2101010:
	case DRM_FORMAT_XBGR2101010:
	case DRM_FORMAT_ARGB2101010:
	case DRM_FORMAT_XRGB2101010:
	case DRM_FORMAT_ABGR16161616F:
		break;
	default:
		return false;
	}

	if (chipset >= 0xc0 && chipset < 0x160) {
		/* Fermi, Kepler, Maxwell (incl. GTX 970 GM204 0x124), Pascal, Volta */
		*gob_ver_out = 0;
		*pte_kind_out = 0xfe;
		return true;
	}
	if (chipset >= 0x160 && chipset < 0x1b0) {
		/* Turing, Ampere, Ada */
		*gob_ver_out = 2;
		*pte_kind_out = 0x06;
		return true;
	}
	return false;
}

static uint32_t nouveau_choose_y_log2(uint32_t height)
{
	/* Match Mesa nil Tiling::choose + Tiling::clamp identically. */
	uint32_t h = height ? height : 1;
	uint32_t y_log2 = h >= 86 ? 4 :
			  h >= 43 ? 3 :
			  h >= 22 ? 2 :
			  h >= 11 ? 1 : 0;
	uint32_t gob_h = DIV_ROUND_UP(h, 8);
	uint32_t ceil_h = 0;

	while ((1u << ceil_h) < gob_h)
		ceil_h++;
	return y_log2 < ceil_h ? y_log2 : ceil_h;
}

static int nouveau_fill_bl_metadata(struct bo *bo, uint32_t width, uint32_t height,
				    uint32_t format, uint8_t gob_ver, uint8_t pte_kind,
				    uint32_t y_log2)
{
	uint32_t bpp = drv_stride_from_format(format, 1, 0);
	if (!bpp)
		return -EINVAL;

	uint32_t stride = ALIGN(width * bpp, 64);
	uint32_t aligned_h = ALIGN(height ? height : 1, 8u << y_log2);

	bo->meta.num_planes = 1;
	bo->meta.strides[0] = stride;
	bo->meta.offsets[0] = 0;
	bo->meta.sizes[0] = stride * aligned_h;
	bo->meta.total_size = bo->meta.sizes[0];
	bo->meta.tiling = ((uint32_t)pte_kind << 8) | (y_log2 << 4);
	bo->meta.format_modifier =
		DRM_FORMAT_MOD_NVIDIA_BLOCK_LINEAR_2D(0, 1, gob_ver, pte_kind, y_log2);
	return 0;
}

static int nouveau_bo_compute_metadata(struct bo *bo, uint32_t width, uint32_t height,
				       uint32_t format, uint64_t use_flags,
				       const uint64_t *modifiers, uint32_t count)
{
	const uint64_t chipset = (uint64_t)(uintptr_t)bo->drv->priv;
	const uint64_t force_linear_mask =
		BO_USE_LINEAR | BO_USE_SW_MASK | BO_USE_RENDERSCRIPT | BO_USE_CURSOR |
		BO_USE_CAMERA_READ | BO_USE_CAMERA_WRITE | BO_USE_HW_VIDEO_DECODER |
		BO_USE_HW_VIDEO_ENCODER | BO_USE_GPU_DATA_BUFFER | BO_USE_SENSOR_DIRECT_DATA |
		BO_USE_PROTECTED;
	uint8_t gob_ver = 0, pte_kind = 0;
	uint32_t y_log2 = nouveau_choose_y_log2(height);

	if (modifiers && count > 0) {
		if (nouveau_format_bl_params(chipset, format, &gob_ver, &pte_kind)) {
			uint64_t want_mod = DRM_FORMAT_MOD_NVIDIA_BLOCK_LINEAR_2D(
				0, 1, gob_ver, pte_kind, y_log2);
			if (drv_has_modifier(modifiers, count, want_mod)) {
				bo->meta.use_flags = BO_USE_SCANOUT | BO_USE_RENDERING;
				return nouveau_fill_bl_metadata(bo, width, height, format,
								gob_ver, pte_kind, y_log2);
			}
		}
		if (!drv_has_modifier(modifiers, count, DRM_FORMAT_MOD_LINEAR))
			return -EINVAL;
		use_flags = BO_USE_SCANOUT | BO_USE_RENDERING;
		bo->meta.use_flags = use_flags;
	} else if ((use_flags & BO_USE_RENDERING) &&
		   !(use_flags & force_linear_mask) &&
		   nouveau_format_bl_params(chipset, format, &gob_ver, &pte_kind)) {
		/* Only GPU-rendered buffers (render targets, swapchains, SurfaceFlinger targets)
		 * use GOB-swizzled 2D Block-Linear VRAM. Texture-only (BO_USE_TEXTURE without
		 * BO_USE_RENDERING) buffers stay DRM_FORMAT_MOD_LINEAR in mappable memory so CPU
		 * IMapper::lock() uploads (icons, glyphs, bitmaps) never write linear rows into
		 * GOB-swizzled tiles.
		 */
		return nouveau_fill_bl_metadata(bo, width, height, format,
						gob_ver, pte_kind, y_log2);
	}

	uint32_t h = format == DRM_FORMAT_YVU420_ANDROID ? height
							 : ALIGN(height, MESA_LLVMPIPE_TILE_SIZE);
	int ret = drv_bo_from_format(bo, ALIGN(drv_stride_from_format(format, width, 0), 256), 1,
				     h, format);
	if (ret)
		return ret;
	bo->meta.tiling = 0;
	bo->meta.format_modifier = DRM_FORMAT_MOD_LINEAR;
	return 0;
}

static int nouveau_bo_create_from_metadata(struct bo *bo)
{
	struct drm_nouveau_gem_new req = { 0 };
	int ret;

	req.info.size = ALIGN(bo->meta.total_size, 65536);
	req.align = 65536;

	if (bo->meta.format_modifier != DRM_FORMAT_MOD_LINEAR) {
		req.info.domain = NOUVEAU_GEM_DOMAIN_VRAM;
		req.info.tile_flags = bo->meta.tiling & 0xff00u;
		req.info.tile_mode = bo->meta.tiling & 0x00ffu;
	} else if (bo->meta.use_flags & BO_USE_SCANOUT) {
		req.info.domain = NOUVEAU_GEM_DOMAIN_VRAM | NOUVEAU_GEM_DOMAIN_MAPPABLE;
	} else if ((bo->meta.use_flags & BO_USE_SW_MASK) ||
		   !(bo->meta.use_flags & BO_USE_RENDERING)) {
		req.info.domain = NOUVEAU_GEM_DOMAIN_GART | NOUVEAU_GEM_DOMAIN_MAPPABLE;
	} else {
		req.info.domain = NOUVEAU_GEM_DOMAIN_VRAM | NOUVEAU_GEM_DOMAIN_MAPPABLE;
	}

	ret = drmCommandWriteRead(bo->drv->fd, DRM_NOUVEAU_GEM_NEW, &req, sizeof(req));
	if (ret && (req.info.domain & NOUVEAU_GEM_DOMAIN_VRAM)) {
		if (bo->meta.format_modifier != DRM_FORMAT_MOD_LINEAR)
			req.info.domain = NOUVEAU_GEM_DOMAIN_VRAM | NOUVEAU_GEM_DOMAIN_GART;
		else
			req.info.domain = NOUVEAU_GEM_DOMAIN_GART | NOUVEAU_GEM_DOMAIN_MAPPABLE;
		ret = drmCommandWriteRead(bo->drv->fd, DRM_NOUVEAU_GEM_NEW, &req, sizeof(req));
	}
	if (ret) {
		drv_loge("DRM_NOUVEAU_GEM_NEW failed (%llu bytes, domain 0x%x, mod 0x%llx): %d\n",
			 (unsigned long long)req.info.size, req.info.domain,
			 (unsigned long long)bo->meta.format_modifier, ret);
		return ret;
	}
	bo->handle.u32 = req.info.handle;
	return 0;
}

static void *nouveau_bo_map(struct bo *bo, struct vma *vma, uint32_t map_flags)
{
	struct drm_nouveau_gem_info info = { .handle = bo->handle.u32 };

	if (bo->meta.format_modifier != DRM_FORMAT_MOD_LINEAR) {
		drv_loge("nouveau_bo_map refused raw CPU map of tiled BO (mod=0x%llx)\n",
			 (unsigned long long)bo->meta.format_modifier);
		return MAP_FAILED;
	}
	if (drmCommandWriteRead(bo->drv->fd, DRM_NOUVEAU_GEM_INFO, &info, sizeof(info))) {
		drv_loge("DRM_NOUVEAU_GEM_INFO failed: %d\n", errno);
		return MAP_FAILED;
	}
	vma->length = bo->meta.total_size;
	return mmap(NULL, vma->length, drv_get_prot(map_flags), MAP_SHARED, bo->drv->fd,
		    info.map_handle);
}

static int nouveau_bo_invalidate(struct bo *bo, struct mapping *mapping)
{
	struct drm_nouveau_gem_cpu_prep prep = { .handle = bo->handle.u32 };

	if (mapping->vma->map_flags & BO_MAP_WRITE)
		prep.flags = NOUVEAU_GEM_CPU_PREP_WRITE;
	return drmCommandWrite(bo->drv->fd, DRM_NOUVEAU_GEM_CPU_PREP, &prep, sizeof(prep));
}

const struct backend backend_nouveau = {
	.name = "nouveau",
	.init = nouveau_init,
	.bo_compute_metadata = nouveau_bo_compute_metadata,
	.bo_create_from_metadata = nouveau_bo_create_from_metadata,
	.bo_destroy = drv_gem_bo_destroy,
	.bo_import = drv_prime_bo_import,
	.bo_export = drv_prime_bo_export,
	.bo_map = nouveau_bo_map,
	.bo_unmap = drv_bo_munmap,
	.bo_invalidate = nouveau_bo_invalidate,
	.resolve_format_and_use_flags = drv_resolve_format_and_use_flags_helper,
};"""
open(p, "w", encoding="utf-8").write(s.replace(anchor, repl, 1))
print("patched:", p)
PYEOF

sed 's/_LIBCPP_ABI_NAMESPACE __ndk1/_LIBCPP_ABI_NAMESPACE __1/' \
  "$NDK/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/include/c++/v1/__config_site" > "$B/cxx/__config_site"
for l in libc++ libcutils libdmabufheap; do ln -s "$V/lib64/$l.so" "$B/link/$l.so"; done
echo 'int sync_wait(int fd, int timeout) { return fd + timeout; }' | \
  "$TC/x86_64-linux-android$API-clang" -shared -x c - -o "$B/link/libsync.so" -Wl,-soname,libsync.so

M=$B/minigbm
INC="-I$M -I$M/external -I$SD/core/libcutils/include -I$SD/core/libsystem/include -I$SD/core/libsync/include
  -I$SD/logging/liblog/include -I$SD/hardware/include_all -I$SD/native/libs/nativewindow/include
  -I$SD/native/libs/nativebase/include -I$SD/native/libs/arect/include -I$SD/dmabufheap/include -I$B/gen
  -I$SD/native/libs/binder/ndk/include_cpp -I$SD/native/libs/binder/ndk/include_ndk -I$SD/libbase/include
  -I$SYS/include -I$SYS/include/libdrm"
DEF="-DDRV_I915 -DDRV_XE -DHAS_DMABUF_SYSTEM_HEAP -DANDROID_API_LEVEL=$SDK -D_GNU_SOURCE=1
  -D_FILE_OFFSET_BITS=64 -D__ANDROID_VNDK__ -D__ANDROID_VENDOR__"
CFL="-O2 -fPIC -Wall -Wno-unused-parameter -Wno-sign-compare -Wno-unused-function -Wno-invalid-offsetof"
CORE="amdgpu backend_mock dma_heap drv drv_array_helpers drv_helpers dumb_driver i915 mediatek msm
  rockchip vc4 virtgpu virtgpu_cross_domain virtgpu_virgl xe"

cc()  { "$TC/x86_64-linux-android$API-clang" $CFL $DEF $INC -std=gnu11 -c "$1" -o "$2"; }
cxx() { "$TC/x86_64-linux-android$API-clang++" $CFL $DEF -isystem "$B/cxx" $INC -std=c++20 -fvisibility-inlines-hidden -c "$1" -o "$2"; }

for f in $CORE gbm gbm_helpers minigbm_helpers; do cc "$M/$f.c" "$B/$f.o"; done
for f in cros_gralloc_buffer cros_gralloc_driver cros_gralloc_helpers; do cxx "$M/cros_gralloc/$f.cc" "$B/$f.o"; done
core=$(for f in $CORE; do echo "$B/$f.o"; done)

ld() {
  local so=$1; shift
  "$TC/x86_64-linux-android$API-clang++" -shared -nostdlib++ -Wl,-soname,$so -Wl,--as-needed \
    -o "$W/out/$so" "$@" "$SYS/lib/libdrm.a" -L"$B/link" -lc++ -lcutils -llog
}
ld libminigbm_gralloc.so $core "$B"/cros_gralloc_*.o -ldmabufheap -lsync -lnativewindow
ld libgbm.so $core "$B/gbm.o" "$B/gbm_helpers.o" "$B/minigbm_helpers.o"
"$TC/llvm-strip" --strip-unneeded "$W"/out/*.so

echo "=== Running Moonstone vendor ABI gate ==="
syms() { nm -D "$@" 2>/dev/null | awk '{print $NF}' | sed 's/@.*//' | sort -u; }
for so in libminigbm_gralloc.so libgbm.so; do
  users=$(grep -rlaF "$so" "$V/bin" "$V/lib64" | while read -r f; do
            readelf -dW "$f" 2>/dev/null | grep -qF "[$so]" && echo "$f"; done || true)
  need=$(for f in $users; do syms --undefined-only "$f"; done | sort -u | comm -12 - <(syms --defined-only "$V/lib64/$so"))
  miss=$(comm -23 <(echo "$need") <(syms --defined-only "$W/out/$so"))
  [ -z "$miss" ] || { echo "$so: MISSING SYMBOLS:" >&2; echo "$miss" | head -20 >&2; exit 1; }
  echo "   $so: $(echo "$need" | grep -c .) symbols used by $(echo "$users" | grep -c .) Moonstone binaries, ALL PRESENT"
done

cp "$W/out/libminigbm_gralloc.so" /out/libminigbm_gralloc.nouveau.so
cp "$W/out/libgbm.so" /out/libgbm.nouveau.so
ls -lh /out/libminigbm_gralloc.nouveau.so /out/libgbm.nouveau.so
sha256sum /out/libminigbm_gralloc.nouveau.so /out/libgbm.nouveau.so
