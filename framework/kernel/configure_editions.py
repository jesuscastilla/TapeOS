#!/usr/bin/env python3
"""Generate comprehensive Linux 6.18 .config files for the 3 TapeOS Framework editions:

  1. free  (6.18.21-tapeos-free) : TapeOS Free (Sin Google, Android-x86 / AOSP compatible).
                                   Covers MBR Legacy BIOS & UEFI, vintage hardware (PATA/IDE,
                                   legacy SATA, PCMCIA/CardBus, FireWire, MemoryStick, AC'97 &
                                   classic PCI sound, GMA500/Radeon/Nouveau/i915, GSPCA webcams,
                                   b43/ath5k/ath9k/rt2x00/iwlegacy/rtl818x/3c59x/forcedeth/tulip)
                                   up to modern hardware, plus SquashFS/ISO9660/OverlayFS built-in.

  2. igpu  (6.18.21-tapeos-igpu) : TapeOS Normal (Graficos integrados Intel o AMD, UEFI).
                                   Covers mid-modern to bleeding-edge 2025/2026 laptops, 2-in-1s,
                                   tablets, mini-PCs & handhelds: Intel i915 + Xe/Xe2 (Meteor,
                                   Lunar, Arrow, Panther Lake) + IVPU NPU, AMD Radeon Vega/RDNA2/
                                   RDNA3/RDNA3.5 (Strix Point/Halo) + AMDXDNA NPU, Wi-Fi 6/6E/7
                                   (iwlmld BE200/201, ath12k WCN7850, rtw89 8922AE, mt7925),
                                   SoundWire + SOF IPC3/IPC4 + AMD ACP/ACP6.3/ACP7.0 + smart amps,
                                   NVMe/VMD/UFS/SDHCI-UHS2, USB4/Thunderbolt, Type-C UCSI, IPU6,
                                   Intel ISH & THC (QuickI2C/QuickSPI), AMD SFH, all OEM platforms.

  3. dgpu  (6.18.21-tapeos-dgpu) : TapeOS Dedicada (NVIDIA + AMD Radeon RX + Intel Arc dGPU).
                                   Includes all modern motherboard/laptop subsystems from igpu
                                   plus full discrete GPU stacks (Nouveau Maxwell..Ada with GSP,
                                   AMDGPU GCN..RDNA4 + P2P, Intel Arc Alchemist/Battlemage + MEI
                                   GSC/PXP/HDCP + PMT), 2.5G/5G/10G/25G Ethernet, RAID/HBAs,
                                   desktop Super-I/O & liquid-cooler hwmon sensors, Ryzen 3D V-Cache,
                                   and full Force-Feedback gaming peripherals.

Usage:
  configure_editions.py --edition <free|igpu|dgpu> [--ksrc /build/src] BASE.config OUT.config
  configure_editions.py --check <free|igpu|dgpu> RESOLVED.config
"""
import argparse
import pathlib
import re
import sys

AUTO_EXCLUDE_PATTERNS = (
    'KUNIT', '_TEST', 'TEST_', 'DEBUG', 'TRACE', 'TRACING', 'WERROR',
    'FAULT_INJECTION', 'COREDUMP', 'INJECT', 'SAMPLE', 'SELFTEST',
    'DUMMY', 'SIMULATOR', 'VHCI', 'VKMS', 'MOCK', 'BENCHMARK',
    'PROVE_', 'LOCKDEP', 'KASAN', 'UBSAN', 'KCSAN', 'KMSAN', 'GCOV', 'KCOV',
    'VERBOSE_DEBUG', 'EXT4_USE_FOR_EXT23', 'DRM_LEGACY',
    'PCMCIA_DEBUG', 'ATH5K_TEST', 'B43_DEBUG', 'B43LEGACY_DEBUG',
    'RT2X00_DEBUG', 'IWLWIFI_DEBUG', 'BRCMDBG', 'NOUVEAU_DEBUG',
    'DRM_XE_DEBUG', 'DRM_I915_DEBUG', 'SND_DEBUG', 'USB_MON',
    'DRM_AMDGPU_WERROR', 'DRM_I915_WERROR', 'DRM_XE_WERROR',
    'PATA_LEGACY', 'SCSI_AHA152X', 'SCSI_AHA1542', 'SCSI_GENERIC_NCR5380',
    'SCSI_SYM53C416', 'EL3', '3C515', 'NE2000', 'LANCE', 'ULTRA',
    'WD80x3', 'SMC9194', 'CS89x0', 'ATP', 'DE600', 'DE620',
    'MOUSE_INPORT', 'MOUSE_LOGIBM', 'MOUSE_PC110PAD',
    'JOYSTICK_DB9', 'JOYSTICK_GAMECON', 'JOYSTICK_TURBOGRAFX',
    'PATA_PARPORT', 'SCSI_PPA', 'SCSI_IMM', 'SCSI_DEBUG',
)

