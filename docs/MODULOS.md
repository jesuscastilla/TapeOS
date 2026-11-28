# Modulos del Kernel por Edicion — TapeOS (docs/MODULOS.md)

> Generado automaticamente por `tools/gen_module_report.py` a partir de
> `framework/editions/{free,igpu,dgpu}/MODULES.txt` y de los 67 perfiles de
> `framework/profiles/`. Sirve para saber que modulos faltan en cada edicion e
> irlos integrando en los kernels (`framework/kernel/configure_editions.py`).

## Resumen de ediciones

| Edicion | Kernel | Modulos compilados |
|---|---|---|
| `free` | `6.18.21-tapeos-free` | 2334 |
| `igpu` | `6.18.21-tapeos-igpu` | 1995 |
| `dgpu` | `6.18.21-tapeos-dgpu` | 2126 |

## Modulos requeridos por cada perfil y su estado por edicion

Leyenda: `SI` = el modulo existe en esa edicion; `--` = falta (pendiente de integrar).

### `audio/audio-amd-acp`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `soundwire_amd` | -- | -- | -- |
| `soundwire_bus` | -- | -- | -- |

### `audio/audio-intel-hda`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `snd_hda_codec_generic` | -- | -- | -- |
| `snd_hda_codec_hdmi` | -- | -- | -- |
| `snd_hda_codec_realtek` | -- | -- | -- |

### `audio/audio-intel-sof-soundwire`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `snd_soc_rt700` | -- | -- | -- |
| `snd_soc_rt711` | -- | -- | -- |
| `snd_soc_rt711_sdca` | -- | -- | -- |
| `soundwire_bus` | -- | -- | -- |

### `audio/audio-legacy-pci-ac97`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `snd_ac97_codec` | -- | -- | -- |
| `snd_mpu401_uart` | -- | -- | -- |
| `snd_rawmidi` | -- | -- | -- |

### `audio/audio-usb-dac`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `snd_hwdep` | -- | -- | -- |
| `snd_usb_audio` | -- | -- | -- |
| `snd_usbmidi_lib` | -- | -- | -- |

### `bt/bt-broadcom-apple`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `bcm203x` | SI | SI | SI |
| `bluetooth` | SI | SI | SI |
| `bnep` | SI | SI | SI |
| `btbcm` | SI | SI | SI |
| `btsdio` | SI | SI | SI |
| `btusb` | SI | SI | SI |
| `hci_bcm4377` | SI | SI | SI |
| `hci_uart` | SI | SI | SI |
| `hidp` | SI | SI | SI |
| `rfcomm` | SI | SI | SI |
| `rfkill` | -- | -- | -- |

### `bt/bt-intel`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `bluetooth` | SI | SI | SI |
| `bnep` | SI | SI | SI |
| `btbcm` | SI | SI | SI |
| `btintel` | SI | SI | SI |
| `btintel_pcie` | SI | SI | SI |
| `btusb` | SI | SI | SI |
| `hidp` | SI | SI | SI |
| `rfcomm` | SI | SI | SI |
| `rfkill` | -- | -- | -- |

### `bt/bt-mediatek`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `bluetooth` | SI | SI | SI |
| `bnep` | SI | SI | SI |
| `btmtk` | SI | SI | SI |
| `btmtksdio` | SI | SI | SI |
| `btmtkuart` | SI | SI | SI |
| `btusb` | SI | SI | SI |
| `hidp` | SI | SI | SI |
| `rfcomm` | SI | SI | SI |
| `rfkill` | -- | -- | -- |

### `bt/bt-qualcomm`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `ath3k` | SI | SI | SI |
| `bluetooth` | SI | SI | SI |
| `bnep` | SI | SI | SI |
| `btqca` | SI | SI | SI |
| `btusb` | SI | SI | SI |
| `hci_uart` | SI | SI | SI |
| `hidp` | SI | SI | SI |
| `rfcomm` | SI | SI | SI |
| `rfkill` | -- | -- | -- |

### `bt/bt-realtek`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `bluetooth` | SI | SI | SI |
| `bnep` | SI | SI | SI |
| `btrtl` | SI | SI | SI |
| `btusb` | SI | SI | SI |
| `hci_uart` | SI | SI | SI |
| `hidp` | SI | SI | SI |
| `rfcomm` | SI | SI | SI |
| `rfkill` | -- | -- | -- |

### `cpu/cpu-amd-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `acpi_cpufreq` | -- | -- | -- |
| `fam15h_power` | SI | SI | SI |
| `k10temp` | SI | SI | SI |
| `k8temp` | SI | SI | SI |
| `powernow_k8` | -- | -- | -- |
| `sp5100_tco` | -- | -- | -- |

### `cpu/cpu-amd-zen`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `aesni_intel` | -- | -- | -- |
| `amd_3d_vcache` | SI | SI | SI |
| `amd_hsmp` | SI | SI | SI |
| `amd_pmc` | -- | -- | -- |
| `amd_pmf` | -- | -- | -- |
| `ccp` | -- | -- | -- |
| `crc32c_intel` | -- | -- | -- |
| `ghash_clmulni_intel` | -- | -- | -- |
| `k10temp` | SI | SI | SI |
| `sha256_ssse3` | -- | -- | -- |
| `sp5100_tco` | -- | -- | -- |

