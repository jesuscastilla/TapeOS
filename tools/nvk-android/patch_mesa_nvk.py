#!/usr/bin/env python3
"""Patch Mesa for Android NVK (NVIDIA Kepler/Maxwell/Pascal/Turing/Ampere/Ada/Blackwell).
Run from the Mesa source root; idempotent.

1. VK_ANDROID_external_memory_android_hardware_buffer + VK_ANDROID_native_buffer
   swapchain alias (ANDROID_BUFFER_NATIVE_ALIAS / VkImageSwapchainCreateInfoKHR)
   for NVK using Mesa's common vk_android helpers (required by Google's ANGLE,
   BootAnimation, HWUI RenderThread, SurfaceFlinger, SystemUI, and Chrome on Android 17).
2. Direct cros_gralloc_handle (magic 0xABCDDCBA) layout reader in u_gralloc_cros_api
   and u_gralloc_fallback so buffers imported via IMapper5 or in sandboxed processes
   always resolve exact DRM fourcc, DRM_FORMAT_MOD_LINEAR, offsets, and strides.
3. Expose 2 queues in NVK's graphics queue family (Android 17 HWUI skiavk asserts
   queueCount >= 2; each NVK queue creates its own nouveau kernel context).
4. Support Android system property names > 31 chars in src/util/os_misc.c.
"""
import sys


def patch_once(path, old, new, marker=None):
    with open(path, "r", encoding="utf-8") as f:
        source = f.read()
    check = marker if marker is not None else new
    if check in source:
        print("already patched:", path)
        return
    cnt = source.count(old)
    if cnt != 1:
        sys.exit(f"{path}: anchor found {cnt} times:\n{old[:200]}")
    with open(path, "w", encoding="utf-8") as f:
        f.write(source.replace(old, new, 1))
    print("patched:", path)


# 1a. src/nouveau/vulkan/nvk_buffer.c
patch_once(
    "src/nouveau/vulkan/nvk_buffer.c",
    '#include "nvk_queue.h"\n#include "nvkmd/nvkmd.h"\n',
    '#include "nvk_queue.h"\n#include "nvkmd/nvkmd.h"\n#include "vk_android.h"\n',
    '#include "vk_android.h"',
)
patch_once(
    "src/nouveau/vulkan/nvk_buffer.c",
    """   switch (pExternalBufferInfo->handleType) {
   case VK_EXTERNAL_MEMORY_HANDLE_TYPE_OPAQUE_FD_BIT:""",
    """   switch (pExternalBufferInfo->handleType) {
#if defined(VK_USE_PLATFORM_ANDROID_KHR) && ANDROID_API_LEVEL >= 26
   case VK_EXTERNAL_MEMORY_HANDLE_TYPE_ANDROID_HARDWARE_BUFFER_BIT_ANDROID:
      vk_android_get_ahb_buffer_properties(physicalDevice, pExternalBufferInfo,
                                           pExternalBufferProperties);
      return;
#endif
   case VK_EXTERNAL_MEMORY_HANDLE_TYPE_OPAQUE_FD_BIT:""",
    "vk_android_get_ahb_buffer_properties",
)

