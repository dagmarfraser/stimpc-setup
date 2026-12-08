#!/usr/bin/env bash
# setup.sh - stimulus PC post-install setup for Ubuntu 24.04 / 26.04 (RAID1 base already installed).
# UNTESTED: written from the 24.04 and 26.04 install guides; run it stage by stage and read the log.
#
# Usage (as your normal user, NOT with sudo; it calls sudo itself):
#   ./setup.sh              run every stage not yet done, in order; stops at the first FAIL
#   ./setup.sh --list       show stages and their state
#   ./setup.sh --redo NAME  forget NAME's marker and run from the first undone stage
#   ./setup.sh --only NAME  run just NAME (even if done)
#   ./setup.sh --hold       record versions and apt-mark hold kernel (after timing tests pass)
#   ./setup.sh --unhold     release the hold between studies
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=config.env
. "$HERE/config.env"
# shellcheck source=lib.sh
. "$HERE/lib.sh"

[[ $EUID -ne 0 ]] || { echo "Run as your normal user; the script uses sudo itself." >&2; exit 1; }
sudo -v || exit 1
while sudo -n true 2>/dev/null; do sleep 50; kill -0 $$ 2>/dev/null || exit; done &   # keep sudo alive
sudo mkdir -p "$STATE"; sudo touch "$LOG" "$STATE/warnings" "$STATE/manual-todo"
sudo chown "$USER": "$LOG"   # log owned by the user: a sudo tee in the pipe swallows keystrokes meant for dialogs
mkdir -p "$CACHE"
exec > >(tee -a "$LOG") 2>&1
trap 'rc=$?; ((rc)) && log "STOPPED with exit $rc in stage $STAGE. Fix the FAIL above, then re-run ./setup.sh (log: $LOG)"' EXIT
detect_release

# stages/NN-name.sh defines stage_name; run order = file order
mapfile -t FILES < <(ls "$HERE"/stages/[0-9][0-9]-*.sh)
STAGES=()
for f in "${FILES[@]}"; do
  # shellcheck disable=SC1090
  . "$f"; n=$(basename "$f" .sh); STAGES+=("${n#[0-9][0-9]-}")
done
ALWAYS_RUN=" preflight verify "   # these re-check every run

run_stage() {
  local s=$1; STAGE=$s
  if [[ -f $STATE/$s.done && $ALWAYS_RUN != *" $s "* ]]; then log "skip (done: $(cat "$STATE/$s.done"))"; return; fi
  if reboot_pending; then
    log "An earlier stage needs a reboot before '$s'."
    confirm "Reboot now? (then log in to the X11 session and re-run ./setup.sh)" && sudo systemctl reboot
    die "reboot required"
  fi
  log "===== start $s (Ubuntu $REL.04)"
  STAGE_NOTE=""; STAGE_RESUME=""
  "stage_$s"
  if [[ -n $STAGE_RESUME ]]; then log "===== $s not finished: $STAGE_RESUME"; return; fi   # no marker: runs again next time
  echo "$(date -Is) ${STAGE_NOTE:-ok}" | sudo tee "$STATE/$s.done" >/dev/null
  log "===== done $s"
}

hold() {
  local pk=(linux-lowlatency linux-image-lowlatency linux-headers-lowlatency)
  [[ $REL == 26 ]] && pk=(linux-lowlatency linux-generic linux-image-generic linux-headers-generic)
  local f; f="$HOME/baseline-versions-$(date +%Y%m%d).txt"
  { uname -r; glxinfo -B | grep 'OpenGL version'; dpkg -l | grep -E 'mesa|linux-image'; } > "$f"
  sudo apt-mark "$1" "${pk[@]}"; log "apt-mark $1: ${pk[*]} (versions recorded in $f)"
}

case ${1:-} in
  --list) for s in "${STAGES[@]}"; do printf '%-10s %s\n' "$s" "$(cat "$STATE/$s.done" 2>/dev/null || echo pending)"; done; exit 0 ;;
  --redo) [[ " ${STAGES[*]} " == *" ${2:-} "* ]] || die "no stage '${2:-}'"; sudo rm -f "$STATE/$2.done" ;;
  --only) [[ " ${STAGES[*]} " == *" ${2:-} "* ]] || die "no stage '${2:-}'"; sudo rm -f "$STATE/$2.done"; run_stage "$2"; exit 0 ;;
  --hold|--unhold) hold "${1#--}"; exit 0 ;;
  "") ;;
  *) die "unknown option $1 (see the header of setup.sh)" ;;
esac

for s in "${STAGES[@]}"; do run_stage "$s"; done
STAGE=main; log "All stages done. Warnings: $STATE/warnings  Manual steps: $STATE/manual-todo"
