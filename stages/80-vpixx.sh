# shellcheck shell=bash
# VPixx Software Tools .deb, version pinned per release. Inspects contents BEFORE install,
# reads device firmware before and after, NEVER updates firmware.
vpixx_fw() {  # prints the firmware revision of the USB-connected VPixx device
  # VPixx >= 1.10 runs vpixx-device-server, which holds the USB device: PTB's Datapixx('Open') then fails
  # with "Could not set configuration [-16]". Read through vputil (via the server) when it is running.
  if systemctl is-active --quiet vpixx-device-server 2>/dev/null && command -v vputil >/dev/null; then
    local v; v=$(printf 'rr\nquit\n' | timeout 30 vputil 2>&1 | sed 's/\x1b\[[0-9;]*m//g')
    echo "$v" | grep -E '^000:' >&2
    grep -m1 -oE 'Rev=[0-9]+' <<<"$v" | cut -d= -f2 | grep . || return 1
    return 0
  fi
  local out rc=0
  out=$(matlab_batch "Datapixx('Open'); Datapixx('RegWrRd'); fprintf('FWREV=%d\n', Datapixx('GetFirmwareRev')); Datapixx('Close');") || rc=$?
  echo "$out" >&2
  ((rc == 0)) && grep -oE 'FWREV=[0-9]+' <<<"$out" | cut -d= -f2 | grep . || return 1
}
stage_vpixx() {
  local ver; [[ $REL == 24 ]] && ver=$VPIXX_DEB_2404 || ver=$VPIXX_DEB_2604
  [[ $ver =~ ^[0-9]+-[0-9]+-[0-9]+$ ]] || die "VPixx version '$ver' must look like 1-13-0"
  [[ $ver != 1-13-1 ]] || die "VPixx 1.13.1 is excluded (newest, no release notes, projector firmware risk). Use 1-13-0 or 1-12-1"
  [[ $ver != 1-11-4 ]] || die "VPixx 1.11.4 was withdrawn by VPixx"
  log "#################################################################"
  log "# This stage installs VPixx Software Tools ${ver//-/.} and NEVER updates device firmware."
  log "# If any VPixx tool offers a firmware update: DECLINE. Firmware: PROPixx Rev $VPIXX_FW_PROPIXX, Controller Lite Rev $VPIXX_FW_CONTROLLER."
  log "#################################################################"
  local fw0 fw1
  fw0=$(vpixx_fw) || die "cannot read firmware before install: connect and power the PROPixx Controller (USB), check lsusb, and that the ptb stage passed"
  echo "$fw0" | sudo tee "$STATE/firmware-before" >/dev/null
  pass "firmware revision before install: $fw0"

  local deb=$CACHE/vpixx-setup-$ver.deb list vp
  fetch "$VPIXX_URL_BASE/vpixx-setup-$ver.deb" "$deb"
  list=$(dpkg-deb -c "$deb" | sed -E 's/^([^ ]+ +){5}//')   # strip perms/owner/size/date/time; paths keep spaces
  grep -iE 'vputil|libi1|pypixx|firmware|\.bit$|\.rbf$' <<<"$list" || true
  vp=$(grep -E '/vputil$' <<<"$list" | head -1 | sed 's|^\.||' || true)
  [[ -n $vp ]] || die "no vputil in $deb. Ask support@vpixx.com (draft text in the README) before going further"
  grep -qE 'libi1(d3|Pro)' <<<"$list" || warn "no libi1d3/libi1Pro in the .deb; vputil may need them (guide 6b/8b)"
  local p
  for p in libusb-0.1-4 libgsl-dev; do pkg_exists "$p" || die "$p not in this release (libusb-compat provides libusb-0.1; ask VPixx for a current build)"; done
  apt_install libusb-0.1-4 libgsl-dev "$deb"
  check "vputil installed at $vp" test -x "$vp"
  local miss lib src; miss=$(ldd "$vp" | awk '/not found/{print $1}')
  for lib in $miss; do
    case $lib in
      libi1d3.so.0|libi1Pro.so.0)
        src=$(dpkg -L "$(dpkg-deb -f "$deb" Package)" | grep -E "/$lib\$" | head -1 || true)
        [[ -n $src ]] || die "$lib needed by vputil but not shipped in the .deb"
        sudo cp "$src" /usr/local/lib/; log "copied $src -> /usr/local/lib" ;;
      *) die "vputil needs $lib (apt-file search $lib)" ;;
    esac
  done
  sudo ldconfig
  miss=$(ldd "$vp" | awk '/not found/{print $1}'); [[ -z $miss ]] || die "vputil still misses: $miss"
  pass "vputil resolves all libraries"
  echo "$vp" | sudo tee "$STATE/vputil-path" >/dev/null

  fw1=$(vpixx_fw) || die "cannot read firmware after install (was $fw0): STOP, do not power-cycle the device, contact support@vpixx.com"
  [[ $fw1 == "$fw0" ]] || die "FIRMWARE CHANGED during install: $fw0 -> $fw1. Stop, do not use the projector for data, contact support@vpixx.com"
  pass "firmware unchanged after install: $fw1"
  systemctl is-active --quiet vpixx-device-server &&
    todo "vpixx-device-server is running: PTB Datapixx()/PsychDataPixx cannot open the device while it is. 'sudo systemctl stop vpixx-device-server' before such experiments (or disable it and start it only for vputil/LabMaestro)"
  todo "VPixx hardware: in vputil run 'rr' on the controller and 'devsel ppx' + 'rr' on the PROPixx; line 180 must read 1920x1080 ~120 Hz dual-link. Confirm revs $VPIXX_FW_CONTROLLER (Controller Lite) / $VPIXX_FW_PROPIXX (PROPixx). NEVER accept a firmware update"
  [[ $REL == 26 && $ver == 1-13-0 ]] && todo "If LabMaestro/vputil ${ver//-/.} will not run under X11: set VPIXX_DEB_2604=1-12-1 in config.env and run ./setup.sh --redo vpixx"
  return 0
}
