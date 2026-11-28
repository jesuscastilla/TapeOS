# Profile: gpu-virtual-guest (QEMU/KVM Virtio-GPU/QXL/Bochs, VMware SVGA, VirtualBox & Hyper-V Synthetic Video)
case "${1:-load}" in
  load)
    prof_load virtio_pci virtio_gpu bochs qxl vmwgfx vboxvideo hyperv_drm ;;
esac
