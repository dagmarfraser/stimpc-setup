# shellcheck shell=bash
# Preflight: right release, UEFI, root on a healthy md mirror, network. Re-checked every run.
stage_preflight() {
  check "booted in UEFI mode" test -d /sys/firmware/efi
  local md; md=$(root_md) || die "/ is not on an md RAID array ($(findmnt -no SOURCE /)); this script expects the RAID1 base install"
  pass "/ is on /dev/$md"
  md_healthy || die "/dev/$md is not [UU] (degraded?): $(grep -A1 "^$md " /proc/mdstat | tr -s ' ' | tr '\n' ' ')"
  pass "/dev/$md mirror [UU]"
  grep -A2 "^$md " /proc/mdstat | grep -qE 'resync|recovery' && warn "/dev/$md is still syncing; fine to continue, do not pull a disk yet"
  check "curl and wget present" command -v curl wget
  check "network reaches archive.ubuntu.com" curl -fsI --max-time 15 "http://archive.ubuntu.com/ubuntu/dists/$(. /etc/os-release; echo "$VERSION_CODENAME")/Release"   # the archive root returns 403
  command -v mokutil >/dev/null && log "INFO: $(mokutil --sb-state 2>&1 | head -1)"
  log "INFO: Ubuntu $REL.04, kernel $(uname -r), user $USER"
}