# 1b. src/nouveau/vulkan/nvk_device_memory.c + nvk_device_memory.h (track imported DMA-BUF fd)
patch_once(
    "src/nouveau/vulkan/nvk_device_memory.h",
    """struct nvk_device_memory {
   struct vk_device_memory vk;

   struct nvk_image *dedicated_image;

   struct nvkmd_mem *mem;
};""",
    """struct nvk_device_memory {
   struct vk_device_memory vk;

   struct nvk_image *dedicated_image;

   struct nvkmd_mem *mem;
   int android_dmabuf_fd;
};""",
    "int android_dmabuf_fd;",
)
patch_once(
    "src/nouveau/vulkan/nvk_device_memory.c",
    '#include "util/u_atomic.h"\n\n#include <inttypes.h>',
    '#include "util/u_atomic.h"\n\n#if defined(VK_USE_PLATFORM_ANDROID_KHR) && ANDROID_API_LEVEL >= 26\n#include "vndk/hardware_buffer.h"\n#endif\n\n#include <fcntl.h>\n#include <inttypes.h>\n#include <unistd.h>',
    "vndk/hardware_buffer.h",
)
patch_once(
    "src/nouveau/vulkan/nvk_device_memory.c",
    """   if (fd_info != NULL)
      handle_types |= fd_info->handleType;

   const bool not_shared = handle_types == 0;""",
    """   mem->android_dmabuf_fd = -1;

   if (fd_info != NULL)
      handle_types |= fd_info->handleType;

   int import_fd = fd_info && fd_info->handleType ? fd_info->fd : -1;
   bool ahb = false;
#if defined(VK_USE_PLATFORM_ANDROID_KHR) && ANDROID_API_LEVEL >= 26
   if (mem->vk.ahardware_buffer) {
      const native_handle_t *handle =
         AHardwareBuffer_getNativeHandle(mem->vk.ahardware_buffer);
      import_fd = handle->data[0]; /* owned by the AHB, not closed below */
      ahb = true;
      handle_types |= VK_EXTERNAL_MEMORY_HANDLE_TYPE_ANDROID_HARDWARE_BUFFER_BIT_ANDROID;
   }
#endif

   const bool not_shared = handle_types == 0;""",
    "AHardwareBuffer_getNativeHandle(mem->vk.ahardware_buffer)",
)
patch_once(
    "src/nouveau/vulkan/nvk_device_memory.c",
    """      if (image->vk.tiling == VK_IMAGE_TILING_DRM_FORMAT_MODIFIER_EXT &&
          image->vk.drm_format_mod != DRM_FORMAT_MOD_LINEAR) {""",
    """      if (!ahb && image->vk.tiling == VK_IMAGE_TILING_DRM_FORMAT_MODIFIER_EXT &&
          image->vk.drm_format_mod != DRM_FORMAT_MOD_LINEAR) {""",
)
patch_once(
    "src/nouveau/vulkan/nvk_device_memory.c",
    """   const bool is_import = fd_info && fd_info->handleType;
   if (is_import) {
      assert(fd_info->handleType ==
               VK_EXTERNAL_MEMORY_HANDLE_TYPE_OPAQUE_FD_BIT ||
             fd_info->handleType ==
               VK_EXTERNAL_MEMORY_HANDLE_TYPE_DMA_BUF_BIT_EXT);

      result = nvkmd_dev_import_dma_buf(dev->nvkmd, &dev->vk.base,
                                        fd_info->fd, &mem->mem);""",
    """   const bool is_import = import_fd >= 0;
   if (is_import) {
      result = nvkmd_dev_import_dma_buf(dev->nvkmd, &dev->vk.base,
                                        import_fd, &mem->mem);
      if (result == VK_SUCCESS)
         mem->android_dmabuf_fd = fcntl(import_fd, F_DUPFD_CLOEXEC, 0);""",
)
patch_once(
    "src/nouveau/vulkan/nvk_device_memory.c",
    """   if (fd_info && fd_info->handleType) {
      /* From the Vulkan spec:""",
    """   if (is_import && !ahb) {
      /* From the Vulkan spec:""",
)
patch_once(
    "src/nouveau/vulkan/nvk_device_memory.c",
    """fail_mem:
   nvkmd_mem_unref(mem->mem);
fail_alloc:""",
    """fail_mem:
   if (mem->android_dmabuf_fd >= 0)
      close(mem->android_dmabuf_fd);
   nvkmd_mem_unref(mem->mem);
fail_alloc:""",
    "fail_mem:\n   if (mem->android_dmabuf_fd >= 0)",
)
patch_once(
    "src/nouveau/vulkan/nvk_device_memory.c",
    """   p_atomic_add(&heap->used, -((int64_t)mem->mem->size_B));

   nvkmd_mem_unref(mem->mem);""",
    """   p_atomic_add(&heap->used, -((int64_t)mem->mem->size_B));

   if (mem->android_dmabuf_fd >= 0)
      close(mem->android_dmabuf_fd);
   nvkmd_mem_unref(mem->mem);""",
    "p_atomic_add(&heap->used, -((int64_t)mem->mem->size_B));\n\n   if (mem->android_dmabuf_fd >= 0)",
)

