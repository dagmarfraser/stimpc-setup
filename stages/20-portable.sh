# shellcheck shell=bash
# SSD pair portable between identical machines (24.04 guide 3c/3i, 26.04 guide 3c/3f).
stage_portable() {
  # 1. Array not tied to this hostname; identified by UUID only.
  local c=/etc/mdadm/mdadm.conf
  if ! grep -qx 'HOMEHOST <ignore>' "$c"; then
    sudo sed -i '/^HOMEHOST/d' "$c"; echo 'HOMEHOST <ignore>' | sudo tee -a "$c" >/dev/null
  fi
  grep -q '^ARRAY' "$c" || die "no ARRAY line in $c (add one: sudo mdadm --detail --scan | sudo tee -a $c)"
  grep '^ARRAY' "$c" | grep -qv 'UUID=' && die "an ARRAY line in $c has no UUID=: $(grep '^ARRAY' "$c")"
  grep '^ARRAY' "$c" | grep -q 'devices=' && die "an ARRAY line in $c pins devices=; remove that list"
  pass "mdadm.conf: HOMEHOST <ignore>, arrays by UUID"
  regen_initramfs

  # 2. Both ESPs bootable, plus the removable fallback path for boards with no NVRAM entry.
  dpkg -s grub-efi-amd64 >/dev/null 2>&1 || die "grub-efi-amd64 not installed; is this a UEFI install?"
  echo 'grub-efi-amd64 grub2/force_efi_extra_removable boolean true' | sudo debconf-set-selections
  # The installer's "Add As Another Boot Device" layout usually preselects both ESPs: then no dialog is needed.
  if (( $(sudo debconf-show grub-efi-amd64 | awk -F': ' '/[*] grub-efi\/install_devices:/{print $2}' | tr ',' '\n' | grep -c /dev/) >= 2 )); then
    log "debconf already lists two EFI partitions: reconfiguring GRUB without the dialog"
    sudo DEBIAN_FRONTEND=noninteractive dpkg-reconfigure grub-efi-amd64
  else
    log "In the next dialog tick BOTH EFI partitions (one per SSD)."
    interactive sudo dpkg-reconfigure grub-efi-amd64
  fi
  verify_esps

  # 3. Networking by NetworkManager, not by this PC's interface name or MAC.
  local np=/etc/netplan/01-stimpc-nm.yaml
  echo 'network: {config: disabled}' | sudo tee /etc/cloud/cloud.cfg.d/99-disable-network-config.cfg >/dev/null
  if [[ -f /etc/netplan/50-cloud-init.yaml ]]; then
    log "moving installer netplan aside:"; sudo cat /etc/netplan/50-cloud-init.yaml
    sudo mkdir -p /root/netplan-installer && sudo mv /etc/netplan/50-cloud-init.yaml /root/netplan-installer/
  fi
  if [[ $REL == 24 ]]; then
    printf 'network:\n  version: 2\n  renderer: NetworkManager\n' | sudo tee "$np" >/dev/null
  else
    printf 'network:\n  version: 2\n  renderer: NetworkManager\n  ethernets:\n    wired:\n      match: {name: "en*"}\n      dhcp4: true\n' | sudo tee "$np" >/dev/null
  fi
  sudo chmod 600 "$np"
  sudo grep -rl macaddress /etc/netplan && die "a netplan file still matches a MAC address (listed above)"
  sudo netplan generate
  log "applying netplan (an SSH session may drop for a few seconds)"
  sudo netplan apply
  check "NetworkManager active" bash -c 'for i in {1..30}; do systemctl is-active --quiet NetworkManager && exit 0; sleep 1; done; exit 1'   # netplan apply restarts NM
  check "network back online within 60 s" nm-online -q -t 60
  # networkd now manages no link, so its wait-online would stall every boot for 2 min (NM's own wait-online remains)
  sudo systemctl mask systemd-networkd-wait-online.service >/dev/null 2>&1
  pass "systemd-networkd-wait-online masked (NetworkManager-wait-online covers network-online.target)"

  # 4. fstab by UUID/LABEL only (md names can change to md127 on another host).
  local bad; bad=$(grep -vE '^\s*(#|$)' /etc/fstab | awk '{print $1}' | grep -E '^/dev/(sd|nvme|hd|vd|md)' || true)
  [[ -z $bad ]] || die "fstab uses device names, not UUID/LABEL: $bad"
  pass "fstab uses UUID/LABEL only"
  todo "Keep the WX7100 in the same PCI slot on every machine (the PTB X config names its BusID); repeat the BIOS settings on each PC"
}
