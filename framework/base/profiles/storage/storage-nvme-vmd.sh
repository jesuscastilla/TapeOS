# Profile: storage-nvme-vmd (NVMe Gen3/Gen4/Gen5 SSDs & Intel VMD RAID domains on 11th-16th Gen laptops)
case "${1:-load}" in
  early|load)
    prof_load vmd nvme_core nvme ;;
esac