# 1c. src/nouveau/vulkan/nvk_image.c
patch_once(
    "src/nouveau/vulkan/nvk_image.c",
    """#include "clc597.h"
#include "clcd97.h"

static bool
nvk_use_separate_zs(""",
    """#include "clc597.h"
#include "clcd97.h"

#if defined(VK_USE_PLATFORM_ANDROID_KHR) && ANDROID_API_LEVEL >= 26
static const VkExternalMemoryProperties nvk_ahb_mem_props = {
   .externalMemoryFeatures =
      VK_EXTERNAL_MEMORY_FEATURE_DEDICATED_ONLY_BIT |
      VK_EXTERNAL_MEMORY_FEATURE_EXPORTABLE_BIT |
      VK_EXTERNAL_MEMORY_FEATURE_IMPORTABLE_BIT,
   .exportFromImportedHandleTypes =
      VK_EXTERNAL_MEMORY_HANDLE_TYPE_ANDROID_HARDWARE_BUFFER_BIT_ANDROID,
   .compatibleHandleTypes =
      VK_EXTERNAL_MEMORY_HANDLE_TYPE_ANDROID_HARDWARE_BUFFER_BIT_ANDROID,
};
#endif

static bool
nvk_use_separate_zs(""",
    "nvk_ahb_mem_props =",
)
patch_once(
    "src/nouveau/vulkan/nvk_image.c",
    """         ext_mem_props = &nvk_dma_buf_mem_props;
         break;

      default:
         /* From the Vulkan 1.3.256 spec:""",
    """         ext_mem_props = &nvk_dma_buf_mem_props;
         break;

#if defined(VK_USE_PLATFORM_ANDROID_KHR) && ANDROID_API_LEVEL >= 26
      case VK_EXTERNAL_MEMORY_HANDLE_TYPE_ANDROID_HARDWARE_BUFFER_BIT_ANDROID: {
         VkResult result = vk_android_get_ahb_image_properties(
            physicalDevice, pImageFormatInfo, pImageFormatProperties);
         if (result != VK_SUCCESS)
            return result;
         ext_mem_props = &nvk_ahb_mem_props;
         break;
      }
#endif

      default:
         /* From the Vulkan 1.3.256 spec:""",
    "vk_android_get_ahb_image_properties",
)
patch_once(
    "src/nouveau/vulkan/nvk_image.c",
    """   if (image->vk.tiling == VK_IMAGE_TILING_DRM_FORMAT_MODIFIER_EXT)
      return false;""",
    """   if (image->vk.tiling == VK_IMAGE_TILING_DRM_FORMAT_MODIFIER_EXT)
      return false;

   if (vk_image_is_android_native_buffer((struct vk_image *)&image->vk) ||
       vk_image_is_android_native_buffer_alias((struct vk_image *)&image->vk) ||
       vk_image_is_android_hardware_buffer((struct vk_image *)&image->vk))
      return false;""",
    "vk_image_is_android_native_buffer_alias((struct vk_image *)&image->vk)",
)
patch_once(
    "src/nouveau/vulkan/nvk_image.c",
    """         assert(image->vk.drm_format_mod != DRM_FORMAT_MOD_INVALID);
      }

      if (image->vk.drm_format_mod == DRM_FORMAT_MOD_LINEAR) {
         for (uint8_t plane = 0; plane < image->plane_count; plane++) {
            VkFormat format = ycbcr_info ?
               ycbcr_info->planes[plane].format : image->vk.format;
            const uint8_t width_scale = ycbcr_info ?
               ycbcr_info->planes[plane].denominator_scales[0] : 1;
            const uint8_t height_scale = ycbcr_info ?
               ycbcr_info->planes[plane].denominator_scales[1] : 1;

            struct nil_image_init_info tiled_shadow_nil_info = {
               .dim = vk_image_type_to_nil_dim(image->vk.image_type),
               .format = nil_format(nvk_format_to_pipe_format(format)),
               .modifier = DRM_FORMAT_MOD_INVALID,
               .extent_px = {
                  .width = image->vk.extent.width / width_scale,
                  .height = image->vk.extent.height / height_scale,
                  .depth = image->vk.extent.depth,
                  .array_len = image->vk.array_layers,
               },
               .levels = image->vk.mip_levels,
               .samples = image->vk.samples,
               .usage = usage & ~NIL_IMAGE_USAGE_LINEAR_BIT,
            };

            bool ok = nil_image_init(&pdev->info,
                                     &image->linear_tiled_shadows[plane].nil,
                                     &tiled_shadow_nil_info);
            if (!ok)
               return vk_errorf(dev, VK_ERROR_UNKNOWN,
                                "Invalid image creation parameters");

            /* These are always allocated by the driver so the offset
             * doesn't matter.
             */
            image->linear_tiled_shadows[plane].plane_offset_B = 0;
            image->linear_tiled_shadows[plane].plane_align_B =
               MAX2(image->linear_tiled_shadows[plane].nil.align_B,
                    pdev->nvkmd->bind_align_B);
         }
      }
   }""",
    """         assert(image->vk.drm_format_mod != DRM_FORMAT_MOD_INVALID);
      }
   }

   /* Android swapchain images imported via VkNativeBufferANDROID (ANB) keep
    * image->vk.tiling == VK_IMAGE_TILING_OPTIMAL while setting
    * image->vk.drm_format_mod = DRM_FORMAT_MOD_LINEAR above. Initialize
    * linear_tiled_shadows for ALL linear images (DRM_FORMAT_MOD_LINEAR, ANB,
    * AHB, and VK_IMAGE_TILING_LINEAR) so rendering with a depth/stencil
    * attachment (e.g. ANGLE EGL window surfaces) never dereferences a zero
    * shadow GPU VA (0x0 PDE write fault).
    */
   if (image->vk.drm_format_mod == DRM_FORMAT_MOD_LINEAR ||
       (image->vk.tiling == VK_IMAGE_TILING_LINEAR && !image->separate_zs)) {
      for (uint8_t plane = 0; plane < image->plane_count; plane++) {
         VkFormat format = ycbcr_info ?
            ycbcr_info->planes[plane].format : image->vk.format;
         const uint8_t width_scale = ycbcr_info ?
            ycbcr_info->planes[plane].denominator_scales[0] : 1;
         const uint8_t height_scale = ycbcr_info ?
            ycbcr_info->planes[plane].denominator_scales[1] : 1;

         struct nil_image_init_info tiled_shadow_nil_info = {
            .dim = vk_image_type_to_nil_dim(image->vk.image_type),
            .format = nil_format(nvk_format_to_pipe_format(format)),
            .modifier = DRM_FORMAT_MOD_INVALID,
            .extent_px = {
               .width = image->vk.extent.width / width_scale,
               .height = image->vk.extent.height / height_scale,
               .depth = image->vk.extent.depth,
               .array_len = image->vk.array_layers,
            },
            .levels = image->vk.mip_levels,
            .samples = image->vk.samples,
            .usage = usage & ~NIL_IMAGE_USAGE_LINEAR_BIT,
         };

         bool ok = nil_image_init(&pdev->info,
                                  &image->linear_tiled_shadows[plane].nil,
                                  &tiled_shadow_nil_info);
         if (!ok)
            return vk_errorf(dev, VK_ERROR_UNKNOWN,
                             "Invalid image creation parameters");

         /* These are always allocated by the driver so the offset
          * doesn't matter.
          */
         image->linear_tiled_shadows[plane].plane_offset_B = 0;
         image->linear_tiled_shadows[plane].plane_align_B =
            MAX2(image->linear_tiled_shadows[plane].nil.align_B,
                 pdev->nvkmd->bind_align_B);
      }
   }""",
    "Android swapchain images imported via VkNativeBufferANDROID",
)
patch_once(
    "src/nouveau/vulkan/nvk_image.c",
    """   if (wsi_common_is_swapchain_image(pCreateInfo)) {
      return wsi_common_create_swapchain_image(&pdev->wsi_device,
                                               pCreateInfo,
                                               pImage);
   }

   image = vk_zalloc2(&dev->vk.alloc, pAllocator, sizeof(*image), 8,
                      VK_SYSTEM_ALLOCATION_SCOPE_OBJECT);""",
    """   if (wsi_common_is_swapchain_image(pCreateInfo)) {
      return wsi_common_create_swapchain_image(&pdev->wsi_device,
                                               pCreateInfo,
                                               pImage);
   }

#ifdef VK_USE_PLATFORM_ANDROID_KHR
   const VkImageSwapchainCreateInfoKHR *swapchain_info =
      vk_find_struct_const(pCreateInfo->pNext, IMAGE_SWAPCHAIN_CREATE_INFO_KHR);
   const VkExternalMemoryImageCreateInfo *ext_info =
      vk_find_struct_const(pCreateInfo->pNext, EXTERNAL_MEMORY_IMAGE_CREATE_INFO);
   const bool is_ahb_deferred =
#if ANDROID_API_LEVEL >= 26
      ext_info && (ext_info->handleTypes &
                   VK_EXTERNAL_MEMORY_HANDLE_TYPE_ANDROID_HARDWARE_BUFFER_BIT_ANDROID);
#else
      false;
#endif
   const bool is_anb_alias =
      swapchain_info && swapchain_info->swapchain != VK_NULL_HANDLE;
   if (is_ahb_deferred || is_anb_alias) {
      image = vk_zalloc2(&dev->vk.alloc, pAllocator, sizeof(*image), 8,
                         VK_SYSTEM_ALLOCATION_SCOPE_OBJECT);
      if (!image)
         return vk_error(dev, VK_ERROR_OUT_OF_HOST_MEMORY);

      vk_image_init(&dev->vk, &image->vk, pCreateInfo);
      simple_mtx_init(&image->tiled_shadow_mutex, mtx_plain);
      result = vk_android_init_deferred_image(&dev->vk, &image->vk,
                                              pCreateInfo, pAllocator);
      if (result != VK_SUCCESS) {
         simple_mtx_destroy(&image->tiled_shadow_mutex);
         vk_image_finish(&image->vk);
         vk_free2(&dev->vk.alloc, pAllocator, image);
         return vk_error(dev, result);
      }

      *pImage = nvk_image_to_handle(image);
      return VK_SUCCESS;
   }
#endif

   image = vk_zalloc2(&dev->vk.alloc, pAllocator, sizeof(*image), 8,
                      VK_SYSTEM_ALLOCATION_SCOPE_OBJECT);""",
    "vk_android_init_deferred_image(&dev->vk, &image->vk",
)
patch_once(
    "src/nouveau/vulkan/nvk_image.c",
    """   if (!image)
      return;

   nvk_image_finish(dev, image, pAllocator);""",
    """   if (!image)
      return;

#ifdef VK_USE_PLATFORM_ANDROID_KHR
   if (image->vk.anb_memory != VK_NULL_HANDLE) {
      const VkAllocationCallbacks *anb_alloc =
         vk_image_is_android_native_buffer_alias(&image->vk)
            ? &dev->vk.alloc
            : pAllocator;
      dev->vk.dispatch_table.FreeMemory(device, image->vk.anb_memory, anb_alloc);
   }
   vk_free2(&dev->vk.alloc, pAllocator, image->vk.android_deferred_create_info);
#endif

   nvk_image_finish(dev, image, pAllocator);""",
    "dev->vk.dispatch_table.FreeMemory(device, image->vk.anb_memory",
)
patch_once(
    "src/nouveau/vulkan/nvk_image.c",
    """   pMemoryRequirements->memoryRequirements.memoryTypeBits = memory_types;
   pMemoryRequirements->memoryRequirements.alignment = align_B;
   pMemoryRequirements->memoryRequirements.size = size_B;

   vk_foreach_struct(sType, ext, pMemoryRequirements->pNext) {
      switch (sType) {
      case VK_STRUCTURE_TYPE_MEMORY_DEDICATED_REQUIREMENTS: {
         VkMemoryDedicatedRequirements *dedicated = ext;
         if (image->vk.tiling == VK_IMAGE_TILING_DRM_FORMAT_MODIFIER_EXT &&""",
    """   pMemoryRequirements->memoryRequirements.memoryTypeBits = memory_types;
   pMemoryRequirements->memoryRequirements.alignment = MAX2(align_B, 1);
   pMemoryRequirements->memoryRequirements.size = size_B;

   vk_foreach_struct(sType, ext, pMemoryRequirements->pNext) {
      switch (sType) {
      case VK_STRUCTURE_TYPE_MEMORY_DEDICATED_REQUIREMENTS: {
         VkMemoryDedicatedRequirements *dedicated = ext;
#if defined(VK_USE_PLATFORM_ANDROID_KHR) && ANDROID_API_LEVEL >= 26
         if (vk_image_is_android_hardware_buffer(&image->vk)) {
            dedicated->prefersDedicatedAllocation = true;
            dedicated->requiresDedicatedAllocation = true;
            break;
         }
#endif
         if (image->vk.tiling == VK_IMAGE_TILING_DRM_FORMAT_MODIFIER_EXT &&""",
    "if (vk_image_is_android_hardware_buffer(&image->vk)) {",
)
patch_once(
    "src/nouveau/vulkan/nvk_image.c",
    """static VkResult
nvk_bind_image_memory(struct nvk_device *dev,
                      const VkBindImageMemoryInfo *info)
{
   VK_FROM_HANDLE(nvk_device_memory, mem, info->memory);
   VK_FROM_HANDLE(nvk_image, image, info->image);
   uint64_t offset_B = info->memoryOffset;
   VkResult result;

#if DETECT_OS_ANDROID
   const VkNativeBufferANDROID *anb_info =
      vk_find_struct_const(info->pNext, NATIVE_BUFFER_ANDROID);
   if (anb_info != NULL && anb_info->handle != NULL) {
      /* We do the actual bind the end of CreateImage() */
      assert(mem == NULL);
      return VK_SUCCESS;
   }
#endif""",
    """#ifdef VK_USE_PLATFORM_ANDROID_KHR
static VkResult
nvk_android_deferred_reinit(struct nvk_device *dev,
                            struct nvk_image *image,
                            const VkImageCreateInfo *create_info)
{
   VkImageCreateInfo *deferred = image->vk.android_deferred_create_info;
   __typeof__(image->vk.android_buffer_type) buf_type = image->vk.android_buffer_type;

   simple_mtx_destroy(&image->tiled_shadow_mutex);
   vk_image_finish(&image->vk);

   VkResult result = nvk_image_init(dev, image, create_info);
   image->vk.android_deferred_create_info = deferred;
   image->vk.android_buffer_type = buf_type;
   return result;
}

static VkResult
nvk_android_anb_alias_bind_init(struct nvk_device *dev,
                                struct nvk_image *image,
                                const VkNativeBufferANDROID *anb_info)
{
   VkImageCreateInfo *deferred = image->vk.android_deferred_create_info;
   if (!deferred)
      return vk_error(dev, VK_ERROR_INVALID_EXTERNAL_HANDLE);

   if (image->plane_count == 0) {
      VkImageDrmFormatModifierExplicitCreateInfoEXT mod_info;
      VkSubresourceLayout layouts[NVK_MAX_IMAGE_PLANES];

      VkNativeBufferANDROID local_anb = *anb_info;
      local_anb.pNext = deferred->pNext;
      deferred->pNext = &local_anb;
      VkResult result = vk_android_get_anb_layout(
         deferred, &mod_info, layouts, NVK_MAX_IMAGE_PLANES);
      deferred->pNext = local_anb.pNext;
      if (result != VK_SUCCESS)
         return result;

      const VkExternalMemoryImageCreateInfo ext_info = {
         .sType = VK_STRUCTURE_TYPE_EXTERNAL_MEMORY_IMAGE_CREATE_INFO,
         .pNext = deferred->pNext,
         .handleTypes = VK_EXTERNAL_MEMORY_HANDLE_TYPE_DMA_BUF_BIT_EXT,
      };
      mod_info.pNext = &ext_info;
      VkImageCreateInfo create_info = *deferred;
      create_info.tiling = VK_IMAGE_TILING_DRM_FORMAT_MODIFIER_EXT;
      create_info.pNext = &mod_info;

      result = nvk_android_deferred_reinit(dev, image, &create_info);
      if (result != VK_SUCCESS)
         return result;
   }

   if (image->vk.anb_memory == VK_NULL_HANDLE) {
      VkResult result = vk_android_import_anb_memory(
         &dev->vk, &image->vk, anb_info, &dev->vk.alloc);
      if (result != VK_SUCCESS)
         return result;
   }

   return VK_SUCCESS;
}

#if ANDROID_API_LEVEL >= 26
static VkResult
nvk_android_ahb_image_init(struct nvk_device *dev, struct nvk_image *image,
                           struct AHardwareBuffer *ahb)
{
   VkImageCreateInfo *deferred = image->vk.android_deferred_create_info;
   if (!deferred)
      return vk_error(dev, VK_ERROR_INVALID_EXTERNAL_HANDLE);

   VkImageDrmFormatModifierExplicitCreateInfoEXT mod_info;
   VkSubresourceLayout layouts[NVK_MAX_IMAGE_PLANES];

   VkResult result = vk_android_get_ahb_layout(ahb, &mod_info, layouts,
                                               NVK_MAX_IMAGE_PLANES);
   if (result != VK_SUCCESS)
      return result;

   const VkExternalMemoryImageCreateInfo ext_info = {
      .sType = VK_STRUCTURE_TYPE_EXTERNAL_MEMORY_IMAGE_CREATE_INFO,
      .pNext = deferred->pNext,
      .handleTypes = VK_EXTERNAL_MEMORY_HANDLE_TYPE_DMA_BUF_BIT_EXT,
   };
   mod_info.pNext = &ext_info;
   VkImageCreateInfo create_info = *deferred;
   create_info.tiling = VK_IMAGE_TILING_DRM_FORMAT_MODIFIER_EXT;
   create_info.pNext = &mod_info;

   return nvk_android_deferred_reinit(dev, image, &create_info);
}
#endif
#endif

static VkResult
nvk_bind_image_memory(struct nvk_device *dev,
                      const VkBindImageMemoryInfo *info)
{
   VK_FROM_HANDLE(nvk_device_memory, mem, info->memory);
   VK_FROM_HANDLE(nvk_image, image, info->image);
   uint64_t offset_B = info->memoryOffset;
   VkResult result;

#if DETECT_OS_ANDROID
   const VkNativeBufferANDROID *anb_info =
      vk_find_struct_const(info->pNext, NATIVE_BUFFER_ANDROID);
   if (anb_info != NULL && anb_info->handle != NULL) {
      assert(mem == NULL);
      if (!vk_image_is_android_native_buffer_alias(&image->vk)) {
         /* ANDROID_BUFFER_NATIVE already bound at the end of CreateImage() */
         return VK_SUCCESS;
      }
      result = nvk_android_anb_alias_bind_init(dev, image, anb_info);
      if (result != VK_SUCCESS)
         return result;
      mem = nvk_device_memory_from_handle(image->vk.anb_memory);
      offset_B = 0;
   }
#endif

#if defined(VK_USE_PLATFORM_ANDROID_KHR) && ANDROID_API_LEVEL >= 26
   if (vk_image_is_android_hardware_buffer(&image->vk) && image->plane_count == 0) {
      if (mem == NULL || mem->vk.ahardware_buffer == NULL)
         return vk_error(dev, VK_ERROR_INVALID_EXTERNAL_HANDLE);
      result = nvk_android_ahb_image_init(dev, image, mem->vk.ahardware_buffer);
      if (result != VK_SUCCESS)
         return result;
   }
#endif""",
    "nvk_android_anb_alias_bind_init(",
)

