# Profile: cpu-amd-zen (AMD Ryzen Zen 1 / Zen 2 / Zen 3 / Zen 4 / Zen 5 & X3D)
case "${1:-load}" in
  early)
    prof_load crc32c_intel aesni_intel ghash_clmulni_intel sha256_ssse3 ;;
  load)
    prof_load k10temp ccp sp5100_tco amd_pmc amd_pmf amd_3d_vcache amd_hsmp ;;
esac
