# shellcheck shell=bash
# RAID failure alerts and SMART tools.
stage_raidmail() {
  apt_install smartmontools
  todo "Before real data: pull-a-disk test (power off, unplug one SSD, boot degraded [U_], reconnect, sudo mdadm --manage /dev/md0 --add /dev/sdX2)"
  if [[ -z ${RAID_MAILADDR:-} ]]; then
    warn "RAID_MAILADDR empty: nobody is told when an SSD fails"
    todo "Add 'cat /proc/mdstat' (must show [UU]) to the pre-session checklist"
    STAGE_NOTE="no mail address"; return
  fi
  local c=/etc/mdadm/mdadm.conf
  if grep -qE '^#?\s*MAILADDR' "$c"; then sudo sed -i -E "s|^#?\s*MAILADDR.*|MAILADDR $RAID_MAILADDR|" "$c"
  else echo "MAILADDR $RAID_MAILADDR" | sudo tee -a "$c" >/dev/null; fi
  command -v sendmail >/dev/null || { warn "no mail transport (sendmail) installed: alerts cannot leave the PC. Ask IT for the campus SMTP relay"; STAGE_NOTE="no MTA"; return; }
  sudo mdadm --monitor --scan --test --oneshot
  todo "Confirm the mdadm test e-mail reached $RAID_MAILADDR"
}
