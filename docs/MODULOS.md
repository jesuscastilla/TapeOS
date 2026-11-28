# Modulos del Kernel por Edicion — TapeOS (docs/MODULOS.md)

> Generado automaticamente por `tools/gen_module_report.py` a partir de
> `framework/editions/{free,igpu,dgpu}/MODULES.txt`, `modules.builtin` y de los 67 perfiles de
> `framework/profiles/`. Sirve para saber que modulos faltan en cada edicion e
> irlos integrando en los kernels (`framework/kernel/configure_editions.py`).

## Resumen de ediciones

| Edicion | Kernel | Modulos compilados (`.ko`) | Integrados (`=y`) |
|---|---|---|---|
| `free` | `6.18.21-tapeos-free` | 2334 | 660 |
| `igpu` | `6.18.21-tapeos-igpu` | 1995 | 661 |
| `dgpu` | `6.18.21-tapeos-dgpu` | 2126 | 663 |

## Modulos requeridos por cada perfil y su estado por edicion

Leyenda: `SI` = modulo `.ko` presente; `SI (=y)` = integrado en `vmlinux`; `--` = no incluido en esa edicion.

### `audio/audio-amd-acp`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `snd_acp3x_rn` | SI | SI | SI |
| `snd_acp63` | SI | SI | SI |
| `snd_acp70` | SI | SI | SI |
| `snd_acp_config` | SI | SI | SI |
| `snd_acp_pci` | SI | SI | SI |
| `snd_acp_rembrandt` | SI | SI | SI |
| `snd_hda_codec_hdmi` | SI (=y) | SI (=y) | SI (=y) |
| `snd_hda_codec_realtek` | -- | -- | -- |
| `snd_hda_intel` | SI (=y) | SI (=y) | SI (=y) |
| `snd_pci_acp3x` | SI | SI | SI |
| `snd_pci_acp5x` | SI | SI | SI |
| `snd_pci_acp6x` | SI | SI | SI |
| `snd_pci_ps` | SI | SI | SI |
| `snd_ps_sdw_dma` | SI | SI | SI |
| `snd_rn_pci_acp3x` | SI | SI | SI |
| `snd_soc_acp5x_mach` | SI | SI | SI |
| `snd_soc_acp6x_mach` | SI | SI | SI |
| `snd_soc_acp_rt5682_mach` | SI | SI | SI |
| `snd_soc_cs35l56_sdw` | SI | SI | SI |
| `snd_soc_dmic` | SI | SI | SI |
| `snd_soc_rt1316_sdw` | SI | SI | SI |
| `snd_soc_rt711_sdca` | SI | SI | SI |
| `snd_soc_rt712_sdca` | SI | SI | SI |
| `snd_sof_amd_acp` | SI | SI | SI |
| `snd_sof_amd_acp63` | SI | SI | SI |
| `snd_sof_amd_acp70` | SI | SI | SI |
| `snd_sof_amd_rembrandt` | SI | SI | SI |
| `snd_sof_amd_renoir` | SI | SI | SI |
| `snd_sof_amd_vangogh` | SI | SI | SI |
| `soundwire_amd` | SI | SI | SI |
| `soundwire_bus` | SI | SI | SI |

### `audio/audio-intel-hda`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `snd_hda_codec_analog` | SI | SI | SI |
| `snd_hda_codec_ca0132` | SI | SI | SI |
| `snd_hda_codec_cirrus` | -- | -- | -- |
| `snd_hda_codec_cmedia` | SI | SI | SI |
| `snd_hda_codec_conexant` | SI | SI | SI |
| `snd_hda_codec_cs8409` | SI | SI | SI |
| `snd_hda_codec_generic` | SI (=y) | SI (=y) | SI (=y) |
| `snd_hda_codec_hdmi` | SI (=y) | SI (=y) | SI (=y) |
| `snd_hda_codec_realtek` | -- | -- | -- |
| `snd_hda_codec_via` | SI | SI | SI |
| `snd_hda_intel` | SI (=y) | SI (=y) | SI (=y) |
| `snd_hda_scodec_component` | SI (=y) | SI (=y) | SI (=y) |
| `snd_hda_scodec_cs35l41_i2c` | SI | SI | SI |
| `snd_hda_scodec_cs35l41_spi` | SI | SI | SI |
| `snd_hda_scodec_cs35l56_i2c` | SI | SI | SI |
| `snd_hda_scodec_cs35l56_spi` | SI | SI | SI |
| `snd_hda_scodec_tas2781_i2c` | SI | SI | SI |
| `snd_hda_scodec_tas2781_spi` | SI | SI | SI |

### `audio/audio-intel-sof-soundwire`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `snd_soc_cs35l56_sdw` | SI | SI | SI |
| `snd_soc_cs42l42_sdw` | SI | SI | SI |
| `snd_soc_cs42l43` | SI | SI | SI |
| `snd_soc_cs42l43_sdw` | SI | SI | SI |
| `snd_soc_da7219` | SI | SI | SI |
| `snd_soc_dmic` | SI | SI | SI |
| `snd_soc_es8336` | -- | -- | -- |
| `snd_soc_hdac_hdmi` | -- | -- | -- |
| `snd_soc_intel_hda_dsp_common` | SI | SI | SI |
| `snd_soc_intel_sof_board_helpers` | SI | SI | SI |
| `snd_soc_max98357a` | SI | SI | SI |
| `snd_soc_max98373_i2c` | SI | SI | SI |
| `snd_soc_max98373_sdw` | SI | SI | SI |
| `snd_soc_max98390` | SI | SI | SI |
| `snd_soc_nau8825` | SI | SI | SI |
| `snd_soc_rt1308_sdw` | SI | SI | SI |
| `snd_soc_rt1316_sdw` | SI | SI | SI |
| `snd_soc_rt1318_sdw` | SI | SI | SI |
| `snd_soc_rt1320_sdw` | SI | SI | SI |
| `snd_soc_rt5682` | SI | SI | SI |
| `snd_soc_rt5682_i2c` | SI | SI | SI |
| `snd_soc_rt5682_sdw` | SI | SI | SI |
| `snd_soc_rt700` | SI | SI | SI |
| `snd_soc_rt711` | SI | SI | SI |
| `snd_soc_rt711_sdca` | SI | SI | SI |
| `snd_soc_rt712_sdca` | SI | SI | SI |
| `snd_soc_rt715` | SI | SI | SI |
| `snd_soc_rt715_sdca` | SI | SI | SI |
| `snd_soc_rt721_sdca` | SI | SI | SI |
| `snd_soc_rt722_sdca` | SI | SI | SI |
| `snd_soc_skl_hda_dsp` | SI | SI | SI |
| `snd_soc_sof_sdw` | SI | SI | SI |
| `snd_sof` | SI | SI | SI |
| `snd_sof_acpi` | SI | SI | SI |
| `snd_sof_intel_hda_common` | SI | SI | SI |
| `snd_sof_intel_hda_generic` | SI | SI | SI |
| `snd_sof_intel_hda_mlink` | SI | SI | SI |
| `snd_sof_pci` | SI | SI | SI |
| `snd_sof_pci_intel_icl` | SI | SI | SI |
| `snd_sof_pci_intel_lnl` | SI | SI | SI |
| `snd_sof_pci_intel_mtl` | SI | SI | SI |
| `snd_sof_pci_intel_tgl` | SI | SI | SI |
| `soundwire_bus` | SI | SI | SI |
| `soundwire_intel` | SI | SI | SI |

### `audio/audio-legacy-pci-ac97`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `snd_ac97_codec` | SI | -- | SI |
| `snd_ali5451` | -- | -- | -- |
| `snd_atiixp` | SI | -- | SI |
| `snd_ca0106` | SI | -- | SI |
| `snd_cmipci` | SI | -- | SI |
| `snd_cs4281` | SI | -- | SI |
| `snd_cs46xx` | SI | -- | SI |
| `snd_cs5535audio` | -- | -- | -- |
| `snd_ctxfi` | SI | -- | SI |
| `snd_emu10k1` | -- | -- | -- |
| `snd_ens1370` | SI | -- | SI |
| `snd_ens1371` | SI | -- | SI |
| `snd_es1938` | -- | -- | -- |
| `snd_es1968` | -- | -- | -- |
| `snd_ice1712` | -- | -- | -- |
| `snd_ice1724` | SI | -- | SI |
| `snd_intel8x0` | SI | -- | SI |
| `snd_maestro3` | -- | -- | -- |
| `snd_mpu401_uart` | SI | -- | SI |
| `snd_nm256` | SI | -- | SI |
| `snd_oxygen` | SI | -- | SI |
| `snd_oxygen_lib` | SI | -- | SI |
| `snd_rawmidi` | SI (=y) | SI (=y) | SI (=y) |
| `snd_sis7019` | -- | -- | -- |
| `snd_trident` | -- | -- | -- |
| `snd_via82xx` | SI | -- | SI |
| `snd_virtuoso` | SI | -- | SI |
| `snd_ymfpci` | SI | -- | SI |