### `cpu/cpu-intel-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `acpi_cpufreq` | -- | -- | -- |
| `aesni_intel` | -- | -- | -- |
| `coretemp` | SI | SI | SI |
| `crc32c_intel` | -- | -- | -- |
| `ghash_clmulni_intel` | -- | -- | -- |
| `iTCO_wdt` | -- | -- | -- |
| `intel_ips` | SI | SI | SI |
| `lpc_ich` | -- | -- | -- |

### `cpu/cpu-intel-modern`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `\` | -- | -- | -- |
| `aesni_intel` | -- | -- | -- |
| `coretemp` | SI | SI | SI |
| `crc32c_intel` | -- | -- | -- |
| `ghash_clmulni_intel` | -- | -- | -- |
| `intel_pch_thermal` | -- | -- | -- |
| `sha256_ssse3` | -- | -- | -- |
| `x86_pkg_temp_thermal` | SI | SI | SI |

### `gpu/gpu-amd-dgpu-modern`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `drm_buddy` | SI | SI | SI |
| `drm_display_helper` | SI | SI | SI |
| `drm_exec` | SI | SI | SI |
| `drm_suballoc_helper` | SI | SI | SI |
| `drm_ttm_helper` | SI | SI | SI |
| `i2c_algo_bit` | -- | -- | -- |

### `gpu/gpu-amd-gcn-si-cik`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `drm_buddy` | SI | SI | SI |
| `drm_display_helper` | SI | SI | SI |
| `drm_exec` | SI | SI | SI |
| `drm_suballoc_helper` | SI | SI | SI |
| `drm_ttm_helper` | SI | SI | SI |
| `i2c_algo_bit` | -- | -- | -- |

### `gpu/gpu-amd-igpu`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `drm_buddy` | SI | SI | SI |
| `drm_display_helper` | SI | SI | SI |
| `drm_exec` | SI | SI | SI |
| `drm_suballoc_helper` | SI | SI | SI |
| `drm_ttm_helper` | SI | SI | SI |
| `i2c_algo_bit` | -- | -- | -- |

### `gpu/gpu-amd-radeon-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `drm_display_helper` | SI | SI | SI |
| `drm_suballoc_helper` | SI | SI | SI |
| `drm_ttm_helper` | SI | SI | SI |
| `i2c_algo_bit` | -- | -- | -- |
| `radeon` | SI | SI | SI |
| `video` | SI | SI | SI |

### `gpu/gpu-hybrid-optimus`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `amdgpu` | SI | SI | SI |
| `i915` | SI | SI | SI |
| `mxm_wmi` | -- | -- | -- |
| `nouveau` | SI | -- | SI |
| `nvidia_wmi_ec_backlight` | -- | -- | -- |
| `video` | SI | SI | SI |
| `xe` | SI | SI | SI |

### `gpu/gpu-intel-arc-dgpu`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `mei` | SI | SI | SI |
| `mei_gsc` | -- | -- | -- |
| `mei_gsc_proxy` | SI | SI | SI |
| `mei_hdcp` | SI | SI | SI |
| `mei_me` | -- | -- | -- |
| `mei_pxp` | SI | SI | SI |

### `gpu/gpu-intel-gma500`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `drm_kms_helper` | -- | -- | -- |
| `gma500_gfx` | SI | -- | -- |
| `i2c_algo_bit` | -- | -- | -- |
| `video` | SI | SI | SI |

### `gpu/gpu-intel-i915-gen9plus`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `drm_buddy` | SI | SI | SI |
| `drm_display_helper` | SI | SI | SI |
| `i2c_algo_bit` | -- | -- | -- |
| `i915` | SI | SI | SI |
| `mei` | SI | SI | SI |
| `mei_hdcp` | SI | SI | SI |
| `mei_me` | -- | -- | -- |
| `mei_pxp` | SI | SI | SI |
| `video` | SI | SI | SI |

### `gpu/gpu-intel-i915-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `drm_buddy` | SI | SI | SI |
| `drm_display_helper` | SI | SI | SI |
| `i2c_algo_bit` | -- | -- | -- |
| `i915` | SI | SI | SI |
| `intel_gtt` | -- | -- | -- |
| `video` | SI | SI | SI |

### `gpu/gpu-intel-xe`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `mei` | SI | SI | SI |
| `mei_gsc` | -- | -- | -- |
| `mei_gsc_proxy` | SI | SI | SI |
| `mei_hdcp` | SI | SI | SI |
| `mei_me` | -- | -- | -- |
| `mei_pxp` | SI | SI | SI |

