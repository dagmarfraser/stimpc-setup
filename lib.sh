# lib.sh - shared helpers for setup.sh (sourced, not run). UNTESTED.
# Fail loud: every check either passes visibly or stops the run.

STATE=/var/lib/stimpc-setup          # stage markers, reboot flag, warnings, manual to-do list
LOG=/var/log/stimpc-setup.log
CACHE="$HOME/stimpc-setup-downloads" # downloaded .zip/.deb files
STAGE=${STAGE:-main}
export STATE LOG CACHE

log()  { printf '%s [%s] %s\n' "$(date '+%F %T')" "$STAGE" "$*"; }
pass() { log "PASS: $*"; }
die()  { log "FAIL: $*"; exit 1; }
warn() { log "WARN: $*"; echo "[$STAGE] $*" | sudo tee -a "$STATE/warnings" >/dev/null; }
todo() { log "MANUAL: $*"; grep -qxF "[$STAGE] $*" "$STATE/manual-todo" 2>/dev/null ||
           echo "[$STAGE] $*" | sudo tee -a "$STATE/manual-todo" >/dev/null; }

# check "description" cmd args...  -> PASS or FAIL (exit)
check() { local d=$1; shift; if "$@" >/dev/null 2>&1; then pass "$d"; else die "$d"; fi; }

confirm() { local a; read -r -p "$1 [y/N] " a </dev/tty; [[ $a == [yY] ]]; }
# confirm_exact "prompt" token : user must type token exactly (destructive steps)
confirm_exact() { local a; read -r -p "$1 Type '$2' to confirm: " a </dev/tty; [[ $a == "$2" ]]; }

# Interactive tools (whiptail, MATLAB prompts, GUI installers) need the real terminal, not the log pipe.
interactive() { log "INTERACTIVE: $*"; "$@" </dev/tty >/dev/tty 2>&1; }

apt_install() { sudo DEBIAN_FRONTEND=noninteractive apt-get install -y "$@"; }
pkg_exists()  { apt-cache policy "$1" 2>/dev/null | awk '/Candidate:/{print $2}' | grep -qv '(none)'; }
# install packages, failing loud on any name the release does not have (t64 renames etc.)
apt_install_strict() {
  local p missing=()
  for p in "$@"; do pkg_exists "$p" || missing+=("$p"); done
  ((${#missing[@]} == 0)) || die "packages not in this release: ${missing[*]} (find the renamed one with: apt search <name>)"
  apt_install "$@"
}

boot_id()       { cat /proc/sys/kernel/random/boot_id; }
need_reboot()   { boot_id | sudo tee "$STATE/reboot-required" >/dev/null; log "REBOOT REQUIRED before the next stage"; }
reboot_pending(){ [[ -f $STATE/reboot-required && $(cat "$STATE/reboot-required") == "$(boot_id)" ]]; }

in_x11()      { [[ ${XDG_SESSION_TYPE:-} == x11 && -n ${DISPLAY:-} ]]; }
require_x11() { in_x11 || die "run this stage from a terminal inside the X11 desktop session (XDG_SESSION_TYPE=${XDG_SESSION_TYPE:-unset}, DISPLAY=${DISPLAY:-unset})"; }

# Ubuntu release: sets REL=24 or REL=26, anything else is refused
detect_release() {
  # shellcheck disable=SC1091
  . /etc/os-release
  case ${VERSION_ID:-} in
    24.04) REL=24 ;;
    26.04) REL=26 ;;
    *) die "unsupported release '${PRETTY_NAME:-unknown}': this script knows Ubuntu 24.04 and 26.04 only" ;;
  esac
  export REL
}

# md array holding / (e.g. md0) and its health
root_md() { local s; s=$(findmnt -no SOURCE /); lsblk -no PKNAME "$s" 2>/dev/null | head -1 | grep -E '^md' || basename "$s" | grep -E '^md[0-9]+$'; }
md_healthy() { local md; md=$(root_md) || return 1; grep -A1 "^$md " /proc/mdstat | grep -q '\[UU\]'; }

regen_initramfs() { if [[ $REL == 24 ]]; then sudo update-initramfs -u; else sudo dracut -f --regenerate-all; fi; }