### `audio/audio-usb-dac`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `snd_hwdep` | SI | SI | SI |
| `snd_usb_audio` | SI | SI | SI |
| `snd_usbmidi_lib` | SI | SI | SI |

### `bt/bt-broadcom-apple`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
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
| `rfkill` | SI (=y) | SI (=y) | SI (=y) |

### `bt/bt-intel`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `bluetooth` | SI | SI | SI |
| `bnep` | SI | SI | SI |
| `btbcm` | SI | SI | SI |
| `btintel` | SI | SI | SI |
| `btintel_pcie` | SI | SI | SI |
| `btusb` | SI | SI | SI |
| `hidp` | SI | SI | SI |
| `rfcomm` | SI | SI | SI |
| `rfkill` | SI (=y) | SI (=y) | SI (=y) |

### `bt/bt-mediatek`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `bluetooth` | SI | SI | SI |
| `bnep` | SI | SI | SI |
| `btmtk` | SI | SI | SI |
| `btmtksdio` | SI | SI | SI |
| `btmtkuart` | SI | SI | SI |
| `btusb` | SI | SI | SI |
| `hidp` | SI | SI | SI |
| `rfcomm` | SI | SI | SI |
| `rfkill` | SI (=y) | SI (=y) | SI (=y) |

### `bt/bt-qualcomm`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `ath3k` | SI | SI | SI |
| `bluetooth` | SI | SI | SI |
| `bnep` | SI | SI | SI |
| `btqca` | SI | SI | SI |
| `btusb` | SI | SI | SI |
| `hci_uart` | SI | SI | SI |
| `hidp` | SI | SI | SI |
| `rfcomm` | SI | SI | SI |
| `rfkill` | SI (=y) | SI (=y) | SI (=y) |

### `bt/bt-realtek`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `bluetooth` | SI | SI | SI |
| `bnep` | SI | SI | SI |
| `btrtl` | SI | SI | SI |
| `btusb` | SI | SI | SI |
| `hci_uart` | SI | SI | SI |
| `hidp` | SI | SI | SI |
| `rfcomm` | SI | SI | SI |
| `rfkill` | SI (=y) | SI (=y) | SI (=y) |

### `cpu/cpu-amd-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `acpi_cpufreq` | -- | -- | -- |
| `fam15h_power` | SI | SI | SI |
| `k10temp` | SI | SI | SI |
| `k8temp` | SI | SI | SI |
| `powernow_k8` | -- | -- | -- |
| `sp5100_tco` | -- | -- | -- |

### `cpu/cpu-amd-zen`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `aesni_intel` | SI | SI | SI |
| `amd_3d_vcache` | SI | SI | SI |
| `amd_hsmp` | SI | SI | SI |
| `amd_pmc` | SI | SI | SI |
| `amd_pmf` | -- | -- | -- |
| `ccp` | -- | -- | -- |
| `crc32c_intel` | -- | -- | -- |
| `ghash_clmulni_intel` | SI | SI | SI |
| `k10temp` | SI | SI | SI |
| `sha256_ssse3` | -- | -- | -- |
| `sp5100_tco` | -- | -- | -- |

### `cpu/cpu-intel-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `acpi_cpufreq` | -- | -- | -- |
| `aesni_intel` | SI | SI | SI |
| `coretemp` | SI | SI | SI |
| `crc32c_intel` | -- | -- | -- |
| `ghash_clmulni_intel` | SI | SI | SI |
| `iTCO_wdt` | -- | -- | -- |
| `intel_ips` | SI | SI | SI |
| `lpc_ich` | -- | -- | -- |

### `cpu/cpu-intel-modern`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `aesni_intel` | SI | SI | SI |
| `coretemp` | SI | SI | SI |
| `crc32c_intel` | -- | -- | -- |
| `ghash_clmulni_intel` | SI | SI | SI |
| `int3400_thermal` | SI | SI | SI |
| `int3403_thermal` | SI | SI | SI |
| `intel_pch_thermal` | SI (=y) | SI (=y) | SI (=y) |
| `intel_pmc_core` | SI | SI | SI |
| `intel_rapl_common` | SI | SI | SI |
| `intel_rapl_msr` | SI | SI | SI |
| `intel_vsec` | SI | SI | SI |
| `pmt_class` | SI | SI | SI |
| `pmt_telemetry` | SI | SI | SI |
| `processor_thermal_device_pci` | SI | SI | SI |
| `sha256_ssse3` | -- | -- | -- |
| `x86_pkg_temp_thermal` | SI | SI | SI |

### `gpu/gpu-amd-dgpu-modern`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `amdgpu` | SI | SI | SI |
| `drm_buddy` | SI | SI | SI |
| `drm_display_helper` | SI | SI | SI |
| `drm_exec` | SI | SI | SI |
| `drm_suballoc_helper` | SI | SI | SI |
| `drm_ttm_helper` | SI | SI | SI |
| `i2c_algo_bit` | SI | SI | SI |
| `video` | SI | SI | SI |

### `gpu/gpu-amd-gcn-si-cik`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `amdgpu` | SI | SI | SI |
| `drm_buddy` | SI | SI | SI |
| `drm_display_helper` | SI | SI | SI |
| `drm_exec` | SI | SI | SI |
| `drm_suballoc_helper` | SI | SI | SI |
| `drm_ttm_helper` | SI | SI | SI |
| `i2c_algo_bit` | SI | SI | SI |
| `video` | SI | SI | SI |

### `gpu/gpu-amd-igpu`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `amdgpu` | SI | SI | SI |
| `amdxdna` | -- | -- | -- |
| `drm_buddy` | SI | SI | SI |
| `drm_display_helper` | SI | SI | SI |
| `drm_exec` | SI | SI | SI |
| `drm_suballoc_helper` | SI | SI | SI |
| `drm_ttm_helper` | SI | SI | SI |
| `i2c_algo_bit` | SI | SI | SI |
| `video` | SI | SI | SI |

### `gpu/gpu-amd-radeon-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `drm_display_helper` | SI | SI | SI |
| `drm_suballoc_helper` | SI | SI | SI |
| `drm_ttm_helper` | SI | SI | SI |
| `i2c_algo_bit` | SI | SI | SI |
| `radeon` | SI | SI | SI |
| `video` | SI | SI | SI |

### `gpu/gpu-hybrid-optimus`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `amdgpu` | SI | SI | SI |
| `i915` | SI | SI | SI |
| `mxm_wmi` | SI | SI | SI |
| `nouveau` | SI | -- | SI |
| `nvidia_wmi_ec_backlight` | SI | SI | SI |
| `video` | SI | SI | SI |
| `xe` | SI | SI | SI |

### `gpu/gpu-intel-arc-dgpu`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `drm_buddy` | SI | SI | SI |
| `drm_display_helper` | SI | SI | SI |
| `drm_exec` | SI | SI | SI |
| `drm_gpuvm` | SI | SI | SI |
| `drm_ttm_helper` | SI | SI | SI |
| `i915` | SI | SI | SI |
| `mei` | SI | SI | SI |
| `mei_gsc` | SI | SI | SI |
| `mei_gsc_proxy` | SI | SI | SI |
| `mei_hdcp` | SI | SI | SI |
| `mei_me` | SI | SI | SI |
| `mei_pxp` | SI | SI | SI |
| `pmt_class` | SI | SI | SI |
| `pmt_crashlog` | SI | SI | SI |
| `pmt_telemetry` | SI | SI | SI |
| `xe` | SI | SI | SI |

### `gpu/gpu-intel-gma500`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `drm_kms_helper` | SI (=y) | SI (=y) | SI (=y) |
| `gma500_gfx` | SI | -- | -- |
| `i2c_algo_bit` | SI | SI | SI |
| `video` | SI | SI | SI |

### `gpu/gpu-intel-i915-gen9plus`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `drm_buddy` | SI | SI | SI |
| `drm_display_helper` | SI | SI | SI |
| `i2c_algo_bit` | SI | SI | SI |
| `i915` | SI | SI | SI |
| `mei` | SI | SI | SI |
| `mei_hdcp` | SI | SI | SI |
| `mei_me` | SI | SI | SI |
| `mei_pxp` | SI | SI | SI |
| `video` | SI | SI | SI |