COMMON_SCAN_DIRS = [
    'drivers/net/wireless',
    'drivers/net/phy',
    'drivers/net/usb',
    'drivers/bluetooth',
    'drivers/hid',
    'drivers/input/mouse',
    'drivers/input/touchscreen',
    'drivers/input/joystick',
    'drivers/input/tablet',
    'drivers/input/misc',
    'drivers/platform/x86',
    'drivers/platform/chrome',
    'drivers/platform/surface',
    'drivers/i2c/busses',
    'drivers/iio/accel',
    'drivers/iio/gyro',
    'drivers/iio/light',
    'drivers/iio/magnetometer',
    'drivers/iio/orientation',
    'drivers/iio/proximity',
    'drivers/iio/imu',
    'drivers/usb/storage',
    'drivers/usb/serial',
    'drivers/usb/class',
    'drivers/usb/typec',
    'drivers/mmc/host',
    'drivers/misc/cardreader',
    'drivers/soundwire',
    'sound/hda',
    'sound/soc/sof',
    'sound/usb',
]

EDITION_SCAN_DIRS = {
    'free': COMMON_SCAN_DIRS + [
        'drivers/net/ethernet',
        'drivers/ata',
        'drivers/firewire',
        'drivers/pcmcia',
        'drivers/memstick',
        'drivers/media/usb/uvc',
        'drivers/media/usb/gspca',
        'sound/pci',
        'sound/ac97',
        'sound/soc/intel',
        'sound/soc/amd',
        'drivers/hwmon',
        'drivers/ufs',
        'drivers/thunderbolt',
    ],
    'full': COMMON_SCAN_DIRS + [
        'drivers/net/ethernet/realtek',
        'drivers/net/ethernet/intel',
        'drivers/net/ethernet/atheros',
        'drivers/net/ethernet/broadcom',
        'drivers/net/ethernet/marvell',
        'drivers/net/ethernet/aquantia',
        'drivers/net/ethernet/mellanox',
        'drivers/net/ethernet/mediatek',
        'drivers/net/ethernet/amd',
        'drivers/net/ethernet/nvidia',
        'drivers/ufs',
        'drivers/thunderbolt',
        'drivers/misc/mei',
        'drivers/powercap',
        'drivers/thermal/intel',
        'drivers/media/usb/uvc',
        'sound/soc/intel',
        'sound/soc/amd',
        'sound/pci',
        'drivers/hwmon',
        'drivers/md',
    ],
}

MENU_BOOL_PREFIXES = (
    'WLAN_VENDOR_', 'NET_VENDOR_', 'ARCH_SUPPORTS_', 'INPUT_MOUSE',
    'INPUT_JOYSTICK', 'INPUT_TABLET', 'INPUT_TOUCHSCREEN', 'INPUT_MISC',
    'HID_SUPPORT', 'HID_BATTERY_STRENGTH', 'HIDRAW', 'X86_PLATFORM_DEVICES',
    'X86_PLATFORM_DRIVERS_', 'SURFACE_PLATFORMS', 'CHROME_PLATFORMS',
    'SND_PCI', 'SND_HDA_CODEC_', 'SND_USB', 'SND_SOC_SOF_', 'SND_SOC_INTEL_MACH',
    'USB_NET_DRIVERS', 'USB_SERIAL', 'USB_STORAGE', 'MMC', 'ATA_SFF', 'ATA_BMDMA',
    'SATA_PMP', 'CARDBUS', 'YENTA_', 'B43_', 'B43LEGACY_', 'RT2800PCI_', 'RT2800USB_',
    'ATH9K_PCOEM', 'ATH9K_RFKILL', 'BT_HCIBTUSB_', 'BT_HCIUART_', 'MOUSE_PS2_',
    'LOGITECH_FF', 'LOGIRUMBLEPAD2_FF', 'LOGIG940_FF', 'LOGIWHEELS_FF',
    'NINTENDO_FF', 'PLAYSTATION_FF', 'SONY_FF', 'STEAM_FF', 'NVIDIA_SHIELD_FF',
    'DRAGONRISE_FF', 'HOLTEK_FF', 'PANTHERLORD_FF', 'THRUSTMASTER_FF', 'ZEROPLUS_FF',
    'JOYSTICK_XPAD_FF', 'JOYSTICK_XPAD_LEDS',
)


def scan_kconfig_dirs(ksrc: pathlib.Path, dirs: list[str]) -> dict[str, str]:
    discovered: dict[str, str] = {}
    for rel in dirs:
        base = ksrc / rel
        if not base.exists():
            continue
        for kf in sorted(base.rglob('Kconfig*')):
            cur_sym = None
            for line in kf.read_text(errors='ignore').splitlines():
                if line.startswith(('config ', 'menuconfig ')):
                    parts = line.split()
                    cur_sym = parts[1] if len(parts) > 1 else None
                    if cur_sym and any(pat in cur_sym for pat in AUTO_EXCLUDE_PATTERNS):
                        cur_sym = None
                elif cur_sym and line[:1] in (' ', '\t'):
                    s = line.strip().split()
                    if not s:
                        continue
                    if s[0] == 'tristate':
                        discovered[cur_sym] = 'm'
                        cur_sym = None
                    elif s[0] == 'bool':
                        if cur_sym.startswith(MENU_BOOL_PREFIXES):
                            discovered[cur_sym] = 'y'
                        cur_sym = None
                elif line and not line[:1].isspace():
                    cur_sym = None
    return discovered


