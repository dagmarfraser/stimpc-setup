# shellcheck shell=bash
# Displays [9 Dec 2026]: ONE X screen, the PROPixx output primary at 1920x1080@120 and the
# console monitor mirroring it at 60 Hz (the console is a setup view only). Re-applied at
# every login. PTB needs the console OFF while it runs: stimpc_projector.m (handover stage)
# switches it off and back on. Separate X screens (XOrgConfCreator) were dropped: they break
# mirroring and did not fix GNOME's page-flip bug (PTB forum 5588).
list_outputs() { DISPLAY=$1 xrandr --query | awk '/ connected/{print $1}'; }
stage_display() {
  require_x11
  local d=${DISPLAY%.*}.0 out=${PROPIXX_OUTPUT:-} con=${CONSOLE_OUTPUT:-} conf
  conf=$(grep -lsE 'BusID|Screen +1' /etc/X11/xorg.conf.d/*.conf || true)
  [[ -z $conf ]] || die "separate-X-screen config present ($conf): this setup mirrors on one screen. Move it aside (sudo mv $conf /root/), log out and in, rerun ./setup.sh --only display"
  if [[ -z $out || -z $con ]]; then
    log "connected outputs: $(list_outputs "$d" | xargs)"
    [[ -n $out ]] || read -r -p "Output name of the PROPixx (e.g. DisplayPort-3): " out </dev/tty
    [[ -n $con ]] || read -r -p "Output name of the console monitor (blank if none): " con </dev/tty
  fi
  list_outputs "$d" | grep -qx "$out" || die "PROPixx output '$out' is not connected (connected: $(list_outputs "$d" | xargs))"
  DISPLAY=$d xrandr --output "$out" --primary --mode "$PROPIXX_MODE" --rate "$PROPIXX_RATE" --pos 0x0 ||
    die "xrandr refused ${PROPIXX_MODE}@${PROPIXX_RATE} on $out: EDID not passing the Accell adapter/KVM? (guide: PROPixx troubleshooting)"
  xr_is "$d" "$out" "$PROPIXX_MODE" "$PROPIXX_RATE" || die "$out is not running ${PROPIXX_MODE}@${PROPIXX_RATE} (now: $(xr_current "$d" "$out"))"
  pass "PROPixx $out primary at ${PROPIXX_MODE}@${PROPIXX_RATE}"
  local mirror=""
  if [[ -n $con ]]; then
    list_outputs "$d" | grep -qx "$con" || die "console output '$con' is not connected"
    DISPLAY=$d xrandr --output "$con" --mode "$PROPIXX_MODE" --rate "$CONSOLE_RATE" --same-as "$out" ||
      die "console $con refused ${PROPIXX_MODE}@${CONSOLE_RATE}"
    pass "console $con mirrors $out at ${CONSOLE_RATE} Hz"
    mirror="; xrandr --output $con --mode $PROPIXX_MODE --rate $CONSOLE_RATE --same-as $out || true"
  else warn "no console output configured: PROPixx only"; fi
  mkdir -p "$HOME/.config/autostart"
  printf '[Desktop Entry]\nType=Application\nName=PROPixx mirror %s@%s\nExec=sh -c "sleep 3; xrandr --output %s --primary --mode %s --rate %s --pos 0x0%s"\nX-GNOME-Autostart-enabled=true\n' \
    "$PROPIXX_MODE" "$PROPIXX_RATE" "$out" "$PROPIXX_MODE" "$PROPIXX_RATE" "$mirror" > "$HOME/.config/autostart/stimpc-propixx.desktop"
  printf 'PROPIXX_XSCREEN=0\nPROPIXX_OUTPUT=%s\nCONSOLE_OUTPUT=%s\nCONSOLE_RATE=%s\n' "$out" "$con" "$CONSOLE_RATE" | sudo tee "$STATE/propixx" >/dev/null
  pass "layout re-applied at every login (~/.config/autostart/stimpc-propixx.desktop); outputs saved in $STATE/propixx"
  todo "After every login, click the top-right panel once (GNOME page-flip bug, PTB forum 5459); then flipcheck_v003 must show no 'didn't use pageflipping'"
}
