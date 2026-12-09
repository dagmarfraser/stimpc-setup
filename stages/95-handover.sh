# shellcheck shell=bash
# Handover [9 Dec 2026]: projector tools, test scripts, desktop icons, Timeshift (manual only).
# Safe to rerun: every step overwrites with the repo's version or skips what is already there.
ts_conf=/etc/timeshift/timeshift.json
stage_handover() {
  require_x11
  apt_install_strict timeshift xdotool
  # 1. Projector tools (sequencer via vputil, so vpixx-device-server stays on)
  sudo install -m 755 "$HERE/tools/propixx-mode" "$HERE/tools/propixx-120hz" /usr/local/bin/
  propixx-mode 120 || die "propixx-mode could not set/confirm the PROPixx sequencer (is it on and on USB?)"
  pass "propixx-mode, propixx-120hz in /usr/local/bin; projector in normal 120 Hz mode"
  # 2. Test scripts + stimpc_projector.m (projector mode + console from MATLAB)
  local t="$HOME/stimpc-tests"; mkdir -p "$t/logs"
  install -m 644 "$HERE/tests/stimpc_projector.m" "$HERE"/tests/*_v003.m "$t/"
  pass "test scripts (v003) and stimpc_projector.m in $t, logs in $t/logs"
  # 3. Desktop icons and dock: MATLAB (via the launcher) and VPUtil
  local apps="$HOME/.local/share/applications" icon
  icon=$(find "$MATLAB_ROOT" -name MatlabIcon.png -print -quit 2>/dev/null || true)
  mkdir -p "$apps" "$HOME/Desktop"
  printf '[Desktop Entry]\nType=Application\nName=MATLAB R2019a\nComment=MATLAB with Psychtoolbox (launcher %s)\nExec=%s -desktop\nIcon=%s\nTerminal=false\nCategories=Development;\n' \
    "$MATLAB_LAUNCHER" "$MATLAB_LAUNCHER" "$icon" > "$apps/matlab2019a.desktop"
  install -m 755 "$apps/matlab2019a.desktop" "$HOME/Desktop/"
  [[ -f /usr/share/applications/vputil.desktop ]] && install -m 755 /usr/share/applications/vputil.desktop "$HOME/Desktop/"
  local f; for f in "$HOME"/Desktop/{matlab2019a,vputil}.desktop; do [[ -f $f ]] && gio set "$f" metadata::trusted true; done
  if [[ $REL == 24 ]]; then
    local fav; fav=$(gsettings get org.gnome.shell favorite-apps)
    for f in matlab2019a.desktop vputil.desktop; do
      [[ $fav == *"'$f'"* ]] || fav=${fav%]}", '$f']"
    done
    gsettings set org.gnome.shell favorite-apps "$fav"
  fi
  pass "MATLAB R2019a and VPUtil on the desktop (trusted) and in the dock"
  # 4. Timeshift: rsync snapshots of / on the mirror, NO schedule (PC often offline; no catch-up at boot)
  local root uuid; root=$(findmnt -no SOURCE /); uuid=$(sudo blkid -s UUID -o value "$root")
  [[ -f $ts_conf ]] || sudo cp /etc/timeshift/default.json "$ts_conf"
  sudo python3 - "$ts_conf" "$uuid" <<'PY'
import json, sys
p, u = sys.argv[1], sys.argv[2]; c = json.load(open(p))
c.update({"backup_device_uuid": u, "btrfs_mode": "false", "do_first_run": "false", "stop_cron_emails": "true"})
for k in ("monthly", "weekly", "daily", "hourly", "boot"): c["schedule_" + k] = "false"
json.dump(c, open(p, "w"), indent=2)
PY
  sudo rm -f /etc/cron.d/timeshift-hourly /etc/cron.d/timeshift-boot
  pass "Timeshift on $root, manual only (all schedules off, cron removed)"
  if sudo timeshift --list --snapshot-device "$root" 2>/dev/null | grep -qE '^[0-9]+ +>'; then
    pass "Timeshift snapshot(s) present: $(sudo timeshift --list --snapshot-device "$root" | grep -cE '^[0-9]+ +>')"
  elif confirm "Take the 'golden' Timeshift snapshot now (about 10 min for ~22 GB)?"; then
    sudo timeshift --create --snapshot-device "$root" --scripted --comments "golden $(date +%F): built with stimpc-setup" || die "Timeshift snapshot failed"
    sudo rm -f /etc/cron.d/timeshift-hourly /etc/cron.d/timeshift-boot   # --create re-adds it
    pass "golden Timeshift snapshot taken"
  else todo "Take the golden Timeshift snapshot once Step 7 passes: sudo timeshift --create --comments 'golden <date>'"; fi
}