COMMON_OVERRIDES = {
    'LOCALVERSION_AUTO': 'n',
    'TRIM_UNUSED_KSYMS': 'n',
    'MODULE_SIG_PROTECT': 'n',
    'MODULE_SIG_PROTECT_LIST': '""',
    'MODULES': 'y',
    'MODULE_UNLOAD': 'y',
    'RUST': 'n',
    'ANDROID_BINDER_IPC': 'y',
    'ANDROID_BINDERFS': 'y',
    'ANDROID_BINDER_DEVICES': '"binder,hwbinder,vndbinder"',
    'DMABUF_HEAPS': 'y',
    'DMABUF_HEAPS_SYSTEM': 'y',
    'SYNC_FILE': 'y',
    'SW_SYNC': 'y',
    'PSI': 'y',
    'KSU': 'y',
    'KSU_X86_PATCH_SYSCALL_DISPATCHER': 'y',
    'DEBUG_INFO_NONE': 'y',
    'DEBUG_INFO': 'n',
    'DEBUG_INFO_BTF': 'n',
    'DEBUG_INFO_BTF_MODULES': 'n',
    'IKHEADERS': 'n',
    'DEBUG_INFO_DWARF4': 'n',
    'DEBUG_INFO_DWARF5': 'n',
    'DEBUG_INFO_DWARF_TOOLCHAIN_DEFAULT': 'n',
    'WERROR': 'n',
    'FW_LOADER': 'y',
    'FW_LOADER_USER_HELPER': 'n',
    'FW_LOADER_COMPRESS': 'y',
    'FW_LOADER_COMPRESS_XZ': 'y',
    'FW_LOADER_COMPRESS_ZSTD': 'y',
    'FIRMWARE_EDID': 'y',
    'SYSFB_SIMPLEFB': 'y',
    'DRM': 'y',
    'DRM_SIMPLEDRM': 'y',
    'DRM_FBDEV_EMULATION': 'y',
    'FB': 'y',
    'FB_VESA': 'y',
    'FB_EFI': 'y',
    'FRAMEBUFFER_CONSOLE': 'y',
    'ACPI_VIDEO': 'y',
    'BACKLIGHT_CLASS_DEVICE': 'y',
    'MSDOS_PARTITION': 'y',
    'EFI_PARTITION': 'y',
    'BLK_DEV_LOOP': 'y',
    'BLK_DEV_RAM': 'y',
    'BLK_DEV_DM': 'y',
    'DM_VERITY': 'y',
    'DM_CRYPT': 'm',
    'DM_SNAPSHOT': 'm',
    'ZRAM': 'm',
    'ZRAM_BACKEND_LZ4': 'y',
    'ZRAM_BACKEND_ZSTD': 'y',
    'ZSMALLOC': 'm',
    'BLK_DEV_NVME': 'y',
    'NVME_CORE': 'y',
    'NVME_MULTIPATH': 'y',
    'NVME_HWMON': 'y',
    'VMD': 'y',
    'ATA': 'y',
    'ATA_ACPI': 'y',
    'ATA_SFF': 'y',
    'ATA_BMDMA': 'y',
    'SATA_PMP': 'y',
    'SATA_AHCI': 'y',
    'ATA_PIIX': 'y',
    'ATA_GENERIC': 'y',
    'SCSI': 'y',
    'BLK_DEV_SD': 'y',
    'BLK_DEV_SR': 'y',
    'CHR_DEV_SG': 'y',
    'EXT4_FS': 'y',
    'EXT4_FS_POSIX_ACL': 'y',
    'EXT4_FS_SECURITY': 'y',
    'EROFS_FS': 'y',
    'EROFS_FS_XATTR': 'y',
    'EROFS_FS_POSIX_ACL': 'y',
    'EROFS_FS_SECURITY': 'y',
    'EROFS_FS_ZIP': 'y',
    'EROFS_FS_ZIP_LZMA': 'y',
    'EROFS_FS_ZIP_DEFLATE': 'y',
    'EROFS_FS_ZIP_ZSTD': 'y',
    'SQUASHFS': 'y',
    'SQUASHFS_XATTR': 'y',
    'SQUASHFS_ZLIB': 'y',
    'SQUASHFS_LZ4': 'y',
    'SQUASHFS_LZO': 'y',
    'SQUASHFS_XZ': 'y',
    'SQUASHFS_ZSTD': 'y',
    'ISO9660_FS': 'y',
    'JOLIET': 'y',
    'ZISOFS': 'y',
    'OVERLAY_FS': 'y',
    'VFAT_FS': 'y',
    'MSDOS_FS': 'y',
    'FAT_DEFAULT_UTF8': 'y',
    'EXFAT_FS': 'm',
    'NTFS3_FS': 'm',
    'NTFS3_LZX_XPRESS': 'y',
    'NTFS3_FS_POSIX_ACL': 'y',
    'BTRFS_FS': 'm',
    'BTRFS_FS_POSIX_ACL': 'y',
    'F2FS_FS': 'm',
    'F2FS_FS_XATTR': 'y',
    'F2FS_FS_POSIX_ACL': 'y',
    'F2FS_FS_SECURITY': 'y',
    'F2FS_FS_COMPRESSION': 'y',
    'XFS_FS': 'm',
    'UDF_FS': 'm',
    'FUSE_FS': 'y',
    'VIRTIO_FS': 'm',
    'EFIVAR_FS': 'y',
    'NLS_CODEPAGE_437': 'y',
    'NLS_ISO8859_1': 'y',
    'NLS_UTF8': 'y',
    'USB': 'y',
    'USB_PCI': 'y',
    'USB_XHCI_HCD': 'y',
    'USB_XHCI_PCI': 'y',
    'USB_XHCI_PLATFORM': 'y',
    'USB_EHCI_HCD': 'y',
    'USB_EHCI_PCI': 'y',
    'USB_OHCI_HCD': 'y',
    'USB_OHCI_HCD_PCI': 'y',
    'USB_UHCI_HCD': 'y',
    'USB_STORAGE': 'y',
    'USB_UAS': 'y',
    'INPUT_EVDEV': 'y',
    'INPUT_UINPUT': 'y',
    'INPUT_JOYDEV': 'm',
    'INPUT_SPARSEKMAP': 'm',
    'KEYBOARD_ATKBD': 'y',
    'MOUSE_PS2': 'y',
    'MOUSE_PS2_ALPS': 'y',
    'MOUSE_PS2_BYD': 'y',
    'MOUSE_PS2_LOGIPS2PP': 'y',
    'MOUSE_PS2_SYNAPTICS': 'y',
    'MOUSE_PS2_SYNAPTICS_SMBUS': 'y',
    'MOUSE_PS2_CYPRESS': 'y',
    'MOUSE_PS2_LIFEBOOK': 'y',
    'MOUSE_PS2_TRACKPOINT': 'y',
    'MOUSE_PS2_ELANTECH': 'y',
    'MOUSE_PS2_ELANTECH_SMBUS': 'y',
    'MOUSE_PS2_SENTELIC': 'y',
    'MOUSE_PS2_FOCALTECH': 'y',
    'MOUSE_PS2_VMMOUSE': 'y',
    'HID': 'y',
    'HIDRAW': 'y',
    'UHID': 'y',
    'HID_GENERIC': 'y',
    'USB_HID': 'y',
    'HID_MULTITOUCH': 'y',
    'HID_BATTERY_STRENGTH': 'y',
    'I2C': 'y',
    'I2C_CHARDEV': 'y',
    'I2C_HID': 'y',
    'I2C_HID_ACPI': 'y',
    'I2C_DESIGNWARE_CORE': 'y',
    'I2C_DESIGNWARE_PLATFORM': 'y',
    'I2C_DESIGNWARE_PCI': 'm',
    'MFD_INTEL_LPSS': 'y',
    'MFD_INTEL_LPSS_ACPI': 'y',
    'MFD_INTEL_LPSS_PCI': 'y',
    'PINCTRL_AMD': 'y',
    'PINCTRL_INTEL': 'y',
    'PINCTRL_SUNRISEPOINT': 'y',
    'PINCTRL_CANNONLAKE': 'y',
    'PINCTRL_ICELAKE': 'y',
    'PINCTRL_TIGERLAKE': 'y',
    'PINCTRL_ALDERLAKE': 'y',
    'PINCTRL_METEORLAKE': 'y',
    'PINCTRL_JASPERLAKE': 'y',
    'PINCTRL_ELKHARTLAKE': 'y',
    'PINCTRL_LAKEFIELD': 'y',
    'PINCTRL_GEMINILAKE': 'y',
    'PINCTRL_BROXTON': 'y',
    'PINCTRL_INTEL_PLATFORM': 'm',
    'SERIAL_8250_DW': 'y',
    'SERIAL_8250_RUNTIME_UARTS': '4',
    'SERIAL_DEV_BUS': 'y',
    'SPI': 'y',
    'SPI_PXA2XX': 'y',
    'SPI_PXA2XX_PCI': 'y',
    'ACPI_BATTERY': 'y',
    'ACPI_AC': 'y',
    'ACCESSIBILITY': 'y',
    'SPEAKUP': 'y',
    'SPEAKUP_SYNTH_SOFT': 'y',
    'CFG80211': 'm',
    'CFG80211_WEXT': 'y',
    'MAC80211': 'm',
    'RFKILL': 'y',
    'RFKILL_INPUT': 'y',
    'CRYPTO_MICHAEL_MIC': 'm',
    'CRYPTO_LIB_ARC4': 'm',
    'CRYPTO_CCM': 'y',
    'CRYPTO_GCM': 'y',
    'CRYPTO_CMAC': 'y',
    'CRYPTO_AES_NI_INTEL': 'm',
    'CRYPTO_GHASH_CLMUL_NI_INTEL': 'm',
    'CRYPTO_SHA256_SSSE3': 'm',
    'CRYPTO_CRC32C_INTEL': 'y',
    'MHI_BUS': 'm',
    'MHI_BUS_PCI_GENERIC': 'm',
    'QRTR': 'm',
    'QRTR_MHI': 'm',
    'QCOM_QMI_HELPERS': 'm',
    'BT': 'm',
    'BT_BREDR': 'y',
    'BT_LE': 'y',
    'BT_RFCOMM': 'm',
    'BT_RFCOMM_TTY': 'y',
    'BT_BNEP': 'm',
    'BT_BNEP_MC_FILTER': 'y',
    'BT_BNEP_PROTO_FILTER': 'y',
    'BT_HIDP': 'm',
    'BT_MSFTEXT': 'y',
    'BT_AOSPEXT': 'y',
    'BT_HCIBTUSB': 'm',
    'BT_HCIBTUSB_AUTOSUSPEND': 'y',
    'BT_HCIBTUSB_BCM': 'y',
    'BT_HCIBTUSB_MTK': 'y',
    'BT_HCIBTUSB_RTL': 'y',
    'BT_HCIBTUSB_INTEL': 'y',
    'BT_INTEL': 'm',
    'BT_INTEL_PCIE': 'm',
    'BT_BCM': 'm',
    'BT_RTL': 'm',
    'BT_QCA': 'm',
    'BT_MTK': 'm',
    'BT_ATH3K': 'm',
    'SOUND': 'y',
    'SND': 'y',
    'SND_PCM': 'y',
    'SND_HWDEP': 'y',
    'SND_SEQ_DEVICE': 'y',
    'SND_JACK': 'y',
    'SND_DYNAMIC_MINORS': 'y',
    'SND_HDA_INTEL': 'y',
    'SND_HDA_GENERIC': 'y',
    'SND_HDA_CODEC_REALTEK': 'y',
    'SND_HDA_CODEC_ALC269': 'y',
    'SND_HDA_CODEC_HDMI': 'y',
    'SND_HDA_CODEC_HDMI_INTEL': 'y',
    'SND_HDA_CODEC_HDMI_AMD': 'y',
    'SND_HDA_CODEC_HDMI_NVIDIA': 'y',
    'SND_HDA_I915': 'y',
    'SND_USB_AUDIO': 'm',
    'IIO': 'y',
    'IIO_BUFFER': 'y',
    'IIO_TRIGGER': 'y',
    'IIO_TRIGGERED_BUFFER': 'y',
    'IIO_KFIFO_BUF': 'y',
    'HID_SENSOR_HUB': 'm',
    'HID_SENSOR_IIO_COMMON': 'm',
    'HID_SENSOR_IIO_TRIGGER': 'm',
    'HID_SENSOR_ACCEL_3D': 'm',
    'HID_SENSOR_GYRO_3D': 'm',
    'HID_SENSOR_MAGNETOMETER_3D': 'm',
    'HID_SENSOR_ALS': 'm',
    'HID_SENSOR_PROX': 'm',
    'HID_SENSOR_INCLINOMETER_3D': 'm',
    'HID_SENSOR_DEVICE_ROTATION': 'm',
    'HID_SENSOR_CUSTOM_SENSOR': 'm',
    'VIRTIO': 'y',
    'VIRTIO_PCI': 'm',
    'VIRTIO_BLK': 'm',
    'VIRTIO_NET': 'm',
    'VIRTIO_CONSOLE': 'm',
    'VIRTIO_INPUT': 'm',
    'VIRTIO_BALLOON': 'm',
    'SCSI_VIRTIO': 'm',
    'DRM_VIRTIO_GPU': 'm',
    'DRM_BOCHS': 'm',
    'DRM_QXL': 'm',
    'DRM_VMWGFX': 'm',
    'DRM_VBOXVIDEO': 'm',
    'MEDIA_SUPPORT': 'y',
    'MEDIA_CAMERA_SUPPORT': 'y',
    'MEDIA_USB_SUPPORT': 'y',
    'USB_VIDEO_CLASS': 'y',
    'PHYLIB': 'y',
    'REALTEK_PHY': 'm',
    'MARVELL_PHY': 'm',
    'BROADCOM_PHY': 'm',
    'MOTORCOMM_PHY': 'm',
    'AT803X_PHY': 'm',
    'MICREL_PHY': 'm',
    'SMSC_PHY': 'm',
    'ICPLUS_PHY': 'm',
    'AQUANTIA_PHY': 'm',
    'MEDIATEK_2P5GE_PHY': 'm',
    'INTEL_XWAY_PHY': 'm',
}

