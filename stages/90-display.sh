# shellcheck shell=bash
# PTB X config (separate X screens) and 1920x1080 @ 120 Hz on the PROPixx output.
gpu_busid() { local a; a=$(lspci -D | awk '/VGA compatible|Display controller/ && /AMD|ATI/{print $1; exit}'); [[ -n $a ]] || return 1
  IFS=':.' read -r _ b d f <<<"$a"; printf 'PCI:%d:%d:%d' "0x$b" "0x$d" "0x$f"; }
stage_display() {
  require_x11
  local bus conf; bus=$(gpu_busid) || die "no AMD GPU in lspci"
  conf=$(grep -lsE 'BusID' /etc/X11/xorg.conf.d/*.conf || true)
  if [[ -z $conf ]]; then
    log "MATLAB opens in this terminal: run XOrgConfCreator (separate X screens for console and PROPixx), then XOrgConfSelector."
    interactive "$MATLAB_LAUNCHER" -nodesktop -nosplash -r "try, XOrgConfCreator; XOrgConfSelector; catch e, disp(getReport(e)), exit(1), end, exit(0)"
    grep -lsqE 'BusID' /etc/X11/xorg.conf.d/*.conf || die "no X config with a BusID was written to /etc/X11/xorg.conf.d"
    need_reboot; STAGE_RESUME="X config written; after re-login this stage sets 120 Hz"; return
  fi
  # shellcheck disable=SC2086
  grep -hE 'BusID' $conf | grep -q "\"$bus\"" || die "X config BusID ($(grep -hE BusID $conf | xargs)) != GPU $bus: GPU in another slot? rerun XOrgConfCreator/XOrgConfSelector (--redo display after deleting the config)"
  pass "X config BusID matches GPU $bus"
  local scr=${PROPIXX_XSCREEN:-} out=${PROPIXX_OUTPUT:-} base=${DISPLAY%.*}
  if [[ -z $scr || -z $out ]]; then
    local s; for s in 0 1 2; do DISPLAY=$base.$s xrandr --query 2>/dev/null | grep -E ' connected' | sed "s/^/screen $s: /"; done
    read -r -p "X screen number of the PROPixx: " scr </dev/tty
    read -r -p "Output name of the PROPixx (e.g. DisplayPort-1): " out </dev/tty
  fi
  DISPLAY=$base.$scr xrandr --output "$out" --mode "$PROPIXX_MODE" --rate "$PROPIXX_RATE" ||
    die "xrandr refused ${PROPIXX_MODE}@${PROPIXX_RATE} on $out: EDID not passing the Accell adapter/KVM? (guide: PROPixx troubleshooting)"
  DISPLAY=$base.$scr xrandr | grep -A50 "^$out " | grep -m1 -E "^\s+$PROPIXX_MODE" | grep -qE "${PROPIXX_RATE}\.[0-9]+\*" ||
    die "$out is not running ${PROPIXX_MODE}@${PROPIXX_RATE}"
  pass "$out on X screen $scr at ${PROPIXX_MODE}@${PROPIXX_RATE}"
  mkdir -p "$HOME/.config/autostart"
  printf '[Desktop Entry]\nType=Application\nName=PROPixx %s@%s\nExec=env DISPLAY=%s.%s xrandr --output %s --mode %s --rate %s\n' \
    "$PROPIXX_MODE" "$PROPIXX_RATE" "$base" "$scr" "$out" "$PROPIXX_MODE" "$PROPIXX_RATE" > "$HOME/.config/autostart/stimpc-propixx.desktop"
  printf 'PROPIXX_XSCREEN=%s\nPROPIXX_OUTPUT=%s\n' "$scr" "$out" | sudo tee "$STATE/propixx" >/dev/null
  pass "mode re-applied at every login (~/.config/autostart/stimpc-propixx.desktop)"
}
