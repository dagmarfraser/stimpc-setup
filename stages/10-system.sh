# shellcheck shell=bash
# System update, base tools, NetworkManager; 26.04: make rd.auto=1 (dracut md assembly) permanent.
stage_system() {
  sudo apt-get update
  sudo DEBIAN_FRONTEND=noninteractive apt-get full-upgrade -y
  apt_install network-manager mesa-utils x11-xserver-utils unzip apt-file pciutils usbutils
  sudo apt-file update
  if [[ $REL == 26 ]]; then
    local f=/etc/default/grub.d/50-md.cfg
    if ! grep -qs 'rd.auto=1' "$f"; then
      echo 'GRUB_CMDLINE_LINUX="$GRUB_CMDLINE_LINUX rd.auto=1"' | sudo tee "$f" >/dev/null
      sudo update-grub
    fi
    check "rd.auto=1 in grub.cfg" sudo grep -q 'rd.auto=1' /boot/grub/grub.cfg
    grep -qw 'rd.auto=1' /proc/cmdline && pass "rd.auto=1 active" || need_reboot
  fi
  [[ -f /var/run/reboot-required ]] && need_reboot
  return 0
}