MODERN_PLATFORM_OVERRIDES = {
    'INTEL_THC_HID': 'm',
    'INTEL_QUICKSPI': 'm',
    'INTEL_QUICKI2C': 'm',
    'INTEL_ISH_HID': 'm',
    'INTEL_ISH_FIRMWARE_DOWNLOADER': 'm',
    'AMD_SFH_HID': 'm',
    'SURFACE_PLATFORMS': 'y',
    'SURFACE_AGGREGATOR_BUS': 'y',
    'SURFACE_AGGREGATOR': 'm',
    'SURFACE_AGGREGATOR_REGISTRY': 'm',
    'SURFACE_AGGREGATOR_HUB': 'm',
    'SURFACE_HID_CORE': 'm',
    'SURFACE_HID': 'm',
    'BATTERY_SURFACE': 'm',
    'CHARGER_SURFACE': 'm',
    'SURFACE_PLATFORM_PROFILE': 'm',
    'SENSORS_SURFACE_FAN': 'm',
    'MEDIA_PCI_SUPPORT': 'y',
    'IPU_BRIDGE': 'm',
    'VIDEO_INTEL_IPU6': 'm',
    'VIDEO_OV5675': 'm',
    'VIDEO_OV8856': 'm',
    'VIDEO_OV2740': 'm',
    'VIDEO_OV01A10': 'm',
    'VIDEO_OV02C10': 'm',
    'VIDEO_HI556': 'm',
    'VIDEO_DW9714': 'm',
    'INTEL_SKL_INT3472': 'm',
    'GPIO_TPS68470': 'm',
    'REGULATOR_TPS68470': 'm',
    'COMMON_CLK_TPS68470': 'm',
    'SND_SOC': 'y',
    'SND_SOC_SOF_TOPLEVEL': 'y',
    'SND_SOC_SOF_INTEL_TOPLEVEL': 'y',
    'SND_SOC_INTEL_MACH': 'y',
    'SND_SOC_INTEL_USER_FRIENDLY_LONG_NAMES': 'y',
    'SND_SOC_SOF_HDA_LINK': 'y',
    'SND_SOC_SOF_HDA_AUDIO_CODEC': 'y',
    'SND_SOC_SOF_HDA_LINK_BASELINE': 'y',
    'SND_SOC_SOF_PCI': 'm',
    'SND_SOC_SOF_ACPI': 'm',
    'SND_SOC_SOF_INTEL_COMMON': 'm',
    'SND_SOC_SOF_ICELAKE': 'm',
    'SND_SOC_SOF_TIGERLAKE': 'm',
    'SND_SOC_SOF_ELKHARTLAKE': 'm',
    'SND_SOC_SOF_JASPERLAKE': 'm',
    'SND_SOC_SOF_ALDERLAKE': 'm',
    'SND_SOC_SOF_METEORLAKE': 'm',
    'SND_SOC_SOF_LUNARLAKE': 'm',
    'SND_SOC_SOF_COMETLAKE': 'm',
    'SND_SOC_SOF_CANNONLAKE': 'm',
    'SND_SOC_SOF_APOLLOLAKE': 'm',
    'SND_SOC_SOF_GEMINILAKE': 'm',
    'SOUNDWIRE': 'm',
    'SOUNDWIRE_INTEL': 'm',
    'SOUNDWIRE_AMD': 'm',
    'AMD_NODE': 'y',
    'SND_AMD_ACP_CONFIG': 'm',
    'SND_SOC_AMD_ACP63_TOPLEVEL': 'm',
    'SND_SOC_AMD_PS': 'm',
    'SND_SOC_AMD_PS_MACH': 'm',
    'SND_AMD_SOUNDWIRE_ACPI': 'm',
    'SND_SOC_AMD_SOUNDWIRE': 'm',
    'SND_SOC_SOF_AMD_TOPLEVEL': 'm',
    'SND_SOC_SOF_AMD_RENOIR': 'm',
    'SND_SOC_SOF_AMD_VANGOGH': 'm',
    'SND_SOC_SOF_AMD_REMBRANDT': 'm',
    'SND_SOC_SOF_AMD_ACP63': 'm',
    'SND_SOC_SOF_AMD_ACP70': 'm',
    'SND_SOC_SOF_AMD_SOUNDWIRE': 'm',
    'SND_SOC_INTEL_SOUNDWIRE_SOF_MACH': 'm',
    'SND_SOC_INTEL_SKL_HDA_DSP_GENERIC_MACH': 'm',
    'SND_SOC_DMIC': 'm',
    'SND_SOC_HDAC_HDMI': 'm',
    'SND_HDA_SCODEC_CS35L41_I2C': 'm',
    'SND_HDA_SCODEC_CS35L41_SPI': 'm',
    'SND_HDA_SCODEC_CS35L56_I2C': 'm',
    'SND_HDA_SCODEC_CS35L56_SPI': 'm',
    'SND_HDA_SCODEC_TAS2781_I2C': 'm',
    'SND_HDA_SCODEC_TAS2781_SPI': 'm',
    'SND_SOC_RT5682_I2C': 'm',
    'SND_SOC_RT5682_SDW': 'm',
    'SND_SOC_RT700_SDW': 'm',
    'SND_SOC_RT711_SDW': 'm',
    'SND_SOC_RT711_SDCA_SDW': 'm',
    'SND_SOC_RT712_SDCA_SDW': 'm',
    'SND_SOC_RT715_SDW': 'm',
    'SND_SOC_RT715_SDCA_SDW': 'm',
    'SND_SOC_RT721_SDCA_SDW': 'm',
    'SND_SOC_RT722_SDCA_SDW': 'm',
    'SND_SOC_RT1308_SDW': 'm',
    'SND_SOC_RT1316_SDW': 'm',
    'SND_SOC_RT1318_SDW': 'm',
    'SND_SOC_RT1320_SDW': 'm',
    'SND_SOC_CS35L41_I2C': 'm',
    'SND_SOC_CS35L41_SPI': 'm',
    'SND_SOC_CS35L56_I2C': 'm',
    'SND_SOC_CS35L56_SPI': 'm',
    'SND_SOC_CS35L56_SDW': 'm',
    'SND_SOC_CS42L42': 'm',
    'SND_SOC_CS42L42_SDW': 'm',
    'SND_SOC_CS42L43': 'm',
    'SND_SOC_CS42L43_SDW': 'm',
    'SND_SOC_MAX98357A': 'm',
    'SND_SOC_MAX98373_I2C': 'm',
    'SND_SOC_MAX98373_SDW': 'm',
    'SND_SOC_MAX98390': 'm',
    'SND_SOC_ES8336': 'm',
    'SND_SOC_NAU8825': 'm',
    'SND_SOC_DA7219': 'm',
    'SND_SOC_RT1011': 'm',
    'SND_SOC_RT1015': 'm',
    'SND_SOC_RT1015P': 'm',
    'SND_SOC_TAS2562': 'm',
    'SND_SOC_TAS2781_I2C': 'm',
    'SCSI_UFSHCD': 'm',
    'SCSI_UFSHCD_PCI': 'm',
    'SCSI_UFSHCD_PLATFORM': 'm',
    'USB4': 'm',
    'TYPEC': 'm',
    'TYPEC_UCSI': 'm',
    'UCSI_ACPI': 'm',
    'UCSI_CCG': 'm',
    'TYPEC_DP_ALTMODE': 'm',
    'TYPEC_TBT_ALTMODE': 'm',
    'TYPEC_MUX_INTEL_PMC': 'm',
    'INTEL_MEI': 'm',
    'INTEL_MEI_ME': 'm',
    'INTEL_MEI_GSC': 'm',
    'INTEL_MEI_GSC_PROXY': 'm',
    'INTEL_MEI_HDCP': 'm',
    'INTEL_MEI_PXP': 'm',
    'INTEL_MEI_VSC_HW': 'm',
    'INTEL_MEI_VSC': 'm',
    'AMD_PMC': 'm',
    'AMD_PMF': 'm',
    'AMD_3D_VCACHE': 'm',
    'DRM_ACCEL': 'y',
    'DRM_ACCEL_IVPU': 'm',
    'DRM_ACCEL_AMDXDNA': 'm',
}

