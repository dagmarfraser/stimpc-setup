#!/usr/bin/env bash
# make-kit.sh - fill an install stick (macOS or Linux) with everything the stimulus-PC build downloads,
# so the PC can run setup.sh offline. Does NOT format anything: format the stick exFAT first.
# Usage: bash make-kit.sh /Volumes/STIMKIT      (macOS)   |   bash make-kit.sh /media/$USER/STIMKIT   (Linux)
# Works with macOS's bash 3.2. UNTESTED.
set -euo pipefail
KIT=${1:?usage: bash make-kit.sh <mounted stick folder>}
[[ -d $KIT && -w $KIT ]] || { echo "FAIL: $KIT is not a writable folder (is the stick mounted?)" >&2; exit 1; }
REPO=https://github.com/dagmarfraser/stimpc-setup.git
VPX=https://dqpig6o87oure.cloudfront.net/software
# file name on the stick | URL   (names must match what setup.sh expects in ~/stimpc-setup-downloads)
FILES="ptb-3.0.19.16.zip|https://github.com/Psychtoolbox-3/Psychtoolbox-3/archive/refs/tags/3.0.19.16.zip
vpixx-setup-1-10-3.deb|$VPX/vpixx-setup-1-10-3.deb
vpixx-setup-1-13-0.deb|$VPX/vpixx-setup-1-13-0.deb
vpixx-setup-1-12-1.deb|$VPX/vpixx-setup-1-12-1.deb"

sha() { if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1; }
fail=0; bad() { echo "FAIL: $*"; fail=$((fail+1)); }

# 1. The repo
if [[ -d $KIT/stimpc-setup/.git ]]; then git -C "$KIT/stimpc-setup" pull --ff-only; else git clone "$REPO" "$KIT/stimpc-setup"; fi
SUMS=$KIT/stimpc-setup/checksums.sha256

# 2. Downloads, checked against checksums.sha256 when it has a line for the file
D=$KIT/stimpc-setup-downloads; mkdir -p "$D"; : > "$KIT/SHA256SUMS.txt"
while IFS='|' read -r name url; do
  [[ -s $D/$name ]] || { echo "downloading $name"; curl -fL --retry 3 -o "$D/$name.part" "$url" && mv "$D/$name.part" "$D/$name"; } || { bad "download $name"; continue; }
  s=$(sha "$D/$name"); echo "$s  $name" >> "$KIT/SHA256SUMS.txt"
  want=$(awk -v n="$name" '$2==n{print $1}' "$SUMS" 2>/dev/null || true)
  if [[ -z $want ]]; then echo "WARN: no recorded sha256 for $name (got $s): add '$s  $name' to checksums.sha256 and commit"
  elif [[ $s == "$want" ]]; then echo "PASS: $name sha256 matches"
  else bad "$name sha256 $s != recorded $want"; fi
  case $name in *.deb) [[ $(head -c 7 "$D/$name") == '!<arch>' ]] || bad "$name is not a .deb (an error page?)";; esac
done <<< "$FILES"

# 3. MATLAB cannot be downloaded without a MathWorks login: check it was copied by hand
if compgen -G "$KIT/matlab_install/*" >/dev/null; then echo "PASS: matlab_install/ has files"
else echo "TODO: copy the unpacked MATLAB R2019a installer into $KIT/matlab_install/ (optionally R2024b/R2026b too)"; fi

echo; echo "Stick contents:"; du -sh "$KIT"/* 2>/dev/null
echo "On the stimulus PC:  cp -r /media/\$USER/STIMKIT/{stimpc-setup,stimpc-setup-downloads,matlab_install} ~/"
if ((fail)); then echo "NOT COMPLETE: $fail problem(s) above"; exit 1; fi
echo "KIT OK (sha256 list in SHA256SUMS.txt)"