### `gpu/gpu-intel-i915-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `drm_buddy` | SI | SI | SI |
| `drm_display_helper` | SI | SI | SI |
| `i2c_algo_bit` | SI | SI | SI |
| `i915` | SI | SI | SI |
| `intel_gtt` | SI | SI | SI |
| `video` | SI | SI | SI |

### `gpu/gpu-intel-xe`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `drm_buddy` | SI | SI | SI |
| `drm_display_helper` | SI | SI | SI |
| `drm_exec` | SI | SI | SI |
| `drm_gpusvm` | -- | -- | -- |
| `drm_gpuvm` | SI | SI | SI |
| `drm_suballoc_helper` | SI | SI | SI |
| `drm_ttm_helper` | SI | SI | SI |
| `intel_vpu` | SI | SI | SI |
| `mei` | SI | SI | SI |
| `mei_gsc` | SI | SI | SI |
| `mei_gsc_proxy` | SI | SI | SI |
| `mei_hdcp` | SI | SI | SI |
| `mei_me` | SI | SI | SI |
| `mei_pxp` | SI | SI | SI |
| `video` | SI | SI | SI |
| `xe` | SI | SI | SI |

### `gpu/gpu-nvidia-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `drm_display_helper` | SI | SI | SI |
| `drm_exec` | SI | SI | SI |
| `drm_gpuvm` | SI | SI | SI |
| `drm_ttm_helper` | SI | SI | SI |
| `i2c_algo_bit` | SI | SI | SI |
| `mxm_wmi` | SI | SI | SI |
| `nouveau` | SI | -- | SI |
| `video` | SI | SI | SI |
| `wmi` | SI | SI | SI |

### `gpu/gpu-nvidia-maxwell-pascal`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `drm_display_helper` | SI | SI | SI |
| `drm_exec` | SI | SI | SI |
| `drm_gpuvm` | SI | SI | SI |
| `drm_ttm_helper` | SI | SI | SI |
| `i2c_algo_bit` | SI | SI | SI |
| `mxm_wmi` | SI | SI | SI |
| `nouveau` | SI | -- | SI |
| `video` | SI | SI | SI |
| `wmi` | SI | SI | SI |

### `gpu/gpu-nvidia-turing-ada`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `drm_display_helper` | SI | SI | SI |
| `drm_exec` | SI | SI | SI |
| `drm_gpuvm` | SI | SI | SI |
| `drm_ttm_helper` | SI | SI | SI |
| `i2c_algo_bit` | SI | SI | SI |
| `i2c_nvidia_gpu` | SI | SI | SI |
| `mxm_wmi` | SI | SI | SI |
| `nouveau` | SI | -- | SI |
| `typec_nvidia` | SI | SI | SI |
| `video` | SI | SI | SI |
| `wmi` | SI | SI | SI |

### `gpu/gpu-usb-displaylink`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `gud` | SI | SI | SI |
| `udl` | SI | SI | SI |

### `gpu/gpu-virtual-guest`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `bochs` | SI | SI | SI |
| `hyperv_drm` | -- | -- | -- |
| `qxl` | SI | SI | SI |
| `vboxvideo` | SI | SI | SI |
| `virtio_gpu` | SI | SI | SI |
| `virtio_pci` | SI | SI | SI |
| `vmwgfx` | SI | SI | SI |

### `input/input-gaming-peripherals`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `ff_memless` | SI (=y) | SI (=y) | SI (=y) |
| `hid_asus` | SI | SI | SI |
| `hid_corsair` | SI | SI | SI |
| `hid_glorious` | SI | SI | SI |
| `hid_logitech` | SI (=y) | SI (=y) | SI (=y) |
| `hid_logitech_dj` | SI (=y) | SI (=y) | SI (=y) |
| `hid_logitech_hidpp` | SI (=y) | SI (=y) | SI (=y) |
| `hid_microsoft` | SI (=y) | SI (=y) | SI (=y) |
| `hid_nintendo` | SI (=y) | SI (=y) | SI (=y) |
| `hid_nvidia_shield` | SI | SI | SI |
| `hid_playstation` | SI (=y) | SI (=y) | SI (=y) |
| `hid_razer` | SI | SI | SI |
| `hid_redragon` | SI | SI | SI |
| `hid_roccat` | SI (=y) | SI (=y) | SI (=y) |
| `hid_sony` | SI (=y) | SI (=y) | SI (=y) |
| `hid_steam` | SI (=y) | SI (=y) | SI (=y) |
| `hid_steelseries` | SI | SI | SI |
| `hid_thrustmaster` | SI | SI | SI |
| `joydev` | SI | SI | SI |
| `uinput` | SI (=y) | SI (=y) | SI (=y) |
| `xpad` | SI (=y) | SI (=y) | SI (=y) |

### `input/input-intel-thc`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `hid_multitouch` | SI (=y) | SI (=y) | SI (=y) |
| `intel_quicki2c` | SI | SI | SI |
| `intel_quickspi` | SI | SI | SI |
| `intel_thc` | SI | SI | SI |

### `input/input-ps2-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `gspca_main` | SI | SI (=y) | SI (=y) |
| `hid_alps` | SI | SI | SI |
| `psmouse` | SI (=y) | SI (=y) | SI (=y) |
| `serio_raw` | -- | -- | -- |
| `sermouse` | SI | SI | SI |
| `sparse_keymap` | SI | SI | SI |
| `uvcvideo` | SI (=y) | SI (=y) | SI (=y) |

### `input/input-touchpad-i2c-rmi`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `appletouch` | SI | SI | SI |
| `bcm5974` | SI | SI | SI |
| `cyapa` | -- | -- | -- |
| `elan_i2c` | SI | SI | SI |
| `hid_magicmouse` | SI (=y) | SI (=y) | SI (=y) |
| `hid_multitouch` | SI (=y) | SI (=y) | SI (=y) |
| `hid_rmi` | SI | SI | SI |
| `i2c_amd_mp2_pci` | SI | SI | SI |
| `i2c_amd_mp2_plat` | SI | SI | SI |
| `i2c_designware_core` | SI (=y) | SI (=y) | SI (=y) |
| `i2c_designware_pci` | SI | SI | SI |
| `i2c_designware_platform` | SI (=y) | SI (=y) | SI (=y) |
| `i2c_hid` | SI (=y) | SI (=y) | SI (=y) |
| `i2c_hid_acpi` | SI (=y) | SI (=y) | SI (=y) |
| `i2c_i801` | SI | SI | SI |
| `i2c_piix4` | SI | SI | SI |
| `i2c_smbus` | SI | SI | SI |
| `rmi_core` | SI | SI | SI |
| `rmi_i2c` | SI | SI | SI |
| `rmi_smbus` | SI | SI | SI |
| `synaptics_i2c` | SI | SI | SI |

### `input/input-touchscreen-2in1`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `amd_sfh` | SI | SI | SI |
| `atmel_mxt_ts` | SI | SI | SI |
| `chipone_icn8505` | SI | SI | SI |
| `edt_ft5x06` | SI | SI | SI |
| `elants_i2c` | SI | SI | SI |
| `goodix_berlin_core` | SI | SI | SI |
| `goodix_berlin_i2c` | SI | SI | SI |
| `goodix_berlin_spi` | SI | SI | SI |
| `goodix_ts` | SI | SI | SI |
| `hid_goodix_spi` | SI | SI | SI |
| `hid_multitouch` | SI (=y) | SI (=y) | SI (=y) |
| `hid_sensor_accel_3d` | SI | SI | SI |
| `hid_sensor_als` | SI | SI | SI |
| `hid_sensor_custom` | SI | SI | SI |
| `hid_sensor_gyro_3d` | SI | SI | SI |
| `hid_sensor_hub` | SI | SI | SI |
| `hid_sensor_iio_common` | SI | SI | SI |
| `hid_sensor_incl_3d` | SI | SI | SI |
| `hid_sensor_magn_3d` | SI | SI | SI |
| `hid_sensor_prox` | SI | SI | SI |
| `hid_sensor_rotation` | SI | SI | SI |
| `hid_sensor_trigger` | SI | SI | SI |
| `ilitek_ts_i2c` | SI | SI | SI |
| `intel_hid` | SI | SI | SI |
| `intel_ish_ipc` | SI | SI | SI |
| `intel_ishtp` | SI | SI | SI |
| `intel_ishtp_hid` | SI | SI | SI |
| `intel_vbtn` | SI | SI | SI |
| `silead` | SI | SI | SI |
| `soc_button_array` | SI | SI | SI |
| `usbtouchscreen` | SI | SI | SI |
| `wacom` | SI (=y) | SI (=y) | SI (=y) |
| `wacom_i2c` | SI | SI | SI |
| `wacom_w8001` | SI | SI | SI |