### `gpu/gpu-nvidia-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `drm_display_helper` | SI | SI | SI |
| `drm_exec` | SI | SI | SI |
| `drm_gpuvm` | SI | SI | SI |
| `drm_ttm_helper` | SI | SI | SI |
| `i2c_algo_bit` | -- | -- | -- |
| `mxm_wmi` | -- | -- | -- |
| `wmi` | SI | SI | SI |

### `gpu/gpu-nvidia-maxwell-pascal`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `drm_display_helper` | SI | SI | SI |
| `drm_exec` | SI | SI | SI |
| `drm_gpuvm` | SI | SI | SI |
| `drm_ttm_helper` | SI | SI | SI |
| `i2c_algo_bit` | -- | -- | -- |
| `mxm_wmi` | -- | -- | -- |
| `wmi` | SI | SI | SI |

### `gpu/gpu-nvidia-turing-ada`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `drm_display_helper` | SI | SI | SI |
| `drm_exec` | SI | SI | SI |
| `drm_gpuvm` | SI | SI | SI |
| `drm_ttm_helper` | SI | SI | SI |
| `i2c_nvidia_gpu` | -- | -- | -- |
| `mxm_wmi` | -- | -- | -- |
| `typec_nvidia` | SI | SI | SI |
| `wmi` | SI | SI | SI |

### `gpu/gpu-usb-displaylink`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `gud` | SI | SI | SI |
| `udl` | SI | SI | SI |

### `gpu/gpu-virtual-guest`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `bochs` | SI | SI | SI |
| `hyperv_drm` | -- | -- | -- |
| `qxl` | SI | SI | SI |
| `vboxvideo` | SI | SI | SI |
| `virtio_gpu` | -- | -- | -- |
| `virtio_pci` | SI | SI | SI |
| `vmwgfx` | SI | SI | SI |

### `input/input-gaming-peripherals`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `ff_memless` | -- | -- | -- |
| `joydev` | SI | SI | SI |
| `uinput` | -- | -- | -- |

### `input/input-intel-thc`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `hid_multitouch` | -- | -- | -- |
| `intel_quicki2c` | -- | -- | -- |
| `intel_quickspi` | -- | -- | -- |
| `intel_thc` | -- | -- | -- |

### `input/input-ps2-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `gspca_main` | SI | -- | -- |
| `hid_alps` | -- | -- | -- |
| `psmouse` | -- | -- | -- |
| `serio_raw` | -- | -- | -- |
| `sermouse` | SI | SI | SI |
| `sparse_keymap` | -- | -- | -- |
| `uvcvideo` | -- | -- | -- |

### `input/input-touchpad-i2c-rmi`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `i2c_amd_mp2_pci` | -- | -- | -- |
| `i2c_amd_mp2_plat` | -- | -- | -- |
| `i2c_i801` | -- | -- | -- |
| `i2c_piix4` | -- | -- | -- |
| `i2c_smbus` | -- | -- | -- |

### `input/input-touchscreen-2in1`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `amd_sfh` | SI | SI | SI |
| `intel_ish_ipc` | -- | -- | -- |
| `intel_ishtp` | -- | -- | -- |
| `intel_ishtp_hid` | -- | -- | -- |

### `net/net-intel`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `e100` | SI | SI | SI |
| `e1000` | SI | SI | SI |
| `e1000e` | SI | SI | SI |
| `i40e` | SI | SI | SI |
| `ice` | SI | SI | SI |
| `igb` | SI | SI | SI |
| `igc` | SI | SI | SI |
| `ixgbe` | SI | SI | SI |
| `pps_core` | SI | SI | SI |
| `ptp` | SI | SI | SI |

### `net/net-legacy-pci`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `cicada` | SI | SI | SI |
| `davicom` | SI | SI | SI |
| `lxt` | SI | SI | SI |
| `mii` | SI | SI | SI |
| `national` | SI | SI | SI |
| `ste10Xp` | SI | SI | SI |
| `vitesse` | SI | SI | SI |

### `net/net-qualcomm-marvell-broadcom`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `aquantia` | SI | SI | SI |
| `at803x` | SI | SI | SI |
| `broadcom` | SI | SI | SI |
| `icplus` | SI | SI | SI |
| `marvell` | SI | SI | SI |
| `marvell10g` | SI | SI | SI |
| `micrel` | SI | SI | SI |
| `smsc` | SI | SI | SI |

### `net/net-realtek`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `8139cp` | SI | SI | SI |
| `8139too` | SI | SI | SI |
| `;;` | -- | -- | -- |
| `mii` | SI | SI | SI |
| `motorcomm` | SI | SI | SI |
| `r8169` | SI | SI | SI |
| `realtek` | SI | SI | SI |

### `net/net-usb-tethering`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `cdc_eem` | SI | SI | SI |
| `cdc_ether` | SI | SI | SI |
| `cdc_mbim` | SI | SI | SI |
| `cdc_ncm` | SI | SI | SI |
| `ipheth` | SI | SI | SI |
| `mii` | SI | SI | SI |
| `rndis_host` | SI | SI | SI |
| `usbnet` | SI | SI | SI |