# 1d + 3. src/nouveau/vulkan/nvk_physical_device.c
patch_once(
    "src/nouveau/vulkan/nvk_physical_device.c",
    """#if DETECT_OS_ANDROID
      .ANDROID_native_buffer = vk_android_get_ugralloc() != NULL,
#endif""",
    """#if DETECT_OS_ANDROID
#if ANDROID_API_LEVEL >= 26
      .ANDROID_external_memory_android_hardware_buffer =
         vk_android_get_ugralloc() != NULL,
#endif
      .ANDROID_native_buffer = vk_android_get_ugralloc() != NULL,
#endif""",
    ".ANDROID_external_memory_android_hardware_buffer =",
)
patch_once(
    "src/nouveau/vulkan/nvk_physical_device.c",
    """   pdev->queue_families[pdev->queue_family_count++] = (struct nvk_queue_family) {
      .queue_flags = VK_QUEUE_GRAPHICS_BIT |
                     VK_QUEUE_COMPUTE_BIT |
                     VK_QUEUE_TRANSFER_BIT |
                     VK_QUEUE_SPARSE_BINDING_BIT,
      .queue_count = 1,
   };""",
    """   pdev->queue_families[pdev->queue_family_count++] = (struct nvk_queue_family) {
      .queue_flags = VK_QUEUE_GRAPHICS_BIT |
                     VK_QUEUE_COMPUTE_BIT |
                     VK_QUEUE_TRANSFER_BIT |
                     VK_QUEUE_SPARSE_BINDING_BIT,
      /* Android 17 HWUI requires >= 2 queues in the graphics family; each NVK queue has its own GPU context. */
      .queue_count = 2,
   };""",
    "/* Android 17 HWUI requires >= 2 queues",
)

