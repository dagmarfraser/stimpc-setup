# shellcheck shell=bash
# X11 desktop (24.04: GNOME on Xorg, Wayland off; 26.04: KDE Plasma X11 or Xfce), low-latency kernel, no suspend.
stage_desktop() {
  if [[ $REL == 24 ]]; then
    apt_install_strict ubuntu-desktop-minimal
    local g=/etc/gdm3/custom.conf
    if grep -qE '^#?\s*WaylandEnable=' "$g"; then sudo sed -i -E 's/^#?\s*WaylandEnable=.*/WaylandEnable=false/' "$g"
    else sudo sed -i '/^\[daemon\]/a WaylandEnable=false' "$g"; fi
    check "GDM WaylandEnable=false" grep -qx 'WaylandEnable=false' "$g"
  else
    local dm pk
    case $DESKTOP_2604 in
      kde)  dm=sddm;    pk=(kde-plasma-desktop plasma-session-x11 sddm) ;;
      xfce) dm=lightdm; pk=(xubuntu-core lightdm) ;;
      *) die "DESKTOP_2604 must be kde or xfce, not '$DESKTOP_2604'" ;;
    esac
    apt_install_strict "${pk[@]}"
    echo "/usr/sbin/$dm" | sudo tee /etc/X11/default-display-manager >/dev/null
    sudo systemctl enable --force "$dm.service"
    check "display manager is $dm" bash -c "readlink -f /etc/systemd/system/display-manager.service | grep -q '/$dm.service$'"
    todo "At the login screen pick the X11 session (Plasma (X11) / Xfce Session) before logging in"
  fi
  apt_install_strict linux-lowlatency
  sudo systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target
  pass "suspend/hibernate masked"
  need_reboot
}