### `net/net-intel`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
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
| `3c59x` | SI | -- | -- |
| `amd8111e` | SI | SI | SI |
| `cicada` | SI | SI | SI |
| `davicom` | SI | SI | SI |
| `de2104x` | -- | -- | -- |
| `dl2k` | SI | -- | -- |
| `dmfe` | -- | -- | -- |
| `et131x` | SI | -- | -- |
| `fealnx` | SI | -- | -- |
| `forcedeth` | SI | -- | SI |
| `hv_netvsc` | -- | -- | -- |
| `jme` | SI | -- | -- |
| `lxt` | SI | SI | SI |
| `mii` | SI | SI | SI |
| `national` | SI | SI | SI |
| `natsemi` | SI | -- | -- |
| `ne2k_pci` | SI | -- | -- |
| `pcnet32` | SI | SI | SI |
| `r6040` | SI | -- | -- |
| `sis190` | SI | -- | -- |
| `sis900` | SI | -- | -- |
| `ste10Xp` | SI | SI | SI |
| `sundance` | SI | -- | -- |
| `tulip` | -- | -- | -- |
| `typhoon` | SI | -- | -- |
| `uli526x` | -- | -- | -- |
| `via_rhine` | SI | -- | -- |
| `via_velocity` | SI | -- | -- |
| `virtio_net` | SI | SI | SI |
| `vitesse` | SI | SI | SI |
| `vmxnet3` | -- | -- | -- |
| `winbond_840` | -- | -- | -- |

### `net/net-qualcomm-marvell-broadcom`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `alx` | SI | SI | SI |
| `aquantia` | SI | SI | SI |
| `at803x` | SI | SI | SI |
| `atl1` | SI | SI | SI |
| `atl1c` | SI | SI | SI |
| `atl1e` | SI | SI | SI |
| `atl2` | SI | SI | SI |
| `atlantic` | SI | SI | SI |
| `b44` | SI | SI | SI |
| `bnx2` | SI | SI | SI |
| `bnxt_en` | SI | SI | SI |
| `broadcom` | SI | SI | SI |
| `icplus` | SI | SI | SI |
| `marvell` | SI | SI | SI |
| `marvell10g` | SI | SI | SI |
| `micrel` | SI | SI | SI |
| `mlx4_core` | SI | -- | SI |
| `mlx4_en` | SI | -- | SI |
| `mlx5_core` | SI | -- | SI |
| `skge` | SI | SI | SI |
| `sky2` | SI | SI | SI |
| `smsc` | SI | SI | SI |
| `tg3` | SI | SI | SI |

### `net/net-realtek`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `8139cp` | SI | SI | SI |
| `8139too` | SI | SI | SI |
| `mii` | SI | SI | SI |
| `motorcomm` | SI | SI | SI |
| `r8169` | SI | SI | SI |
| `realtek` | SI | SI | SI |

### `net/net-usb-tethering`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `aqc111` | SI | SI | SI |
| `asix` | SI | SI | SI |
| `ax88179_178a` | SI | SI | SI |
| `cdc_eem` | SI | SI | SI |
| `cdc_ether` | SI | SI | SI |
| `cdc_mbim` | SI | SI | SI |
| `cdc_ncm` | SI | SI | SI |
| `dm9601` | SI | SI | SI |
| `ipheth` | SI | SI | SI |
| `lan78xx` | SI | SI | SI |
| `mii` | SI | SI | SI |
| `pegasus` | SI | SI | SI |
| `r8152` | SI | SI | SI |
| `r8153_ecm` | SI | SI | SI |
| `rndis_host` | SI | SI | SI |
| `rtl8150` | SI | SI | SI |
| `smsc75xx` | SI | SI | SI |
| `smsc95xx` | SI | SI | SI |
| `usbnet` | SI | SI | SI |

### `platform/platform-acer-msi`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `acer_wireless` | SI | SI | SI |
| `acer_wmi` | SI | SI | SI |
| `acerhdf` | SI | SI | SI |
| `intel_hid` | SI | SI | SI |
| `intel_vbtn` | SI | SI | SI |
| `msi_ec` | SI | SI | SI |
| `msi_laptop` | SI | SI | SI |
| `msi_wmi` | SI | SI | SI |
| `msi_wmi_platform` | SI | SI | SI |
| `sparse_keymap` | SI | SI | SI |
| `thunderbolt` | SI | SI | SI |
| `typec` | SI | SI | SI |
| `ucsi_acpi` | SI | SI | SI |
| `wmi` | SI | SI | SI |
| `wmi_bmof` | SI | SI | SI |

### `platform/platform-asus-rog`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `asus_laptop` | SI | SI | SI |
| `asus_nb_wmi` | SI | SI | SI |
| `asus_wireless` | SI | SI | SI |
| `asus_wmi` | SI | SI | SI |
| `eeepc_wmi` | SI | SI | SI |
| `firmware_attributes_class` | SI | SI | SI |
| `hid_asus` | SI | SI | SI |
| `intel_hid` | SI | SI | SI |
| `intel_vbtn` | SI | SI | SI |
| `sparse_keymap` | SI | SI | SI |
| `thunderbolt` | SI | SI | SI |
| `typec` | SI | SI | SI |
| `ucsi_acpi` | SI | SI | SI |
| `wmi` | SI | SI | SI |
| `wmi_bmof` | SI | SI | SI |

### `platform/platform-dell-alienware`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `alienware_wmi` | SI | SI | SI |
| `clk_tps68470` | SI | SI | SI |
| `dcdbas` | SI | SI | SI |
| `dell_laptop` | SI | SI | SI |
| `dell_rbtn` | SI | SI | SI |
| `dell_smbios` | SI | SI | SI |
| `dell_smo8800` | SI | SI | SI |
| `dell_wmi` | SI | SI | SI |
| `dell_wmi_ddv` | SI | SI | SI |
| `dell_wmi_descriptor` | SI | SI | SI |
| `dell_wmi_sysman` | SI | SI | SI |
| `dw9714` | SI | SI | SI |
| `gpio_tps68470` | SI | SI | SI |
| `intel_hid` | SI | SI | SI |
| `intel_ipu6` | SI | SI | SI |
| `intel_ipu6_isys` | SI | SI | SI |
| `intel_skl_int3472_discrete` | SI | SI | SI |
| `intel_skl_int3472_tps68470` | SI | SI | SI |
| `intel_vbtn` | SI | SI | SI |
| `ipu_bridge` | SI | SI | SI |
| `ov5675` | SI | SI | SI |
| `ov8856` | SI | SI | SI |
| `thunderbolt` | SI | SI | SI |
| `tps68470_regulator` | SI | SI | SI |
| `typec` | SI | SI | SI |
| `ucsi_acpi` | SI | SI | SI |
| `wmi` | SI | SI | SI |
| `wmi_bmof` | SI | SI | SI |

### `platform/platform-desktop-pc`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `aquacomputer_d5next` | SI | SI | SI |
| `asus_rog_ryujin` | SI | SI | SI |
| `asus_wmi` | SI | SI | SI |
| `corsair_cpro` | SI | SI | SI |
| `corsair_psu` | SI | SI | SI |
| `drivetemp` | SI | SI | SI |
| `f71882fg` | SI | SI | SI |
| `gigabyte_waterforce` | SI | SI | SI |
| `gigabyte_wmi` | SI | SI | SI |
| `it87` | SI | SI | SI |
| `jc42` | SI | SI | SI |
| `msi_wmi` | SI | SI | SI |
| `nct6683` | SI | SI | SI |
| `nct6775` | SI | SI | SI |
| `nct6775_core` | SI | SI | SI |
| `nzxt_kraken2` | SI | SI | SI |
| `nzxt_smart2` | SI | SI | SI |
| `thunderbolt` | SI | SI | SI |
| `typec` | SI | SI | SI |
| `ucsi_acpi` | SI | SI | SI |
| `uinput` | SI (=y) | SI (=y) | SI (=y) |
| `w83627ehf` | SI | SI | SI |
| `wmi` | SI | SI | SI |
| `wmi_bmof` | SI | SI | SI |

### `platform/platform-hp-omen`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `firmware_attributes_class` | SI | SI | SI |
| `hp_accel` | SI | SI | SI |
| `hp_bioscfg` | SI | SI | SI |
| `hp_wmi` | SI | SI | SI |
| `intel_hid` | SI | SI | SI |
| `intel_vbtn` | SI | SI | SI |
| `sparse_keymap` | SI | SI | SI |
| `thunderbolt` | SI | SI | SI |
| `typec` | SI | SI | SI |
| `ucsi_acpi` | SI | SI | SI |
| `wireless_hotkey` | SI | SI | SI |
| `wmi` | SI | SI | SI |
| `wmi_bmof` | SI | SI | SI |