EDITION_OVERRIDES = {
    'free': {
        **MODERN_PLATFORM_OVERRIDES,
        'LOCALVERSION': '"-tapeos-free"',
        'GENERIC_CPU': 'y',
        'DRM_I915': 'm',
        'DRM_XE': 'm',
        'DRM_XE_DISPLAY': 'y',
        'DRM_GMA500': 'm',
        'DRM_RADEON': 'm',
        'DRM_AMDGPU': 'm',
        'DRM_AMDGPU_SI': 'y',
        'DRM_AMDGPU_CIK': 'y',
        'DRM_AMDGPU_USERPTR': 'y',
        'DRM_AMD_DC': 'y',
        'DRM_AMD_DC_FP': 'y',
        'DRM_NOUVEAU': 'm',
        'DRM_NOUVEAU_BACKLIGHT': 'y',
        'DRM_MGAG200': 'm',
        'DRM_AST': 'm',
        'DRM_UDL': 'm',
        'DRM_GUD': 'm',
        'DRM_CIRRUS_QEMU': 'm',
        'SSB': 'm',
        'SSB_PCIHOST': 'y',
        'SSB_PCMCIAHOST': 'y',
        'SSB_SDIOHOST': 'y',
        'BCMA': 'm',
        'BCMA_HOST_PCI': 'y',
        'PCCARD': 'm',
        'PCMCIA': 'm',
        'PCMCIA_LOAD_CIS': 'y',
        'CARDBUS': 'y',
        'YENTA': 'm',
        'YENTA_O2': 'y',
        'YENTA_RICOH': 'y',
        'YENTA_TI': 'y',
        'YENTA_ENE_TUNE': 'y',
        'YENTA_TOSHIBA': 'y',
        'FIREWIRE': 'm',
        'FIREWIRE_OHCI': 'm',
        'FIREWIRE_SBP2': 'm',
        'MEMSTICK': 'm',
        'MSPRO_BLOCK': 'm',
        'MS_BLOCK': 'm',
        'SONY_LAPTOP': 'm',
        'SONYPI_COMPAT': 'y',
        'USB_GSPCA': 'm',
    },
    'full': {
        **MODERN_PLATFORM_OVERRIDES,
        'LOCALVERSION': '"-tapeos-full"',
        'DRM_NOUVEAU': 'm',
        'DRM_NOUVEAU_BACKLIGHT': 'y',
        'DRM_NOUVEAU_SVM': 'y',
        'TYPEC_NVIDIA_ALTMODE': 'm',
        'I2C_NVIDIA_GPU': 'm',
        'NVIDIA_WMI_EC_BACKLIGHT': 'm',
        'MXM_WMI': 'm',
        'DRM_AMDGPU': 'm',
        'DRM_AMDGPU_SI': 'y',
        'DRM_AMDGPU_CIK': 'y',
        'DRM_AMDGPU_USERPTR': 'y',
        'DRM_AMD_ACP': 'y',
        'DRM_AMD_DC': 'y',
        'DRM_AMD_DC_FP': 'y',
        'HSA_AMD': 'y',
        'HSA_AMD_SVM': 'y',
        'HSA_AMD_P2P': 'y',
        'DRM_RADEON': 'm',
        'DRM_I915': 'm',
        'DRM_I915_DP_TUNNEL': 'y',
        'DRM_XE': 'm',
        'DRM_XE_DISPLAY': 'y',
        'DRM_XE_DP_TUNNEL': 'y',
        'DRM_XE_GPUSVM': 'y',
        'INTEL_PMT_CLASS': 'm',
        'INTEL_PMT_TELEMETRY': 'm',
        'INTEL_PMT_CRASHLOG': 'm',
        'DRM_AST': 'm',
        'DRM_MGAG200': 'm',
        'DRM_UDL': 'm',
        'DRM_GUD': 'm',
        'MD': 'y',
        'BLK_DEV_MD': 'm',
        'MD_RAID0': 'm',
        'MD_RAID1': 'm',
        'MD_RAID10': 'm',
        'MD_RAID456': 'm',
        'MEGARAID_SAS': 'm',
        'SCSI_MPT3SAS': 'm',
        'SCSI_AACRAID': 'm',
        'SCSI_HPSA': 'm',
        'SSB': 'm',
        'BCMA': 'm',
    },
}