### `platform/platform-acer-msi`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `sparse_keymap` | -- | -- | -- |
| `wmi` | SI | SI | SI |
| `wmi_bmof` | -- | -- | -- |

### `platform/platform-asus-rog`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `firmware_attributes_class` | SI | SI | SI |
| `sparse_keymap` | -- | -- | -- |
| `wmi` | SI | SI | SI |
| `wmi_bmof` | -- | -- | -- |

### `platform/platform-dell-alienware`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `dcdbas` | SI | SI | SI |
| `dell_laptop` | -- | -- | -- |
| `dell_smbios` | -- | -- | -- |
| `dell_wmi` | -- | -- | -- |
| `dell_wmi_descriptor` | -- | -- | -- |
| `wmi` | SI | SI | SI |
| `wmi_bmof` | -- | -- | -- |

### `platform/platform-desktop-pc`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `uinput` | -- | -- | -- |
| `wmi` | SI | SI | SI |
| `wmi_bmof` | -- | -- | -- |

### `platform/platform-hp-omen`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `firmware_attributes_class` | SI | SI | SI |
| `sparse_keymap` | -- | -- | -- |
| `wmi` | SI | SI | SI |
| `wmi_bmof` | -- | -- | -- |

### `platform/platform-lenovo-thinkpad`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `firmware_attributes_class` | SI | SI | SI |
| `sparse_keymap` | -- | -- | -- |
| `wmi` | SI | SI | SI |
| `wmi_bmof` | -- | -- | -- |

### `platform/platform-sony-vaio-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `sparse_keymap` | -- | -- | -- |
| `wmi` | SI | SI | SI |
| `wmi_bmof` | -- | -- | -- |

### `platform/platform-surface-apple-handheld`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `sparse_keymap` | -- | -- | -- |
| `wmi` | SI | SI | SI |
| `wmi_bmof` | -- | -- | -- |

### `storage/storage-emmc-ufs-cardreader`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `cqhci` | SI | SI | SI |
| `mmc_block` | -- | -- | -- |
| `mmc_core` | -- | -- | -- |

### `storage/storage-filesystems`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `btrfs` | SI | SI | SI |
| `exfat` | SI | SI | SI |
| `f2fs` | SI | SI | SI |
| `fuse` | -- | -- | -- |
| `isofs` | -- | -- | -- |
| `ntfs3` | SI | SI | SI |
| `overlay` | -- | -- | -- |
| `squashfs` | -- | -- | -- |
| `udf` | SI | SI | SI |
| `virtiofs` | SI | SI | SI |
| `xfs` | SI | SI | SI |

### `storage/storage-legacy-ide-pata`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `ata_generic` | -- | -- | -- |
| `ata_piix` | -- | -- | -- |
| `pata_acpi` | SI | -- | -- |

### `storage/storage-nvme-vmd`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `nvme` | -- | -- | -- |
| `nvme_core` | -- | -- | -- |
| `vmd` | -- | -- | -- |

### `storage/storage-sata-ahci`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `ahci` | -- | -- | -- |
| `libahci` | -- | -- | -- |
| `sd_mod` | -- | -- | -- |
| `sr_mod` | -- | -- | -- |

### `wifi/wifi-atheros-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `ath` | SI | SI | SI |
| `ath5k` | SI | SI | SI |
| `ath6kl_core` | SI | SI | SI |
| `ath6kl_sdio` | SI | SI | SI |
| `ath6kl_usb` | SI | SI | SI |
| `ath9k` | SI | SI | SI |
| `ath9k_common` | SI | SI | SI |
| `ath9k_htc` | SI | SI | SI |
| `ath9k_hw` | SI | SI | SI |
| `carl9170` | SI | SI | SI |
| `cfg80211` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |

### `wifi/wifi-broadcom`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `bcma` | SI | SI | SI |
| `brcmutil` | SI | SI | SI |
| `cfg80211` | SI | SI | SI |
| `cordic` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |
| `ssb` | SI | SI | SI |

### `wifi/wifi-intel-ac-n`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `cfg80211` | SI | SI | SI |
| `iwlmvm` | SI | SI | SI |
| `iwlwifi` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |

### `wifi/wifi-intel-ax-be`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `cfg80211` | SI | SI | SI |
| `iwlmld` | SI | SI | SI |
| `iwlmvm` | SI | SI | SI |
| `iwlwifi` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |

### `wifi/wifi-intel-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `cfg80211` | SI | SI | SI |
| `iwl3945` | SI | SI | SI |
| `iwl4965` | SI | SI | SI |
| `iwldvm` | SI | SI | SI |
| `iwllegacy` | -- | -- | -- |
| `iwlwifi` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |

### `wifi/wifi-marvell-other`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `cfg80211` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |

### `wifi/wifi-mediatek-mt792x`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `cfg80211` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |
| `mt76` | SI | SI | SI |
| `mt76_connac_lib` | -- | -- | -- |
| `mt792x_lib` | -- | -- | -- |
| `mt792x_usb` | -- | -- | -- |

### `wifi/wifi-mediatek-ralink-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `cfg80211` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |

### `wifi/wifi-qualcomm-ath10k`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `ath` | SI | SI | SI |
| `ath10k_core` | SI | SI | SI |
| `ath10k_pci` | SI | SI | SI |
| `ath10k_sdio` | SI | SI | SI |
| `ath10k_usb` | SI | SI | SI |
| `cfg80211` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |

### `wifi/wifi-qualcomm-ath11k`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `ath11k` | SI | SI | SI |
| `ath11k_pci` | SI | SI | SI |
| `cfg80211` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `mhi` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |
| `qmi_helpers` | SI | SI | SI |
| `qrtr` | SI | SI | SI |
| `qrtr_mhi` | -- | -- | -- |

### `wifi/wifi-qualcomm-ath12k`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `;;` | -- | -- | -- |
| `ath12k` | SI | SI | SI |
| `cfg80211` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `mhi` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |
| `qmi_helpers` | SI | SI | SI |
| `qrtr` | SI | SI | SI |
| `qrtr_mhi` | -- | -- | -- |

### `wifi/wifi-realtek-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `cfg80211` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |
| `rtl_pci` | SI | SI | SI |
| `rtl_usb` | SI | SI | SI |
| `rtlwifi` | SI | SI | SI |

### `wifi/wifi-realtek-rtw88`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `cfg80211` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |
| `rtw88_core` | SI | SI | SI |
| `rtw88_pci` | SI | SI | SI |
| `rtw88_sdio` | SI | SI | SI |
| `rtw88_usb` | SI | SI | SI |

### `wifi/wifi-realtek-rtw89`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `\` | -- | -- | -- |
| `cfg80211` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |
| `rtw89_core` | SI | SI | SI |
| `rtw89_pci` | SI | SI | SI |
| `rtw89_usb` | SI | SI | SI |

## Inventario por subsistema