# 2. Direct cros_gralloc_handle reader in u_gralloc_cros_api.c and u_gralloc_fallback.c
CROS_HANDLE_HELPER = """struct gbos_cros_gralloc_handle {
   native_handle_t base;
   int32_t fds[5];
   uint32_t strides[4];
   uint32_t offsets[4];
   uint32_t sizes[4];
   uint32_t id;
   uint32_t width;
   uint32_t height;
   uint32_t format;
   uint32_t tiling;
   uint64_t format_modifier;
   uint64_t use_flags;
   uint32_t magic;
   uint32_t pixel_stride;
   int32_t droid_format;
   int64_t usage;
   uint32_t num_planes;
   uint64_t reserved_region_size;
   uint64_t total_size;
} __attribute__((packed));

static int
gbos_cros_handle_get_info(struct u_gralloc_buffer_handle *hnd,
                          struct u_gralloc_buffer_basic_info *out)
{
   if (!hnd || !hnd->handle || hnd->handle->numFds <= 0)
      return -EINVAL;
   if (sizeof(native_handle_t) +
       sizeof(int) * (size_t)(hnd->handle->numFds + hnd->handle->numInts) !=
       sizeof(struct gbos_cros_gralloc_handle))
      return -EINVAL;
   const struct gbos_cros_gralloc_handle *ch =
      (const struct gbos_cros_gralloc_handle *)hnd->handle;
   if (ch->magic != 0xABCDDCBAu || ch->num_planes == 0 || ch->num_planes > 4)
      return -EINVAL;
   if ((uint32_t)hnd->handle->numFds !=
       ch->num_planes + (ch->reserved_region_size > 0 ? 1u : 0u))
      return -EINVAL;

   out->drm_fourcc = (ch->format == fourcc_code('9', '9', '9', '7'))
                        ? DRM_FORMAT_YVU420
                        : ch->format;
   out->modifier = ch->format_modifier;
   out->num_planes = ch->num_planes;
   for (uint32_t i = 0; i < ch->num_planes; i++) {
      out->fds[i] = ch->fds[i];
      out->offsets[i] = ch->offsets[i];
      out->strides[i] = ch->strides[i];
   }
   return 0;
}
"""