REQUIRED_PER_EDITION = {
    'free': [
        'ANDROID_BINDER_IPC', 'BLK_DEV_NVME', 'SATA_AHCI', 'ATA_PIIX', 'FB_VESA',
        'SQUASHFS', 'ISO9660_FS', 'OVERLAY_FS', 'EROFS_FS', 'EXT4_FS',
        'DRM_I915', 'DRM_RADEON', 'DRM_AMDGPU', 'DRM_NOUVEAU',
        'IWLWIFI', 'IWLDVM', 'IWLMVM', 'ATH9K', 'B43', 'RT2800PCI', 'R8169', 'E1000E',
        'SND_HDA_INTEL', 'SND_INTEL8X0',
    ],
    'full': [
        'ANDROID_BINDER_IPC', 'BLK_DEV_NVME', 'VMD', 'EROFS_FS', 'EXT4_FS',
        'DRM_NOUVEAU', 'DRM_AMDGPU', 'DRM_AMD_DC', 'DRM_XE', 'DRM_I915',
        'IWLWIFI', 'IWLMVM', 'IWLMLD', 'ATH12K', 'RTW89', 'BT_QCA', 'BT_INTEL_PCIE', 'R8169', 'IGC',
        'SOUNDWIRE_INTEL', 'SND_SOC_AMD_SOUNDWIRE', 'VIDEO_INTEL_IPU6', 'USB4',
    ],
}