### `platform/platform-lenovo-thinkpad`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `firmware_attributes_class` | SI | SI | SI |
| `ideapad_laptop` | SI | SI | SI |
| `intel_hid` | SI | SI | SI |
| `intel_vbtn` | SI | SI | SI |
| `lenovo_ymc` | SI | SI | SI |
| `snd_hda_scodec_tas2781_i2c` | SI | SI | SI |
| `sparse_keymap` | SI | SI | SI |
| `think_lmi` | SI | SI | SI |
| `thinkpad_acpi` | SI | SI | SI |
| `thunderbolt` | SI | SI | SI |
| `typec` | SI | SI | SI |
| `ucsi_acpi` | SI | SI | SI |
| `wmi` | SI | SI | SI |
| `wmi_bmof` | SI | SI | SI |

### `platform/platform-sony-vaio-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `compal_laptop` | SI | SI | SI |
| `fujitsu_laptop` | SI | SI | SI |
| `fujitsu_tablet` | SI | SI | SI |
| `lg_laptop` | SI | SI | SI |
| `panasonic_laptop` | SI | SI | SI |
| `samsung_galaxybook` | SI | SI | SI |
| `samsung_laptop` | SI | SI | SI |
| `sony_laptop` | SI | SI | SI |
| `sparse_keymap` | SI | SI | SI |
| `toshiba_acpi` | SI | SI | SI |
| `toshiba_bluetooth` | SI | SI | SI |
| `toshiba_haps` | SI | SI | SI |
| `toshiba_wmi` | SI | SI | SI |
| `wmi` | SI | SI | SI |
| `wmi_bmof` | SI | SI | SI |

### `platform/platform-surface-apple-handheld`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `apple_gmux` | SI | SI | SI |
| `applesmc` | SI | SI | SI |
| `appletbdrm` | -- | -- | -- |
| `bcm5974` | SI | SI | SI |
| `cros_ec` | SI | SI | SI |
| `cros_ec_lpcs` | SI | SI | SI |
| `cros_ec_ucsi` | SI | SI | SI |
| `gpd_pocket_fan` | SI | SI | SI |
| `hid_apple` | SI (=y) | SI (=y) | SI (=y) |
| `hid_appletb_bl` | SI | SI | SI |
| `hid_appletb_kbd` | SI | SI | SI |
| `hid_google_hammer` | SI | SI | SI |
| `hid_vivaldi` | SI | SI | SI |
| `huawei_wmi` | SI | SI | SI |
| `oxpec` | SI | SI | SI |
| `pinctrl_intel_platform` | SI | SI | SI |
| `redmi_wmi` | SI | SI | SI |
| `sparse_keymap` | SI | SI | SI |
| `surface_aggregator` | SI | SI | SI |
| `surface_aggregator_hub` | SI | SI | SI |
| `surface_aggregator_registry` | SI | SI | SI |
| `surface_battery` | SI | SI | SI |
| `surface_charger` | SI | SI | SI |
| `surface_fan` | SI | SI | SI |
| `surface_hid` | SI | SI | SI |
| `surface_hid_core` | SI | SI | SI |
| `surface_platform_profile` | SI | SI | SI |
| `system76_acpi` | SI | SI | SI |
| `wmi` | SI | SI | SI |
| `wmi_bmof` | SI | SI | SI |
| `x86_android_tablets` | -- | -- | -- |
| `xiaomi_wmi` | SI | SI | SI |

### `storage/storage-emmc-ufs-cardreader`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `cqhci` | SI | SI | SI |
| `jmb38x_ms` | SI | -- | -- |
| `memstick` | SI | -- | -- |
| `mmc_block` | SI (=y) | SI (=y) | SI (=y) |
| `mmc_core` | SI (=y) | SI (=y) | SI (=y) |
| `ms_block` | SI | -- | -- |
| `mspro_block` | SI | -- | -- |
| `r592` | SI | -- | -- |
| `rtsx_pci` | SI | SI | SI |
| `rtsx_pci_ms` | -- | -- | -- |
| `rtsx_pci_sdmmc` | SI | SI | SI |
| `rtsx_usb` | SI | SI | SI |
| `rtsx_usb_ms` | SI | -- | -- |
| `rtsx_usb_sdmmc` | SI | SI | SI |
| `sdhci` | SI | SI | SI |
| `sdhci_acpi` | SI | SI | SI |
| `sdhci_pci` | SI | SI | SI |
| `sdhci_pltfm` | SI | SI | SI |
| `sdhci_uhs2` | SI | SI | SI |
| `tifm_core` | SI | SI | SI |
| `tifm_ms` | SI | -- | -- |
| `tifm_sd` | SI | SI | SI |
| `ufshcd_core` | SI | SI | SI |
| `ufshcd_pci` | SI | SI | SI |
| `ufshcd_pltfrm` | SI | SI | SI |
| `ums_eneub6250` | SI | SI | SI |
| `ums_realtek` | SI | SI | SI |

### `storage/storage-filesystems`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `btrfs` | SI | SI | SI |
| `exfat` | SI | SI | SI |
| `f2fs` | SI | SI | SI |
| `fuse` | SI (=y) | SI (=y) | SI (=y) |
| `isofs` | SI (=y) | SI (=y) | SI (=y) |
| `ntfs3` | SI | SI | SI |
| `overlay` | SI (=y) | SI (=y) | SI (=y) |
| `squashfs` | SI (=y) | SI (=y) | SI (=y) |
| `udf` | SI | SI | SI |
| `virtiofs` | SI | SI | SI |
| `xfs` | SI | SI | SI |

### `storage/storage-legacy-ide-pata`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `ata_generic` | SI (=y) | SI (=y) | SI (=y) |
| `ata_piix` | SI (=y) | SI (=y) | SI (=y) |
| `cdrom` | SI (=y) | SI (=y) | SI (=y) |
| `firewire_core` | SI | -- | -- |
| `firewire_ohci` | SI | -- | -- |
| `firewire_sbp2` | SI | -- | -- |
| `pata_acpi` | SI | -- | -- |
| `pata_ali` | SI | -- | -- |
| `pata_amd` | SI | -- | -- |
| `pata_atiixp` | SI | -- | -- |
| `pata_cmd64x` | SI | -- | -- |
| `pata_hpt366` | SI | -- | -- |
| `pata_hpt37x` | SI | -- | -- |
| `pata_it8213` | SI | -- | -- |
| `pata_it821x` | SI | -- | -- |
| `pata_jmicron` | SI | -- | -- |
| `pata_marvell` | SI | -- | -- |
| `pata_oldpiix` | SI | -- | -- |
| `pata_pdc2027x` | SI | -- | -- |
| `pata_sch` | SI | -- | -- |
| `pata_serverworks` | SI | -- | -- |
| `pata_sil680` | SI | -- | -- |
| `pata_sis` | SI | -- | -- |
| `pata_toshiba` | -- | -- | -- |
| `pata_via` | SI | -- | -- |
| `pcmcia` | SI | -- | -- |
| `sata_mv` | SI | -- | -- |
| `sata_nv` | SI | -- | -- |
| `sata_promise` | SI | -- | -- |
| `sata_sil` | SI | -- | -- |
| `sata_sil24` | SI | -- | -- |
| `sata_sis` | SI | -- | -- |
| `sata_svw` | SI | -- | -- |
| `sata_uli` | SI | -- | -- |
| `sata_via` | SI | -- | -- |
| `sd_mod` | SI (=y) | SI (=y) | SI (=y) |
| `sr_mod` | SI (=y) | SI (=y) | SI (=y) |
| `yenta_socket` | SI | -- | -- |

### `storage/storage-nvme-vmd`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `nvme` | SI (=y) | SI (=y) | SI (=y) |
| `nvme_core` | SI (=y) | SI (=y) | SI (=y) |
| `vmd` | SI (=y) | SI (=y) | SI (=y) |