| Subsistema | Modulos (compartidos entre las 3 ediciones) |
|---|---|
| `accel` | `intel_vpu` |
| `acpi` | `fan`, `platform_profile`, `video` |
| `android` | `binder_alloc_kunit` |
| `ata` | `acard-ahci`, `ahci_ceva`, `ahci_dwc`, `ahci_platform`, `libahci_platform`, `pata_acpi`, `pata_ali`, `pata_amd`, `pata_artop`, `pata_atiixp`, `pata_cmd640`, `pata_cmd64x`, `pata_cypress`, `pata_efar`, `pata_hpt366`, `pata_hpt37x`, `pata_hpt3x2n`, `pata_hpt3x3`, `pata_it8213`, `pata_it821x`, `pata_jmicron`, `pata_marvell`, `pata_mpiix`, `pata_netcell`, `pata_ninja32`, `pata_ns87410`, `pata_ns87415`, `pata_of_platform`, `pata_oldpiix`, `pata_opti`, `pata_optidma`, `pata_pcmcia`, `pata_pdc2027x`, `pata_pdc202xx_old`, `pata_piccolo`, `pata_platform`, `pata_radisys`, `pata_rdc`, `pata_rz1000`, `pata_sch`, ... (+21) |
| `base` | `regmap-i3c`, `regmap-kunit`, `regmap-ram`, `regmap-raw-ram`, `regmap-sdw`, `regmap-sdw-mbq` |
| `bcma` | `bcma` |
| `block` | `virtio_blk`, `zram` |
| `bluetooth` | `ath3k`, `bcm203x`, `bfusb`, `bluecard_cs`, `bpa10x`, `bt3c_cs`, `btbcm`, `btintel`, `btintel_pcie`, `btmrvl`, `btmrvl_sdio`, `btmtk`, `btmtksdio`, `btmtkuart`, `btnxpuart`, `btqca`, `btrsi`, `btrtl`, `btsdio`, `btusb`, `dtl1_cs`, `hci_bcm4377`, `hci_nokia`, `hci_uart`, `virtio_bt` |
| `bus` | `mhi`, `mhi_pci_generic` |
| `char` | `intel-gtt`, `nvram`, `virtio_console` |
| `clk` | `clk-tps68470`, `clk_kunit_helpers` |
| `connector` | `cn` |
| `firewire` | `firewire-core`, `firewire-net`, `firewire-ohci`, `firewire-sbp2`, `nosy` |
| `firmware` | `cs_dsp` |
| `gnss` | `gnss` |
| `gpio` | `gpio-amd-fch`, `gpio-tps68470` |
| `gpu` | `amdgpu`, `amdxcp`, `ast`, `aux-bridge`, `bochs`, `ch7006`, `cirrus-qemu`, `drm_buddy`, `drm_display_helper`, `drm_exec`, `drm_gpusvm_helper`, `drm_gpuvm`, `drm_panel_backlight_quirks`, `drm_suballoc_helper`, `drm_ttm_helper`, `drm_vram_helper`, `gma500_gfx`, `gpu-sched`, `gud`, `i915`, `mgag200`, `nouveau`, `qxl`, `radeon`, `sil164`, `udl`, `vboxvideo`, `virtio-gpu`, `vmwgfx`, `xe` |
| `hid` | `amd_sfh`, `hid-a4tech`, `hid-accutouch`, `hid-alps`, `hid-appleir`, `hid-appletb-bl`, `hid-appletb-kbd`, `hid-asus`, `hid-aureal`, `hid-axff`, `hid-belkin`, `hid-betopff`, `hid-bigbenff`, `hid-cherry`, `hid-chicony`, `hid-cmedia`, `hid-corsair`, `hid-corsair-void`, `hid-cougar`, `hid-cp2112`, `hid-creative-sb0540`, `hid-cypress`, `hid-dr`, `hid-elan`, `hid-elo`, `hid-emsff`, `hid-evision`, `hid-ezkey`, `hid-ft260`, `hid-gaff`, `hid-gembird`, `hid-gfrm`, `hid-glorious`, `hid-goodix-spi`, `hid-google-hammer`, `hid-google-stadiaff`, `hid-gt683r`, `hid-gyration`, `hid-holtek-kbd`, `hid-holtek-mouse`, ... (+74) |
| `hwmon` | `abituguru`, `abituguru3`, `acbel-fsg032`, `acpi_power_meter`, `ad7314`, `ad7414`, `ad7418`, `adc128d818`, `adcxx`, `adm1025`, `adm1026`, `adm1029`, `adm1031`, `adm1177`, `adm1266`, `adm1275`, `adm9240`, `adp1050`, `ads7828`, `ads7871`, `adt7310`, `adt7410`, `adt7411`, `adt7462`, `adt7470`, `adt7475`, `adt7x10`, `aht10`, `amc6821`, `applesmc`, `aquacomputer_d5next`, `as370-hwmon`, `asb100`, `asc7621`, `asus-ec-sensors`, `asus_atk0110`, `asus_rog_ryujin`, `asus_wmi_sensors`, `atxp1`, `axi-fan-control`, ... (+218) |
| `i2c` | `i2c-algo-bit`, `i2c-algo-pca`, `i2c-ali1535`, `i2c-ali1563`, `i2c-ali15x3`, `i2c-amd-asf-plat`, `i2c-amd-mp2-pci`, `i2c-amd-mp2-plat`, `i2c-amd756`, `i2c-amd8111`, `i2c-cbus-gpio`, `i2c-ccgx-ucsi`, `i2c-cp2615`, `i2c-cros-ec-tunnel`, `i2c-designware-pci`, `i2c-diolan-u2c`, `i2c-emev2`, `i2c-gpio`, `i2c-i801`, `i2c-isch`, `i2c-ismt`, `i2c-mchp-pci1xxxx`, `i2c-mlxcpld`, `i2c-mux`, `i2c-nforce2`, `i2c-nvidia-gpu`, `i2c-ocores`, `i2c-pca-platform`, `i2c-piix4`, `i2c-rk3x`, `i2c-robotfuzz-osif`, `i2c-scmi`, `i2c-simtec`, `i2c-sis5595`, `i2c-sis630`, `i2c-sis96x`, `i2c-smbus`, `i2c-taos-evm`, `i2c-tiny-usb`, `i2c-via`, ... (+5) |
| `iio` | `acpi-als`, `adis16080`, `adis16130`, `adis16136`, `adis16201`, `adis16209`, `adis16260`, `adis16400`, `adis16460`, `adis16475`, `adis16480`, `adis16550`, `adis_lib`, `adjd_s311`, `adux1020`, `adxl313_core`, `adxl313_i2c`, `adxl313_spi`, `adxl355_core`, `adxl355_i2c`, `adxl355_spi`, `adxl367`, `adxl367_i2c`, `adxl367_spi`, `adxl372`, `adxl372_i2c`, `adxl372_spi`, `adxl380`, `adxl380_i2c`, `adxl380_spi`, `adxrs290`, `adxrs450`, `af8133j`, `ak8974`, `ak8975`, `al3000a`, `al3010`, `al3320a`, `als31300`, `apds9160`, ... (+195) |
| `input` | `a3d`, `acecad`, `ad714x`, `ad714x-i2c`, `ad714x-spi`, `ad7877`, `ad7879`, `ad7879-i2c`, `ad7879-spi`, `adafruit-seesaw`, `adc-joystick`, `adi`, `ads7846`, `adxl34x`, `adxl34x-i2c`, `adxl34x-spi`, `aiptek`, `analog`, `apanel`, `appletouch`, `ar1021_i2c`, `as5011`, `ati_remote2`, `atlas_btns`, `atmel_captouch`, `atmel_mxt_ts`, `auo-pixcir-ts`, `aw86927`, `bcm5974`, `bma150`, `bu21013_ts`, `bu21029_ts`, `chipone_icn8318`, `chipone_icn8505`, `cm109`, `cma3000_d0x`, `cma3000_d0x_i2c`, `cobra`, `colibri-vf50-ts`, `cy8ctma140`, ... (+135) |
| `leds` | `leds-cros_ec`, `leds-gpio`, `simatic-ipc-leds`, `simatic-ipc-leds-gpio-apollolake`, `simatic-ipc-leds-gpio-core`, `simatic-ipc-leds-gpio-elkhartlake` |
| `md` | `bcache`, `dm-bio-prison`, `dm-cache`, `dm-cache-smq`, `dm-clone`, `dm-crypt`, `dm-delay`, `dm-dust`, `dm-ebs`, `dm-era`, `dm-flakey`, `dm-historical-service-time`, `dm-integrity`, `dm-io-affinity`, `dm-log`, `dm-log-userspace`, `dm-log-writes`, `dm-mirror`, `dm-multipath`, `dm-persistent-data`, `dm-queue-length`, `dm-raid`, `dm-region-hash`, `dm-round-robin`, `dm-service-time`, `dm-snapshot`, `dm-switch`, `dm-thin-pool`, `dm-unstripe`, `dm-vdo`, `dm-writecache`, `dm-zero`, `dm-zoned`, `linear`, `md-mod`, `raid0`, `raid1`, `raid10`, `raid456` |
| `media` | `dw9714`, `gspca_benq`, `gspca_conex`, `gspca_cpia1`, `gspca_dtcs033`, `gspca_etoms`, `gspca_finepix`, `gspca_gl860`, `gspca_jeilinj`, `gspca_jl2005bcd`, `gspca_kinect`, `gspca_konica`, `gspca_m5602`, `gspca_main`, `gspca_mars`, `gspca_mr97310a`, `gspca_nw80x`, `gspca_ov519`, `gspca_ov534`, `gspca_ov534_9`, `gspca_pac207`, `gspca_pac7302`, `gspca_pac7311`, `gspca_se401`, `gspca_sn9c2028`, `gspca_sn9c20x`, `gspca_sonixb`, `gspca_sonixj`, `gspca_spca1528`, `gspca_spca500`, `gspca_spca501`, `gspca_spca505`, `gspca_spca506`, `gspca_spca508`, `gspca_spca561`, `gspca_sq905`, `gspca_sq905c`, `gspca_sq930x`, `gspca_stk014`, `gspca_stk1135`, ... (+21) |
| `memstick` | `jmb38x_ms`, `memstick`, `ms_block`, `mspro_block`, `r592`, `rtsx_usb_ms`, `tifm_ms` |
| `mfd` | `cros_ec_dev`, `cs42l43`, `cs42l43-sdw`, `lpc_sch`, `simple-mfd-i2c` |
| `misc` | `alcor_pci`, `cb710`, `lis3lv02d`, `mei`, `mei-gsc`, `mei-me`, `mei-txe`, `mei-vsc`, `mei-vsc-hw`, `mei_gsc_proxy`, `mei_hdcp`, `mei_lb`, `mei_pxp`, `open-dice`, `rtsx_pci`, `rtsx_usb`, `tifm_7xx1`, `tifm_core`, `vcpu_stall_detector` |
| `mmc` | `alcor`, `cb710-mmc`, `cqhci`, `mmc_hsq`, `mmc_spi`, `mtk-sd`, `of_mmc_spi`, `rtsx_pci_sdmmc`, `rtsx_usb_sdmmc`, `sdhci`, `sdhci-acpi`, `sdhci-cadence`, `sdhci-milbeaut`, `sdhci-of-arasan`, `sdhci-of-at91`, `sdhci-of-dwcmshc`, `sdhci-pci`, `sdhci-pltfm`, `sdhci-uhs2`, `sdhci-xenon-driver`, `sdhci_f_sdh30`, `sdricoh_cs`, `tifm_sd`, `toshsd`, `usdhi6rol0`, `ushc`, `via-sdmmc`, `vub300`, `wbsd` |
| `net` | `3c574_cs`, `3c589_cs`, `3c59x`, `8139cp`, `8139too`, `8390`, `acenic`, `adin`, `adin1100`, `adm8211`, `air_en8811h`, `altera_tse`, `alx`, `amd`, `amd-xgbe`, `amd8111e`, `aqc111`, `aquantia`, `ar5523`, `as21xxx`, `asix`, `at76c50x-usb`, `at803x`, `ath`, `ath10k_core`, `ath10k_pci`, `ath10k_sdio`, `ath10k_usb`, `ath11k`, `ath11k_ahb`, `ath11k_pci`, `ath12k`, `ath5k`, `ath6kl_core`, `ath6kl_sdio`, `ath6kl_usb`, `ath9k`, `ath9k_common`, `ath9k_htc`, `ath9k_hw`, ... (+453) |
| `nucleo` | `6lowpan`, `8021q`, `9pnet`, `9pnet_fd`, `ac97_bus`, `acp_audio_dma`, `aesni-intel`, `async_memcpy`, `async_pq`, `async_raid6_recov`, `async_tx`, `async_xor`, `bluetooth`, `bnep`, `btrfs`, `can`, `can-bcm`, `can-gw`, `can-raw`, `cfg80211`, `cordic`, `crc-ccitt`, `crc-itu-t`, `crc32c-cryptoapi`, `crc7`, `crc8`, `cryptd`, `dev_addr_lists_test`, `exfat`, `ext4-inode-test`, `f2fs`, `failover`, `fat_test`, `ghash-clmulni-intel`, `hidp`, `ieee802154`, `ieee802154_6lowpan`, `ieee802154_socket`, `kunit`, `kunit-example-test`, ... (+357) |
| `of` | `of_kunit_helpers` |
| `pcmcia` | `i82092`, `pcmcia`, `pcmcia_core`, `pcmcia_rsrc`, `pd6729`, `yenta_socket` |
| `pinctrl` | `pinctrl-cs42l43`, `pinctrl-intel-platform` |
| `platform` | `acer-wireless`, `acer-wmi`, `acerhdf`, `adv_swbutton`, `alienware-wmi`, `amd-pmc`, `amd_3d_vcache`, `amd_hsmp`, `amd_isp4`, `amilo-rfkill`, `apple-gmux`, `asus-laptop`, `asus-nb-wmi`, `asus-tf103c-dock`, `asus-wireless`, `asus-wmi`, `barco-p50-gpio`, `chromeos_acpi`, `chromeos_laptop`, `chromeos_of_hw_prober`, `chromeos_privacy_screen`, `chromeos_pstore`, `chromeos_tbmc`, `classmate-laptop`, `compal-laptop`, `cros-ec-proto`, `cros-ec-sensorhub`, `cros-ec-typec`, `cros_ec`, `cros_ec_chardev`, `cros_ec_debugfs`, `cros_ec_i2c`, `cros_ec_ishtp`, `cros_ec_lightbar`, `cros_ec_lpcs`, `cros_ec_rpmsg`, `cros_ec_spi`, `cros_ec_sysfs`, `cros_ec_uart`, `cros_ec_vbc`, ... (+142) |
| `power` | `cros_charge-control`, `cros_peripheral_charger`, `pwrseq-core`, `surface_battery`, `surface_charger` |
| `powercap` | `intel_rapl_common`, `intel_rapl_msr`, `intel_rapl_tpmi` |
| `pps` | `pps_core` |
| `ptp` | `ptp` |
| `regulator` | `tps68470-regulator` |
| `rtc` | `rtc-wilco-ec`, `test_rtc_lib` |
| `scsi` | `aacraid`, `hpsa`, `megaraid_sas`, `mpt3sas`, `raid_class`, `scsi_transport_sas`, `virtio_scsi` |
| `soc` | `qmi_helpers` |
| `soundwire` | `soundwire-amd`, `soundwire-bus`, `soundwire-cadence`, `soundwire-generic-allocation`, `soundwire-intel`, `soundwire-qcom` |
| `spi` | `spi-cs42l43` |
| `ssb` | `ssb` |
| `thermal` | `acpi_thermal_rel`, `int3400_thermal`, `int3401_thermal`, `int3402_thermal`, `int3403_thermal`, `int3406_thermal`, `int340x_thermal_zone`, `intel_powerclamp`, `intel_soc_dts_iosf`, `intel_soc_dts_thermal`, `intel_tcc_cooling`, `platform_temperature_control`, `processor_thermal_device`, `processor_thermal_device_pci`, `processor_thermal_device_pci_legacy`, `processor_thermal_mbox`, `processor_thermal_power_floor`, `processor_thermal_rapl`, `processor_thermal_rfim`, `processor_thermal_soc_slider`, `processor_thermal_wt_hint`, `processor_thermal_wt_req`, `x86_pkg_temp_thermal` |
| `thunderbolt` | `thunderbolt` |
| `ufs` | `cdns-pltfrm`, `tc-dwc-g210`, `tc-dwc-g210-pci`, `tc-dwc-g210-pltfrm`, `ufshcd-core`, `ufshcd-dwc`, `ufshcd-pci`, `ufshcd-pltfrm` |
| `usb` | `aircable`, `anx7411`, `ark3116`, `belkin_sa`, `cdc-acm`, `cdc-wdm`, `ch341`, `cp210x`, `cros_ec_ucsi`, `cyberjack`, `cypress_m8`, `digi_acceleport`, `empeg`, `ezusb`, `f81232`, `f81534`, `fsa4480`, `ftdi_sio`, `fusb302`, `garmin_gps`, `gpio-sbu-mux`, `hd3ss3220`, `intel_pmc_mux`, `io_edgeport`, `io_ti`, `ipaq`, `ipw`, `ir-usb`, `it5205`, `iuu_phoenix`, `keyspan`, `keyspan_pda`, `kl5kusb105`, `kobil_sct`, `mct_u232`, `metro-usb`, `mos7720`, `mos7840`, `mxuport`, `navman`, ... (+61) |
| `virtio` | `virtio_balloon`, `virtio_dma_buf`, `virtio_input`, `virtio_pci`, `virtio_pci_legacy_dev`, `virtio_pci_modern_dev` |
| `watchdog` | `simatic-ipc-wdt` |

