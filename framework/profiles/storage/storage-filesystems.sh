# Profile: storage-filesystems (Additional Filesystems for Dual-Boot, External Drives & Free SquashFS/Overlay)
case "${1:-load}" in
  early|load)
    prof_load squashfs overlay isofs udf exfat ntfs3 f2fs btrfs xfs fuse virtiofs ;;
esac