### `storage/storage-sata-ahci`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `aacraid` | -- | -- | SI |
| `ahci` | SI (=y) | SI (=y) | SI (=y) |
| `hpsa` | -- | -- | SI |
| `hv_storvsc` | -- | -- | -- |
| `libahci` | SI (=y) | SI (=y) | SI (=y) |
| `md_mod` | -- | -- | SI |
| `megaraid_sas` | -- | -- | SI |
| `mpt3sas` | -- | -- | SI |
| `raid0` | -- | -- | SI |
| `raid1` | -- | -- | SI |
| `raid10` | -- | -- | SI |
| `raid456` | -- | -- | SI |
| `sd_mod` | SI (=y) | SI (=y) | SI (=y) |
| `sr_mod` | SI (=y) | SI (=y) | SI (=y) |
| `virtio_blk` | SI | SI | SI |
| `virtio_scsi` | SI | SI | SI |
| `vmw_pvscsi` | -- | -- | -- |

### `wifi/wifi-atheros-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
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
| `b43` | SI | SI | SI |
| `b43legacy` | SI | SI | SI |
| `bcma` | SI | SI | SI |
| `brcmfmac` | SI | SI | SI |
| `brcmsmac` | SI | SI | SI |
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
| `cfg80211` | SI | SI | SI |
| `iwlmvm` | SI | SI | SI |
| `iwlwifi` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |

### `wifi/wifi-intel-ax-be`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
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
| `at76c50x_usb` | SI | SI | SI |
| `cfg80211` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `libertas` | SI | SI | SI |
| `libertas_tf_usb` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |
| `mwifiex` | SI | SI | SI |
| `mwifiex_pcie` | SI | SI | SI |
| `mwifiex_sdio` | SI | SI | SI |
| `mwifiex_usb` | SI | SI | SI |
| `mwl8k` | SI | SI | SI |
| `p54common` | SI | SI | SI |
| `p54pci` | SI | SI | SI |
| `p54usb` | SI | SI | SI |
| `rsi_91x` | SI | SI | SI |
| `rsi_sdio` | SI | SI | SI |
| `rsi_usb` | SI | SI | SI |
| `zd1211rw` | SI | SI | SI |

### `wifi/wifi-mediatek-mt792x`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `cfg80211` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |
| `mt76` | SI | SI | SI |
| `mt76_connac_lib` | SI | SI | SI |
| `mt7921_common` | SI | SI | SI |
| `mt7921e` | SI | SI | SI |
| `mt7921s` | SI | SI | SI |
| `mt7921u` | SI | SI | SI |
| `mt7925_common` | SI | SI | SI |
| `mt7925e` | SI | SI | SI |
| `mt7925u` | SI | SI | SI |
| `mt792x_lib` | SI | SI | SI |
| `mt792x_usb` | SI | SI | SI |

### `wifi/wifi-mediatek-ralink-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `cfg80211` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |
| `mt76` | SI | SI | SI |
| `mt7601u` | SI | SI | SI |
| `mt7615_common` | SI | SI | SI |
| `mt7615e` | SI | SI | SI |
| `mt7663u` | SI | SI | SI |
| `mt76x02_lib` | SI | SI | SI |
| `mt76x02_usb` | SI | SI | SI |
| `mt76x0_common` | SI | SI | SI |
| `mt76x0e` | SI | SI | SI |
| `mt76x0u` | SI | SI | SI |
| `mt76x2_common` | SI | SI | SI |
| `mt76x2e` | SI | SI | SI |
| `mt76x2u` | SI | SI | SI |
| `rt2400pci` | SI | SI | SI |
| `rt2500pci` | SI | SI | SI |
| `rt2500usb` | SI | SI | SI |
| `rt2800lib` | SI | SI | SI |
| `rt2800mmio` | SI | SI | SI |
| `rt2800pci` | SI | SI | SI |
| `rt2800usb` | SI | SI | SI |
| `rt2x00lib` | SI | SI | SI |
| `rt2x00mmio` | SI | SI | SI |
| `rt2x00pci` | SI | SI | SI |
| `rt2x00usb` | SI | SI | SI |
| `rt61pci` | SI | SI | SI |
| `rt73usb` | SI | SI | SI |

### `wifi/wifi-qualcomm-ath10k`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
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
| `ath11k` | SI | SI | SI |
| `ath11k_pci` | SI | SI | SI |
| `cfg80211` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `mhi` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |
| `qmi_helpers` | SI | SI | SI |
| `qrtr` | SI | SI | SI |
| `qrtr_mhi` | SI | SI | SI |

### `wifi/wifi-qualcomm-ath12k`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `ath12k` | SI | SI | SI |
| `cfg80211` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `mhi` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |
| `qmi_helpers` | SI | SI | SI |
| `qrtr` | SI | SI | SI |
| `qrtr_mhi` | SI | SI | SI |

### `wifi/wifi-realtek-legacy`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `cfg80211` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |
| `r8712u` | -- | -- | -- |
| `rtl8187` | SI | SI | SI |
| `rtl8188ee` | SI | SI | SI |
| `rtl818x_pci` | SI | SI | SI |
| `rtl8192c_common` | SI | SI | SI |
| `rtl8192ce` | SI | SI | SI |
| `rtl8192cu` | SI | SI | SI |
| `rtl8192de` | SI | SI | SI |
| `rtl8192ee` | SI | SI | SI |
| `rtl8192se` | SI | SI | SI |
| `rtl8723_common` | SI | SI | SI |
| `rtl8723ae` | SI | SI | SI |
| `rtl8723be` | SI | SI | SI |
| `rtl8821ae` | SI | SI | SI |
| `rtl8xxxu` | SI | SI | SI |
| `rtl_pci` | SI | SI | SI |
| `rtl_usb` | SI | SI | SI |
| `rtlwifi` | SI | SI | SI |

### `wifi/wifi-realtek-rtw88`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `cfg80211` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |
| `rtw88_8723d` | SI | SI | SI |
| `rtw88_8723de` | SI | SI | SI |
| `rtw88_8723du` | SI | SI | SI |
| `rtw88_8812a` | SI | SI | SI |
| `rtw88_8812au` | SI | SI | SI |
| `rtw88_8814a` | SI | SI | SI |
| `rtw88_8814ae` | SI | SI | SI |
| `rtw88_8814au` | SI | SI | SI |
| `rtw88_8821c` | SI | SI | SI |
| `rtw88_8821ce` | SI | SI | SI |
| `rtw88_8821cu` | SI | SI | SI |
| `rtw88_8822b` | SI | SI | SI |
| `rtw88_8822be` | SI | SI | SI |
| `rtw88_8822bu` | SI | SI | SI |
| `rtw88_8822c` | SI | SI | SI |
| `rtw88_8822ce` | SI | SI | SI |
| `rtw88_8822cu` | SI | SI | SI |
| `rtw88_core` | SI | SI | SI |
| `rtw88_pci` | SI | SI | SI |
| `rtw88_sdio` | SI | SI | SI |
| `rtw88_usb` | SI | SI | SI |

### `wifi/wifi-realtek-rtw89`

| Modulo | free | igpu | dgpu |
|---|---|---|---|
| `cfg80211` | SI | SI | SI |
| `libarc4` | SI | SI | SI |
| `mac80211` | SI | SI | SI |
| `michael_mic` | SI | SI | SI |
| `rtw89_8851b` | SI | SI | SI |
| `rtw89_8851be` | SI | SI | SI |
| `rtw89_8852a` | SI | SI | SI |
| `rtw89_8852ae` | SI | SI | SI |
| `rtw89_8852b` | SI | SI | SI |
| `rtw89_8852b_common` | SI | SI | SI |
| `rtw89_8852be` | SI | SI | SI |
| `rtw89_8852bt` | SI | SI | SI |
| `rtw89_8852bte` | SI | SI | SI |
| `rtw89_8852c` | SI | SI | SI |
| `rtw89_8852ce` | SI | SI | SI |
| `rtw89_8922a` | SI | SI | SI |
| `rtw89_8922ae` | SI | SI | SI |
| `rtw89_core` | SI | SI | SI |
| `rtw89_pci` | SI | SI | SI |
| `rtw89_usb` | SI | SI | SI |

## Inventario por subsistema