patch_once(
    "src/util/u_gralloc/u_gralloc_cros_api.c",
    """#include "util/log.h"
#include "util/u_memory.h"

#include "u_gralloc_internal.h"
""",
    """#include "drm-uapi/drm_fourcc.h"
#include "util/log.h"
#include "util/u_memory.h"

#include "u_gralloc_internal.h"

"""
    + CROS_HANDLE_HELPER,
    "gbos_cros_handle_get_info",
)
patch_once(
    "src/util/u_gralloc/u_gralloc_cros_api.c",
    """      return 0;
   }

   return -EINVAL;
}""",
    """      return 0;
   }

   return gbos_cros_handle_get_info(hnd, out);
}""",
    "return gbos_cros_handle_get_info(hnd, out);",
)

patch_once(
    "src/util/u_gralloc/u_gralloc_fallback.c",
    """struct fallback_gralloc {
   struct u_gralloc base;
   gralloc_module_t *gralloc_module;
};""",
    """struct fallback_gralloc {
   struct u_gralloc base;
   gralloc_module_t *gralloc_module;
};

"""
    + CROS_HANDLE_HELPER,
    "gbos_cros_handle_get_info",
)
patch_once(
    "src/util/u_gralloc/u_gralloc_fallback.c",
    """   if (hnd->handle->numFds == 0)
      return -EINVAL;

   if (is_hal_format_yuv(hnd->hal_format)) {""",
    """   if (hnd->handle->numFds == 0)
      return -EINVAL;

   if (gbos_cros_handle_get_info(hnd, out) == 0)
      return 0;

   if (is_hal_format_yuv(hnd->hal_format)) {""",
    "if (gbos_cros_handle_get_info(hnd, out) == 0)",
)
patch_once(
    "src/util/u_gralloc/u_gralloc_fallback.c",
    "   out->modifier = DRM_FORMAT_MOD_INVALID;",
    "   out->modifier = DRM_FORMAT_MOD_LINEAR;",
    "   out->modifier = DRM_FORMAT_MOD_LINEAR;",
)

