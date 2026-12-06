# Profile: net-qualcomm-marvell-broadcom (Atheros/Killer, Marvell Yukon, Broadcom NetXtreme/Tigon3, Aquantia 10GbE & Mellanox)
case "${1:-load}" in
  load)
    prof_load at803x marvell marvell10g broadcom aquantia micrel smsc icplus \
              atl1 atl2 atl1e atl1c alx \
              skge sky2 \
              b44 tg3 bnx2 bnxt_en \
              atlantic mlx4_core mlx4_en mlx5_core ;;
esac