# Current mode and refresh of an xrandr output, e.g. "1920x1080 119.96" (no pipe into grep -q: pipefail + SIGPIPE)
xr_current() { DISPLAY=$1 xrandr | awk -v o="$2" '$1==o{f=1;next} f&&/^[^ \t]/{f=0} f&&/\*/{for(i=2;i<=NF;i++) if($i~/\*/){r=$i; gsub(/[*+]/,"",r); print $1, r; exit}}'; }
# true if output runs MODE at RATE within 0.5 Hz (xrandr reports 119.96 for "120")
xr_is() { local m r; read -r m r < <(xr_current "$1" "$2"); [[ $m == "$3" ]] && awk -v a="$r" -v b="$4" 'BEGIN{exit !(a-b<0.5 && b-a<0.5)}'; }

# Every EFI System Partition must carry shim and the removable fallback loader
ESP_GUID=c12a7328-f81f-11d2-ba4b-00a0c93ec93b
verify_esps() {
  local p mp tmp f ok n=0
  while read -r p; do
    n=$((n+1)); tmp=""; ok=1
    mp=$(findmnt -no TARGET "$p" 2>/dev/null | head -1 || true)
    if [[ -z $mp ]]; then tmp=$(mktemp -d); sudo mount -o ro "$p" "$tmp"; mp=$tmp; fi
    for f in EFI/BOOT/BOOTX64.EFI EFI/ubuntu/shimx64.efi; do sudo test -f "$mp/$f" || { ok=0; log "missing $p:/$f"; }; done
    [[ -n $tmp ]] && { sudo umount "$tmp"; rmdir "$tmp"; }
    ((ok)) || die "EFI partition $p cannot boot on its own"
    pass "EFI partition $p has shim + fallback BOOTX64.EFI"
  done < <(lsblk -rno PATH,PARTTYPE | awk -v g=$ESP_GUID 'tolower($2)==g{print $1}')
  ((n >= 2)) || die "found $n EFI partition(s); expected one on each SSD"
  ((n == 2)) || warn "found $n EFI partitions (expected 2); check none is on the HDD or a USB stick"
}

# 26.04: linux-lowlatency = generic kernel + boot parameters from the lowlatency-kernel package
verify_lowlatency() {
  if [[ $REL == 24 ]]; then
    [[ $(uname -r) == *-lowlatency ]] || die "running $(uname -r), not -lowlatency. Pick the lowlatency entry under 'Advanced options for Ubuntu' at boot, then set GRUB_DEFAULT=saved in /etc/default/grub, sudo grub-set-default '<exact menu entry>', sudo update-grub"
    pass "kernel $(uname -r)"
  else
    local cfgs params p
    cfgs=$(dpkg -L lowlatency-kernel 2>/dev/null | grep -E '^/etc/default/grub\.d/.+\.cfg$' || true)
    [[ -n $cfgs ]] || die "cannot find the lowlatency-kernel GRUB snippet (dpkg -L lowlatency-kernel); check /proc/cmdline by hand"
    # shellcheck disable=SC2086
    params=$(sed -nE 's/^[^#]*GRUB_CMDLINE_LINUX(_DEFAULT)?="\$GRUB_CMDLINE_LINUX(_DEFAULT)? *([^"]*)".*/\3/p' $cfgs)
    [[ -n $params ]] || die "could not parse boot parameters from $cfgs; compare with /proc/cmdline by hand"
    for p in $params; do grep -qw -- "$p" /proc/cmdline || die "low-latency parameter '$p' not in /proc/cmdline (reboot? update-grub?)"; done
    pass "low-latency boot parameters active: $params"
  fi
}

# fetch URL DEST: download (or reuse a file pre-staged in $CACHE, e.g. from a USB stick) and check its
# sha256 against checksums.sha256. Mismatch = FAIL. No recorded sum = loud WARN with the first-seen sum.
fetch() {
  local url=$1 out=$2 name sum want
  name=$(basename "$out")
  if [[ ! -s $out ]]; then wget -O "$out.part" "$url" && mv "$out.part" "$out"; fi
  sum=$(sha256sum "$out" | cut -d' ' -f1)
  want=$(awk -v n="$name" '$2==n{print $1}' "$HERE/checksums.sha256" 2>/dev/null || true)
  if [[ -n $want ]]; then
    [[ $sum == "$want" ]] || { mv "$out" "$out.bad"; die "sha256 mismatch for $name: got $sum, expected $want (kept as $out.bad)"; }
    pass "sha256 OK: $name"
  else
    warn "no recorded sha256 for $name (first seen: $sum). Check it, then add the line '$sum  $name' to checksums.sha256 and commit"
  fi
}

# MATLAB in batch mode; prints output to the log, returns MATLAB's exit code
matlab_batch() { local rc=0; timeout 900 "$MATLAB_LAUNCHER" -batch "$1" 2>&1 || rc=$?; return $rc; }