# 4. src/util/os_misc.c
patch_once(
    "src/util/os_misc.c",
    """   static thread_local char os_android_option_value[PROP_VALUE_MAX];
   char key[PROP_NAME_MAX];
   char *p = key, *end = key + PROP_NAME_MAX;""",
    """   static thread_local char os_android_option_value[PROP_VALUE_MAX];
   char key[128];
   char *p = key, *end = key + sizeof(key);""",
    "char key[128];",
)
patch_once(
    "src/util/os_misc.c",
    """   char full_key[PROP_NAME_MAX];
   int len = 0;
   for (int i = 0; i < ARRAY_SIZE(prefices); i++) {
      strlcpy(full_key, prefices[i], PROP_NAME_MAX);
      strlcat(full_key, key, PROP_NAME_MAX);""",
    """   char full_key[128];
   int len = 0;
   for (int i = 0; i < ARRAY_SIZE(prefices); i++) {
      strlcpy(full_key, prefices[i], sizeof(full_key));
      strlcat(full_key, key, sizeof(full_key));""",
    "char full_key[128];",
)

# 5. src/nouveau/vulkan/nvk_android.c: real GPU fence export + DMA-BUF implicit sync import
# Upstream nvk_QueueSignalReleaseImageANDROID ignored pWaitSemaphores (racing across NVK's
# 2 graphics queues -> half-rendered tile artifacts), stalled the CPU synchronously in
# QueueWaitIdle on every frame (lag), and returned *pNativeFenceFd = -1. Use Mesa's
# vk_drm_syncobj SYNC_FD export and also attach the fence to the DMA-BUF's dma_resv.
patch_once(
    "src/nouveau/vulkan/nvk_android.c",
    """#include "nvk_private.h"

#include "nvk_entrypoints.h"
#include "vk_android.h"

#include "vk_device.h"
#include "vk_queue.h"

VKAPI_ATTR VkResult VKAPI_CALL
nvk_QueueSignalReleaseImageANDROID(VkQueue _queue,
                                   uint32_t waitSemaphoreCount,
                                   const VkSemaphore *pWaitSemaphores,
                                   VkImage image,
                                   int *pNativeFenceFd)
{
   VK_FROM_HANDLE(vk_queue, queue, _queue);
   struct vk_device *device = queue->base.device;

   /* This is to workaround nouveau not supporting native_fence_fd cap. On
    * Android, the platform SurfaceFlinger RenderEngine has required
    * EGL_ANDROID_native_fence_sync to import the sync file presented along
    * with the wsi image when the sync fd is not -1.
    *
    * Can drop this if EGL is provided by layering (ANGLE or Zink) on top of
    * Vulkan SYNC_FD and AHB support, or SurfaceFlinger RenderEngine backend
    * is configured to use skiavk so that NVK is used for client composition.
    */
   device->dispatch_table.QueueWaitIdle(_queue);

   *pNativeFenceFd = -1;

   return VK_SUCCESS;
}""",
    """#include "nvk_private.h"

#include "nvk_device_memory.h"
#include "nvk_entrypoints.h"
#include "nvk_image.h"
#include "vk_android.h"

#include "vk_device.h"
#include "vk_queue.h"
#include "util/macros.h"

#include <linux/ioctl.h>
#include <linux/types.h>
#include <sys/ioctl.h>

#ifndef DMA_BUF_BASE
#define DMA_BUF_BASE 'b'
#endif
#ifndef DMA_BUF_SYNC_WRITE
#define DMA_BUF_SYNC_WRITE (1 << 1)
#endif
struct gbos_dma_buf_import_sync_file {
   __u32 flags;
   __s32 fd;
};
#define GBOS_DMA_BUF_IOCTL_IMPORT_SYNC_FILE \\
   _IOW(DMA_BUF_BASE, 3, struct gbos_dma_buf_import_sync_file)

static VkResult
nvk_anb_semaphore_init_once(struct vk_queue *queue, struct vk_device *device)
{
   if (queue->anb_semaphore != VK_NULL_HANDLE)
      return VK_SUCCESS;

   const VkExportSemaphoreCreateInfo export_info = {
      .sType = VK_STRUCTURE_TYPE_EXPORT_SEMAPHORE_CREATE_INFO,
      .handleTypes = VK_EXTERNAL_SEMAPHORE_HANDLE_TYPE_SYNC_FD_BIT,
   };
   const VkSemaphoreCreateInfo create_info = {
      .sType = VK_STRUCTURE_TYPE_SEMAPHORE_CREATE_INFO,
      .pNext = &export_info,
   };
   return device->dispatch_table.CreateSemaphore(vk_device_to_handle(device),
                                                 &create_info, NULL,
                                                 &queue->anb_semaphore);
}

VKAPI_ATTR VkResult VKAPI_CALL
nvk_QueueSignalReleaseImageANDROID(VkQueue _queue,
                                   uint32_t waitSemaphoreCount,
                                   const VkSemaphore *pWaitSemaphores,
                                   VkImage _image,
                                   int *pNativeFenceFd)
{
   VK_FROM_HANDLE(vk_queue, queue, _queue);
   VK_FROM_HANDLE(nvk_image, image, _image);
   struct vk_device *device = queue->base.device;
   VkResult result;

   if (waitSemaphoreCount == 0) {
      *pNativeFenceFd = -1;
      return VK_SUCCESS;
   }

   result = nvk_anb_semaphore_init_once(queue, device);
   if (result != VK_SUCCESS)
      return result;

   STACK_ARRAY(VkSemaphoreSubmitInfo, wait_infos, waitSemaphoreCount);
   for (uint32_t i = 0; i < waitSemaphoreCount; i++) {
      wait_infos[i] = (VkSemaphoreSubmitInfo){
         .sType = VK_STRUCTURE_TYPE_SEMAPHORE_SUBMIT_INFO,
         .semaphore = pWaitSemaphores[i],
         .stageMask = VK_PIPELINE_STAGE_2_ALL_COMMANDS_BIT,
      };
   }
   const VkSemaphoreSubmitInfo signal_info = {
      .sType = VK_STRUCTURE_TYPE_SEMAPHORE_SUBMIT_INFO,
      .semaphore = queue->anb_semaphore,
      .stageMask = VK_PIPELINE_STAGE_2_ALL_COMMANDS_BIT,
   };
   const VkSubmitInfo2 submit_info = {
      .sType = VK_STRUCTURE_TYPE_SUBMIT_INFO_2,
      .waitSemaphoreInfoCount = waitSemaphoreCount,
      .pWaitSemaphoreInfos = wait_infos,
      .signalSemaphoreInfoCount = 1,
      .pSignalSemaphoreInfos = &signal_info,
   };
   result = device->dispatch_table.QueueSubmit2(_queue, 1, &submit_info,
                                                VK_NULL_HANDLE);
   STACK_ARRAY_FINISH(wait_infos);
   if (result != VK_SUCCESS)
      return result;

   const VkSemaphoreGetFdInfoKHR get_fd = {
      .sType = VK_STRUCTURE_TYPE_SEMAPHORE_GET_FD_INFO_KHR,
      .handleType = VK_EXTERNAL_SEMAPHORE_HANDLE_TYPE_SYNC_FD_BIT,
      .semaphore = queue->anb_semaphore,
   };
   result = device->dispatch_table.GetSemaphoreFdKHR(vk_device_to_handle(device),
                                                     &get_fd, pNativeFenceFd);
   if (result == VK_SUCCESS && *pNativeFenceFd >= 0 && image != NULL &&
       image->vk.anb_memory != VK_NULL_HANDLE) {
      struct nvk_device_memory *mem =
         nvk_device_memory_from_handle(image->vk.anb_memory);
      if (mem != NULL && mem->android_dmabuf_fd >= 0) {
         struct gbos_dma_buf_import_sync_file imp = {
            .flags = DMA_BUF_SYNC_WRITE,
            .fd = *pNativeFenceFd,
         };
         (void)ioctl(mem->android_dmabuf_fd,
                     GBOS_DMA_BUF_IOCTL_IMPORT_SYNC_FILE, &imp);
      }
   }
   return result;
}""",
    "GBOS_DMA_BUF_IOCTL_IMPORT_SYNC_FILE",
)
