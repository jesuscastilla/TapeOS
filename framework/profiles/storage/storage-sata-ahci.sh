# Profile: storage-sata-ahci (SATA AHCI SSDs/HDDs, Software MD-RAID & Workstation SAS/RAID HBAs)
case "${1:-load}" in
  early|load)
    prof_load ahci libahci sd_mod sr_mod \
              megaraid_sas mpt3sas aacraid hpsa virtio_blk virtio_scsi hv_storvsc vmw_pvscsi \
              md_mod raid0 raid1 raid10 raid456 ;;
esac