| Subsistema | Modulos (compartidos entre las 3 ediciones) |
|---|---|
| `accel` | `intel_vpu` |
| `acpi` | `fan`, `platform_profile`, `video` |
| `android` | `binder_alloc_kunit` |
| `ata` | `acard_ahci`, `ahci_ceva`, `ahci_dwc`, `ahci_platform`, `libahci_platform`, `pata_acpi`, `pata_ali`, `pata_amd`, `pata_artop`, `pata_atiixp`, `pata_cmd640`, `pata_cmd64x`, `pata_cypress`, `pata_efar`, `pata_hpt366`, `pata_hpt37x`, `pata_hpt3x2n`, `pata_hpt3x3`, `pata_it8213`, `pata_it821x`, `pata_jmicron`, `pata_marvell`, `pata_mpiix`, `pata_netcell`, `pata_ninja32`, `pata_ns87410`, `pata_ns87415`, `pata_of_platform`, `pata_oldpiix`, `pata_opti`, `pata_optidma`, `pata_pcmcia`, `pata_pdc2027x`, `pata_pdc202xx_old`, `pata_piccolo`, `pata_platform`, `pata_radisys`, `pata_rdc`, `pata_rz1000`, `pata_sch`, ... (+21) |
| `base` | `regmap_i3c`, `regmap_kunit`, `regmap_ram`, `regmap_raw_ram`, `regmap_sdw`, `regmap_sdw_mbq` |
| `bcma` | `bcma` |
| `block` | `virtio_blk`, `zram` |
| `bluetooth` | `ath3k`, `bcm203x`, `bfusb`, `bluecard_cs`, `bpa10x`, `bt3c_cs`, `btbcm`, `btintel`, `btintel_pcie`, `btmrvl`, `btmrvl_sdio`, `btmtk`, `btmtksdio`, `btmtkuart`, `btnxpuart`, `btqca`, `btrsi`, `btrtl`, `btsdio`, `btusb`, `dtl1_cs`, `hci_bcm4377`, `hci_nokia`, `hci_uart`, `virtio_bt` |
| `bus` | `mhi`, `mhi_pci_generic` |
| `char` | `intel_gtt`, `nvram`, `virtio_console` |
| `clk` | `clk_kunit_helpers`, `clk_tps68470` |
| `connector` | `cn` |
| `firewire` | `firewire_core`, `firewire_net`, `firewire_ohci`, `firewire_sbp2`, `nosy` |
| `firmware` | `cs_dsp` |
| `gnss` | `gnss` |
| `gpio` | `gpio_amd_fch`, `gpio_tps68470` |
| `gpu` | `amdgpu`, `amdxcp`, `ast`, `aux_bridge`, `bochs`, `ch7006`, `cirrus_qemu`, `drm_buddy`, `drm_display_helper`, `drm_exec`, `drm_gpusvm_helper`, `drm_gpuvm`, `drm_panel_backlight_quirks`, `drm_suballoc_helper`, `drm_ttm_helper`, `drm_vram_helper`, `gma500_gfx`, `gpu_sched`, `gud`, `i915`, `mgag200`, `nouveau`, `qxl`, `radeon`, `sil164`, `udl`, `vboxvideo`, `virtio_gpu`, `vmwgfx`, `xe` |
| `hid` | `amd_sfh`, `hid_a4tech`, `hid_accutouch`, `hid_alps`, `hid_appleir`, `hid_appletb_bl`, `hid_appletb_kbd`, `hid_asus`, `hid_aureal`, `hid_axff`, `hid_belkin`, `hid_betopff`, `hid_bigbenff`, `hid_cherry`, `hid_chicony`, `hid_cmedia`, `hid_corsair`, `hid_corsair_void`, `hid_cougar`, `hid_cp2112`, `hid_creative_sb0540`, `hid_cypress`, `hid_dr`, `hid_elan`, `hid_elo`, `hid_emsff`, `hid_evision`, `hid_ezkey`, `hid_ft260`, `hid_gaff`, `hid_gembird`, `hid_gfrm`, `hid_glorious`, `hid_goodix_spi`, `hid_google_hammer`, `hid_google_stadiaff`, `hid_gt683r`, `hid_gyration`, `hid_holtek_kbd`, `hid_holtek_mouse`, ... (+74) |
| `hwmon` | `abituguru`, `abituguru3`, `acbel_fsg032`, `acpi_power_meter`, `ad7314`, `ad7414`, `ad7418`, `adc128d818`, `adcxx`, `adm1025`, `adm1026`, `adm1029`, `adm1031`, `adm1177`, `adm1266`, `adm1275`, `adm9240`, `adp1050`, `ads7828`, `ads7871`, `adt7310`, `adt7410`, `adt7411`, `adt7462`, `adt7470`, `adt7475`, `adt7x10`, `aht10`, `amc6821`, `applesmc`, `aquacomputer_d5next`, `as370_hwmon`, `asb100`, `asc7621`, `asus_atk0110`, `asus_ec_sensors`, `asus_rog_ryujin`, `asus_wmi_sensors`, `atxp1`, `axi_fan_control`, ... (+218) |
| `i2c` | `i2c_algo_bit`, `i2c_algo_pca`, `i2c_ali1535`, `i2c_ali1563`, `i2c_ali15x3`, `i2c_amd756`, `i2c_amd8111`, `i2c_amd_asf_plat`, `i2c_amd_mp2_pci`, `i2c_amd_mp2_plat`, `i2c_cbus_gpio`, `i2c_ccgx_ucsi`, `i2c_cp2615`, `i2c_cros_ec_tunnel`, `i2c_designware_pci`, `i2c_diolan_u2c`, `i2c_emev2`, `i2c_gpio`, `i2c_i801`, `i2c_isch`, `i2c_ismt`, `i2c_mchp_pci1xxxx`, `i2c_mlxcpld`, `i2c_mux`, `i2c_nforce2`, `i2c_nvidia_gpu`, `i2c_ocores`, `i2c_pca_platform`, `i2c_piix4`, `i2c_rk3x`, `i2c_robotfuzz_osif`, `i2c_scmi`, `i2c_simtec`, `i2c_sis5595`, `i2c_sis630`, `i2c_sis96x`, `i2c_smbus`, `i2c_taos_evm`, `i2c_tiny_usb`, `i2c_via`, ... (+5) |
| `iio` | `acpi_als`, `adis16080`, `adis16130`, `adis16136`, `adis16201`, `adis16209`, `adis16260`, `adis16400`, `adis16460`, `adis16475`, `adis16480`, `adis16550`, `adis_lib`, `adjd_s311`, `adux1020`, `adxl313_core`, `adxl313_i2c`, `adxl313_spi`, `adxl355_core`, `adxl355_i2c`, `adxl355_spi`, `adxl367`, `adxl367_i2c`, `adxl367_spi`, `adxl372`, `adxl372_i2c`, `adxl372_spi`, `adxl380`, `adxl380_i2c`, `adxl380_spi`, `adxrs290`, `adxrs450`, `af8133j`, `ak8974`, `ak8975`, `al3000a`, `al3010`, `al3320a`, `als31300`, `apds9160`, ... (+195) |
| `input` | `a3d`, `acecad`, `ad714x`, `ad714x_i2c`, `ad714x_spi`, `ad7877`, `ad7879`, `ad7879_i2c`, `ad7879_spi`, `adafruit_seesaw`, `adc_joystick`, `adi`, `ads7846`, `adxl34x`, `adxl34x_i2c`, `adxl34x_spi`, `aiptek`, `analog`, `apanel`, `appletouch`, `ar1021_i2c`, `as5011`, `ati_remote2`, `atlas_btns`, `atmel_captouch`, `atmel_mxt_ts`, `auo_pixcir_ts`, `aw86927`, `bcm5974`, `bma150`, `bu21013_ts`, `bu21029_ts`, `chipone_icn8318`, `chipone_icn8505`, `cm109`, `cma3000_d0x`, `cma3000_d0x_i2c`, `cobra`, `colibri_vf50_ts`, `cy8ctma140`, ... (+135) |
| `leds` | `leds_cros_ec`, `leds_gpio`, `simatic_ipc_leds`, `simatic_ipc_leds_gpio_apollolake`, `simatic_ipc_leds_gpio_core`, `simatic_ipc_leds_gpio_elkhartlake` |
| `md` | `bcache`, `dm_bio_prison`, `dm_cache`, `dm_cache_smq`, `dm_clone`, `dm_crypt`, `dm_delay`, `dm_dust`, `dm_ebs`, `dm_era`, `dm_flakey`, `dm_historical_service_time`, `dm_integrity`, `dm_io_affinity`, `dm_log`, `dm_log_userspace`, `dm_log_writes`, `dm_mirror`, `dm_multipath`, `dm_persistent_data`, `dm_queue_length`, `dm_raid`, `dm_region_hash`, `dm_round_robin`, `dm_service_time`, `dm_snapshot`, `dm_switch`, `dm_thin_pool`, `dm_unstripe`, `dm_vdo`, `dm_writecache`, `dm_zero`, `dm_zoned`, `linear`, `md_mod`, `raid0`, `raid1`, `raid10`, `raid456` |
| `media` | `dw9714`, `gspca_benq`, `gspca_conex`, `gspca_cpia1`, `gspca_dtcs033`, `gspca_etoms`, `gspca_finepix`, `gspca_gl860`, `gspca_jeilinj`, `gspca_jl2005bcd`, `gspca_kinect`, `gspca_konica`, `gspca_m5602`, `gspca_main`, `gspca_mars`, `gspca_mr97310a`, `gspca_nw80x`, `gspca_ov519`, `gspca_ov534`, `gspca_ov534_9`, `gspca_pac207`, `gspca_pac7302`, `gspca_pac7311`, `gspca_se401`, `gspca_sn9c2028`, `gspca_sn9c20x`, `gspca_sonixb`, `gspca_sonixj`, `gspca_spca1528`, `gspca_spca500`, `gspca_spca501`, `gspca_spca505`, `gspca_spca506`, `gspca_spca508`, `gspca_spca561`, `gspca_sq905`, `gspca_sq905c`, `gspca_sq930x`, `gspca_stk014`, `gspca_stk1135`, ... (+21) |
| `memstick` | `jmb38x_ms`, `memstick`, `ms_block`, `mspro_block`, `r592`, `rtsx_usb_ms`, `tifm_ms` |
| `mfd` | `cros_ec_dev`, `cs42l43`, `cs42l43_sdw`, `lpc_sch`, `simple_mfd_i2c` |
| `misc` | `alcor_pci`, `cb710`, `lis3lv02d`, `mei`, `mei_gsc`, `mei_gsc_proxy`, `mei_hdcp`, `mei_lb`, `mei_me`, `mei_pxp`, `mei_txe`, `mei_vsc`, `mei_vsc_hw`, `open_dice`, `rtsx_pci`, `rtsx_usb`, `tifm_7xx1`, `tifm_core`, `vcpu_stall_detector` |
| `mmc` | `alcor`, `cb710_mmc`, `cqhci`, `mmc_hsq`, `mmc_spi`, `mtk_sd`, `of_mmc_spi`, `rtsx_pci_sdmmc`, `rtsx_usb_sdmmc`, `sdhci`, `sdhci_acpi`, `sdhci_cadence`, `sdhci_f_sdh30`, `sdhci_milbeaut`, `sdhci_of_arasan`, `sdhci_of_at91`, `sdhci_of_dwcmshc`, `sdhci_pci`, `sdhci_pltfm`, `sdhci_uhs2`, `sdhci_xenon_driver`, `sdricoh_cs`, `tifm_sd`, `toshsd`, `usdhi6rol0`, `ushc`, `via_sdmmc`, `vub300`, `wbsd` |
| `net` | `3c574_cs`, `3c589_cs`, `3c59x`, `8139cp`, `8139too`, `8390`, `acenic`, `adin`, `adin1100`, `adm8211`, `air_en8811h`, `altera_tse`, `alx`, `amd`, `amd8111e`, `amd_xgbe`, `aqc111`, `aquantia`, `ar5523`, `as21xxx`, `asix`, `at76c50x_usb`, `at803x`, `ath`, `ath10k_core`, `ath10k_pci`, `ath10k_sdio`, `ath10k_usb`, `ath11k`, `ath11k_ahb`, `ath11k_pci`, `ath12k`, `ath5k`, `ath6kl_core`, `ath6kl_sdio`, `ath6kl_usb`, `ath9k`, `ath9k_common`, `ath9k_htc`, `ath9k_hw`, ... (+453) |
| `nucleo` | `6lowpan`, `8021q`, `9pnet`, `9pnet_fd`, `ac97_bus`, `acp_audio_dma`, `aesni_intel`, `async_memcpy`, `async_pq`, `async_raid6_recov`, `async_tx`, `async_xor`, `bluetooth`, `bnep`, `btrfs`, `can`, `can_bcm`, `can_gw`, `can_raw`, `cfg80211`, `cordic`, `crc32c_cryptoapi`, `crc7`, `crc8`, `crc_ccitt`, `crc_itu_t`, `cryptd`, `dev_addr_lists_test`, `exfat`, `ext4_inode_test`, `f2fs`, `failover`, `fat_test`, `ghash_clmulni_intel`, `hidp`, `ieee802154`, `ieee802154_6lowpan`, `ieee802154_socket`, `kunit`, `kunit_example_test`, ... (+357) |
| `of` | `of_kunit_helpers` |
| `pcmcia` | `i82092`, `pcmcia`, `pcmcia_core`, `pcmcia_rsrc`, `pd6729`, `yenta_socket` |
| `pinctrl` | `pinctrl_cs42l43`, `pinctrl_intel_platform` |
| `platform` | `acer_wireless`, `acer_wmi`, `acerhdf`, `adv_swbutton`, `alienware_wmi`, `amd_3d_vcache`, `amd_hsmp`, `amd_isp4`, `amd_pmc`, `amilo_rfkill`, `apple_gmux`, `asus_laptop`, `asus_nb_wmi`, `asus_tf103c_dock`, `asus_wireless`, `asus_wmi`, `barco_p50_gpio`, `chromeos_acpi`, `chromeos_laptop`, `chromeos_of_hw_prober`, `chromeos_privacy_screen`, `chromeos_pstore`, `chromeos_tbmc`, `classmate_laptop`, `compal_laptop`, `cros_ec`, `cros_ec_chardev`, `cros_ec_debugfs`, `cros_ec_i2c`, `cros_ec_ishtp`, `cros_ec_lightbar`, `cros_ec_lpcs`, `cros_ec_proto`, `cros_ec_rpmsg`, `cros_ec_sensorhub`, `cros_ec_spi`, `cros_ec_sysfs`, `cros_ec_typec`, `cros_ec_uart`, `cros_ec_vbc`, ... (+142) |
| `power` | `cros_charge_control`, `cros_peripheral_charger`, `pwrseq_core`, `surface_battery`, `surface_charger` |
| `powercap` | `intel_rapl_common`, `intel_rapl_msr`, `intel_rapl_tpmi` |
| `pps` | `pps_core` |
| `ptp` | `ptp` |
| `regulator` | `tps68470_regulator` |
| `rtc` | `rtc_wilco_ec`, `test_rtc_lib` |
| `scsi` | `aacraid`, `hpsa`, `megaraid_sas`, `mpt3sas`, `raid_class`, `scsi_transport_sas`, `virtio_scsi` |
| `soc` | `qmi_helpers` |
| `soundwire` | `soundwire_amd`, `soundwire_bus`, `soundwire_cadence`, `soundwire_generic_allocation`, `soundwire_intel`, `soundwire_qcom` |
| `spi` | `spi_cs42l43` |
| `ssb` | `ssb` |
| `thermal` | `acpi_thermal_rel`, `int3400_thermal`, `int3401_thermal`, `int3402_thermal`, `int3403_thermal`, `int3406_thermal`, `int340x_thermal_zone`, `intel_powerclamp`, `intel_soc_dts_iosf`, `intel_soc_dts_thermal`, `intel_tcc_cooling`, `platform_temperature_control`, `processor_thermal_device`, `processor_thermal_device_pci`, `processor_thermal_device_pci_legacy`, `processor_thermal_mbox`, `processor_thermal_power_floor`, `processor_thermal_rapl`, `processor_thermal_rfim`, `processor_thermal_soc_slider`, `processor_thermal_wt_hint`, `processor_thermal_wt_req`, `x86_pkg_temp_thermal` |
| `thunderbolt` | `thunderbolt` |
| `ufs` | `cdns_pltfrm`, `tc_dwc_g210`, `tc_dwc_g210_pci`, `tc_dwc_g210_pltfrm`, `ufshcd_core`, `ufshcd_dwc`, `ufshcd_pci`, `ufshcd_pltfrm` |
| `usb` | `aircable`, `anx7411`, `ark3116`, `belkin_sa`, `cdc_acm`, `cdc_wdm`, `ch341`, `cp210x`, `cros_ec_ucsi`, `cyberjack`, `cypress_m8`, `digi_acceleport`, `empeg`, `ezusb`, `f81232`, `f81534`, `fsa4480`, `ftdi_sio`, `fusb302`, `garmin_gps`, `gpio_sbu_mux`, `hd3ss3220`, `intel_pmc_mux`, `io_edgeport`, `io_ti`, `ipaq`, `ipw`, `ir_usb`, `it5205`, `iuu_phoenix`, `keyspan`, `keyspan_pda`, `kl5kusb105`, `kobil_sct`, `mct_u232`, `metro_usb`, `mos7720`, `mos7840`, `mxuport`, `navman`, ... (+61) |
| `virtio` | `virtio_balloon`, `virtio_dma_buf`, `virtio_input`, `virtio_pci`, `virtio_pci_legacy_dev`, `virtio_pci_modern_dev` |
| `watchdog` | `simatic_ipc_wdt` |

