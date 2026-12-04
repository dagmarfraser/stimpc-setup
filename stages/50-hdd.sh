# shellcheck shell=bash
# Optional 1 TB HDD as /data (unmirrored, nofail, mounted by LABEL). Never assumed present.
stage_hdd() {
  local dev part
  if dev=$(blkid -L stimdata 2>/dev/null); then
    log "existing filesystem LABEL=stimdata on $dev: reusing it, NOT formatting"
  else
    log "rotational disks (HDD candidates):"
    lsblk -dpo NAME,SIZE,ROTA,TRAN,MODEL | awk 'NR==1 || $3==1'
    dev=${HDD_DEVICE:-}
    if [[ -z $dev ]]; then read -r -p "HDD device to ERASE and use as /data (blank = no HDD, skip): " dev </dev/tty; fi
    if [[ -z $dev ]]; then warn "no HDD set up: /data absent on this machine (system does not depend on it)"; STAGE_NOTE="skipped: no HDD"; return; fi
    [[ -b $dev && $(lsblk -dno TYPE "$dev") == disk ]] || die "$dev is not a whole disk"
    lsblk -nro TYPE "$dev" | grep -q '^raid' && die "$dev is part of a RAID array: refusing"
    [[ -z $(lsblk -nro MOUNTPOINT "$dev" | tr -d '[:space:]') ]] || die "$dev has mounted partitions: refusing"
    [[ $(lsblk -dno ROTA "$dev") == 1 ]] || warn "$dev is not rotational (SSD?): check this is really the HDD"
    lsblk -o NAME,SIZE,ROTA,TRAN,MODEL,FSTYPE,LABEL "$dev"; sudo wipefs -n "$dev" || true
    confirm_exact "ALL DATA ON $dev WILL BE ERASED." "$dev" || die "not confirmed; nothing was formatted"
    sudo wipefs -a "$dev"
    sudo parted -s "$dev" mklabel gpt mkpart data ext4 0% 100%
    sudo partprobe "$dev"; sudo udevadm settle
    part=$(lsblk -nrpo NAME,TYPE "$dev" | awk '$2=="part"{print $1; exit}')
    [[ -n $part ]] || die "no partition appeared on $dev"
    sudo mkfs.ext4 -L stimdata "$part"
  fi
  grep -q '^LABEL=stimdata ' /etc/fstab ||
    echo 'LABEL=stimdata /data ext4 defaults,nofail,x-systemd.device-timeout=10s 0 2' | sudo tee -a /etc/fstab >/dev/null
  sudo mkdir -p /data; sudo systemctl daemon-reload; sudo mount -a
  check "/data mounted from the HDD" findmnt -n /data
  sudo chown "$USER": /data
  todo "Experiment code must check /data is mounted before saving, e.g. [s,~]=system('mountpoint -q /data'); assert(s==0,'STIM:noData','/data not mounted')"
}
