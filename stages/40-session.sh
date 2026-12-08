# shellcheck shell=bash
# After reboot, inside the X11 desktop: session type, low-latency, GPU, no screen lock.
stage_session() {
  require_x11
  pass "X11 session (DISPLAY=$DISPLAY)"
  verify_lowlatency
  local g; g=$(glxinfo -B)
  grep -q 'direct rendering: Yes' <<<"$g" || die "no direct rendering: $(grep -i 'direct rendering' <<<"$g")"
  grep -qi llvmpipe <<<"$g" && die "software renderer (llvmpipe): amdgpu not driving the display"
  grep -q "$GPU_MATCH" <<<"$g" || die "renderer is not '$GPU_MATCH': $(grep -i 'renderer string' <<<"$g")"
  pass "GPU: $(grep -i 'renderer string' <<<"$g")"
  grep -q '^amdgpu ' /proc/modules && pass "amdgpu kernel driver loaded" || die "amdgpu module not loaded"
  [[ $(dpkg-query -W -f='${Status}' amdgpu-pro 2>/dev/null) == 'install ok installed' ]] && die "amdgpu-pro is installed; remove it (PTB advises against it)"
  if [[ $REL == 24 ]]; then
    gsettings set org.gnome.desktop.session idle-delay 0
    gsettings set org.gnome.desktop.screensaver lock-enabled false
    gsettings set org.gnome.settings-daemon.plugins.power sleep-inactive-ac-type 'nothing'
    pass "GNOME blanking, lock and auto-suspend off"
  elif command -v kwriteconfig6 >/dev/null; then
    kwriteconfig6 --file kscreenlockerrc --group Daemon --key Autolock false
    kwriteconfig6 --file kscreenlockerrc --group Daemon --key LockOnResume false
    pass "KDE screen locker off"
    todo "KDE System Settings: turn off display power management (Energy Saving) and allow fullscreen windows to block compositing"
  else
    todo "Xfce: turn off screensaver/lock and display power management (Power Manager)"
  fi
}