def parse_config(text: str) -> dict[str, str]:
    values: dict[str, str] = {}
    for line in text.splitlines():
        m = re.match(r'^CONFIG_([A-Za-z0-9_]+)=(.*)$', line)
        if m:
            values[m.group(1)] = m.group(2)
            continue
        m = re.match(r'^# CONFIG_([A-Za-z0-9_]+) is not set$', line)
        if m:
            values[m.group(1)] = 'n'
    return values


def render_config(values: dict[str, str]) -> str:
    out = []
    for k, v in values.items():
        if v == 'n':
            out.append(f'# CONFIG_{k} is not set\n')
        else:
            out.append(f'CONFIG_{k}={v}\n')
    return ''.join(out)


def main() -> None:
    parser = argparse.ArgumentParser(description='Generate or check 2-edition TapeOS kernel .config files (free and full).')
    parser.add_argument('--edition', choices=('free', 'full', 'igpu', 'dgpu'), help='Target edition')
    parser.add_argument('--ksrc', type=pathlib.Path, default=None, help='Kernel source root for Kconfig auto-discovery')
    parser.add_argument('--check', choices=('free', 'full', 'igpu', 'dgpu'), help='Verify resolved .config for edition')
    parser.add_argument('paths', nargs='+', help='BASE.config OUT.config (or RESOLVED.config with --check)')
    args = parser.parse_args()

    if args.check:
        ed = 'full' if args.check in ('igpu', 'dgpu') else args.check
        resolved = parse_config(pathlib.Path(args.paths[0]).read_text())
        want = {**COMMON_OVERRIDES, **EDITION_OVERRIDES[ed]}
        bad = {}
        for k in REQUIRED_PER_EDITION[ed]:
            expected = want.get(k, 'm')
            actual = resolved.get(k, 'n')
            if actual != expected and not (expected == 'm' and actual == 'y'):
                bad[k] = f'got {actual}, want {expected}'
        print(f'[{ed}] required check: {"OK" if not bad else bad}')
        mod_cnt = sum(1 for v in resolved.values() if v == 'm')
        builtin_cnt = sum(1 for v in resolved.values() if v == 'y')
        print(f'[{ed}] resolved symbols: {mod_cnt} modular (=m), {builtin_cnt} built-in (=y)')
        if bad:
            sys.exit(1)
        return

    if not args.edition or len(args.paths) != 2:
        parser.error('Provide --edition <free|full> BASE.config OUT.config')

    ed = 'full' if args.edition in ('igpu', 'dgpu') else args.edition
    values = parse_config(pathlib.Path(args.paths[0]).read_text())

    if args.ksrc and args.ksrc.exists():
        auto_syms = scan_kconfig_dirs(args.ksrc, EDITION_SCAN_DIRS[ed])
        for k, v in auto_syms.items():
            if values.get(k) == 'y' and v == 'm':
                continue
            values[k] = v
        print(f'[{ed}] Kconfig scan enabled {len(auto_syms)} candidate driver/menu symbols from {len(EDITION_SCAN_DIRS[ed])} subtrees')

    values.update(COMMON_OVERRIDES)
    values.update(EDITION_OVERRIDES[ed])

    pathlib.Path(args.paths[1]).write_text(render_config(values))
    print(f'[{ed}] wrote {args.paths[1]} ({len(values)} total symbols)')


if __name__ == '__main__':
    main()
